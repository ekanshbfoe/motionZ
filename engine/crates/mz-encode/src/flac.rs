//! A streaming 16-bit FLAC encoder: fixed predictors (orders 0–4), partitioned Rice residuals,
//! and the cheapest of the four stereo decorrelations per block. Memory stays at one block;
//! STREAMINFO is patched at the end (the MD5 field is left zero, meaning "not computed").

use std::io::{Seek, SeekFrom, Write};

use crate::EncodeError;

const BLOCK: usize = 4096;
const MAX_PARTITION_ORDER: u32 = 6;

struct Bits {
    out: Vec<u8>,
    acc: u64,
    n: u32,
}

impl Bits {
    fn new() -> Self {
        Bits {
            out: Vec::new(),
            acc: 0,
            n: 0,
        }
    }

    fn put(&mut self, v: u64, bits: u32) {
        debug_assert!(bits <= 32);
        if bits == 0 {
            return;
        }
        self.acc = (self.acc << bits) | (v & ((1u64 << bits) - 1));
        self.n += bits;
        while self.n >= 8 {
            self.n -= 8;
            self.out.push((self.acc >> self.n) as u8);
        }
    }

    fn put_signed(&mut self, v: i64, bits: u32) {
        self.put(v as u64, bits);
    }

    fn unary(&mut self, zeros: u64) {
        let mut z = zeros;
        while z >= 32 {
            self.put(0, 32);
            z -= 32;
        }
        self.put(1, z as u32 + 1);
    }

    fn align(&mut self) {
        if self.n > 0 {
            self.put(0, 8 - self.n);
        }
    }
}

fn crc8(data: &[u8]) -> u8 {
    let mut c = 0u8;
    for &b in data {
        c ^= b;
        for _ in 0..8 {
            c = if c & 0x80 != 0 {
                (c << 1) ^ 0x07
            } else {
                c << 1
            };
        }
    }
    c
}

fn crc16(data: &[u8]) -> u16 {
    let mut c = 0u16;
    for &b in data {
        c ^= (b as u16) << 8;
        for _ in 0..8 {
            c = if c & 0x8000 != 0 {
                (c << 1) ^ 0x8005
            } else {
                c << 1
            };
        }
    }
    c
}

/// Residuals of the fixed predictor of `order`.
fn residual(x: &[i64], order: usize) -> Vec<i64> {
    (order..x.len())
        .map(|i| match order {
            0 => x[i],
            1 => x[i] - x[i - 1],
            2 => x[i] - 2 * x[i - 1] + x[i - 2],
            3 => x[i] - 3 * x[i - 1] + 3 * x[i - 2] - x[i - 3],
            _ => x[i] - 4 * x[i - 1] + 6 * x[i - 2] - 4 * x[i - 3] + x[i - 4],
        })
        .collect()
}

fn zigzag(r: i64) -> u64 {
    ((r << 1) ^ (r >> 63)) as u64
}

/// Bits for one Rice partition at parameter `k`.
fn rice_bits(u: &[u64], k: u32) -> u64 {
    u.iter().map(|&v| (v >> k) + 1 + k as u64).sum()
}

fn best_k(u: &[u64]) -> (u32, u64) {
    (0..15u32)
        .map(|k| (k, rice_bits(u, k)))
        .min_by_key(|x| x.1)
        .unwrap()
}

/// The cheapest coding of one channel: (order, partition order, params, bits).
struct Plan {
    order: usize,
    porder: u32,
    params: Vec<u32>,
    residual: Vec<u64>,
    bits: u64,
}

fn plan_channel(x: &[i64], bps: u32) -> Plan {
    let n = x.len();
    let mut best: Option<Plan> = None;
    for order in 0..=4usize.min(n.saturating_sub(1)) {
        let u: Vec<u64> = residual(x, order).into_iter().map(zigzag).collect();
        for porder in 0..=MAX_PARTITION_ORDER {
            let parts = 1usize << porder;
            if n % parts != 0 || n / parts <= order {
                break;
            }
            let size = n / parts;
            let mut params = Vec::with_capacity(parts);
            let mut bits = 2 + 4 + order as u64 * bps as u64 + 8;
            let mut start = 0;
            for p in 0..parts {
                let len = if p == 0 { size - order } else { size };
                let (k, b) = best_k(&u[start..start + len]);
                params.push(k);
                bits += 4 + b;
                start += len;
            }
            if best.as_ref().is_none_or(|b| bits < b.bits) {
                best = Some(Plan {
                    order,
                    porder,
                    params,
                    residual: u.clone(),
                    bits,
                });
            }
        }
    }
    best.unwrap()
}

fn write_subframe(b: &mut Bits, x: &[i64], bps: u32, p: &Plan) {
    // Verbatim when prediction does not pay.
    let verbatim = x.len() as u64 * bps as u64;
    if p.bits >= verbatim {
        b.put(0b0000_0010, 8);
        for &s in x {
            b.put_signed(s, bps);
        }
        return;
    }
    b.put(((0b001000 | p.order) as u64) << 1, 8);
    for &s in &x[..p.order] {
        b.put_signed(s, bps);
    }
    b.put(0, 2);
    b.put(p.porder as u64, 4);
    let parts = 1usize << p.porder;
    let size = x.len() / parts;
    let mut start = 0;
    for (i, &k) in p.params.iter().enumerate() {
        let len = if i == 0 { size - p.order } else { size };
        b.put(k as u64, 4);
        for &u in &p.residual[start..start + len] {
            b.unary(u >> k);
            b.put(u, k);
        }
        start += len;
    }
}

pub struct FlacWriter<W: Write + Seek> {
    out: W,
    rate: u32,
    channels: usize,
    buf: Vec<i32>,
    frame: u64,
    samples: u64,
    min_frame: u32,
    max_frame: u32,
    min_block: usize,
}

fn sample_rate_code(rate: u32) -> u8 {
    match rate {
        88200 => 1,
        176400 => 2,
        192000 => 3,
        8000 => 4,
        16000 => 5,
        22050 => 6,
        24000 => 7,
        32000 => 8,
        44100 => 9,
        48000 => 10,
        96000 => 11,
        _ => 0,
    }
}

impl<W: Write + Seek> FlacWriter<W> {
    /// 16-bit, 1 or 2 channels.
    pub fn new(mut out: W, rate: u32, channels: usize) -> Result<Self, EncodeError> {
        if !(1..=2).contains(&channels) {
            return Err(EncodeError("FLAC export takes 1 or 2 channels".into()));
        }
        out.write_all(b"fLaC")?;
        out.write_all(&[0x80, 0, 0, 34])?;
        out.write_all(&[0u8; 34])?;
        Ok(FlacWriter {
            out,
            rate,
            channels,
            buf: Vec::with_capacity(BLOCK * channels),
            frame: 0,
            samples: 0,
            min_frame: u32::MAX,
            max_frame: 0,
            min_block: BLOCK,
        })
    }

    /// Interleaved float samples in -1..1.
    pub fn write(&mut self, samples: &[f32]) -> Result<(), EncodeError> {
        for s in samples {
            self.buf.push((s.clamp(-1.0, 1.0) * 32767.0).round() as i32);
            if self.buf.len() == BLOCK * self.channels {
                self.flush_block()?;
            }
        }
        Ok(())
    }

    fn flush_block(&mut self) -> Result<(), EncodeError> {
        let ch = self.channels;
        let n = self.buf.len() / ch;
        if n == 0 {
            return Ok(());
        }
        let chan = |c: usize| -> Vec<i64> {
            self.buf[c..]
                .iter()
                .step_by(ch)
                .map(|&v| v as i64)
                .collect()
        };
        let mut b = Bits::new();
        b.put(0xFFF8, 16);
        let bs_code: u64 = if n == BLOCK { 12 } else { 7 };
        b.put(bs_code, 4);
        b.put(sample_rate_code(self.rate) as u64, 4);
        // Channels and their codings.
        let (assignment, subframes): (u64, Vec<(Vec<i64>, u32)>) = if ch == 1 {
            (0, vec![(chan(0), 16)])
        } else {
            let (l, r) = (chan(0), chan(1));
            let side: Vec<i64> = l.iter().zip(&r).map(|(a, b)| a - b).collect();
            let mid: Vec<i64> = l.iter().zip(&r).map(|(a, b)| (a + b) >> 1).collect();
            let cost = |x: &[i64], bps| plan_channel(x, bps).bits;
            let (cl, cr, cs, cm) = (cost(&l, 16), cost(&r, 16), cost(&side, 17), cost(&mid, 16));
            let options = [(1u64, cl + cr), (8, cl + cs), (9, cs + cr), (10, cm + cs)];
            let (a, _) = *options.iter().min_by_key(|o| o.1).unwrap();
            let subs = match a {
                1 => vec![(l, 16), (r, 16)],
                8 => vec![(l, 16), (side, 17)],
                9 => vec![(side, 17), (r, 16)],
                _ => vec![(mid, 16), (side, 17)],
            };
            (a, subs)
        };
        b.put(assignment, 4);
        b.put(4, 3); // 16 bits per sample
        b.put(0, 1);
        // Frame number, UTF-8 coded.
        let mut num = [0u8; 7];
        let len = utf8_number(self.frame, &mut num);
        for &x in &num[..len] {
            b.put(x as u64, 8);
        }
        if bs_code == 7 {
            b.put((n - 1) as u64, 16);
        }
        let crc = crc8(&b.out);
        b.put(crc as u64, 8);
        for (x, bps) in &subframes {
            let plan = plan_channel(x, *bps);
            write_subframe(&mut b, x, *bps, &plan);
        }
        b.align();
        let crc = crc16(&b.out);
        b.put(crc as u64, 16);
        self.out.write_all(&b.out)?;
        let size = b.out.len() as u32;
        self.min_frame = self.min_frame.min(size);
        self.max_frame = self.max_frame.max(size);
        self.min_block = self.min_block.min(n);
        self.samples += n as u64;
        self.frame += 1;
        self.buf.clear();
        Ok(())
    }

    pub fn finish(mut self) -> Result<W, EncodeError> {
        self.flush_block()?;
        let mut si = Bits::new();
        // The last block may be short; min block size covers it only when it is the only one.
        let min_block = if self.frame > 1 {
            BLOCK
        } else {
            self.min_block
        };
        si.put(min_block as u64, 16);
        si.put(BLOCK as u64, 16);
        si.put(
            if self.frame == 0 {
                0
            } else {
                self.min_frame as u64
            },
            24,
        );
        si.put(self.max_frame as u64, 24);
        si.put(self.rate as u64, 20);
        si.put(self.channels as u64 - 1, 3);
        si.put(15, 5);
        si.put(self.samples >> 32, 4);
        si.put(self.samples & 0xFFFF_FFFF, 32);
        si.out.extend_from_slice(&[0u8; 16]);
        self.out.seek(SeekFrom::Start(8))?;
        self.out.write_all(&si.out)?;
        self.out.seek(SeekFrom::End(0))?;
        Ok(self.out)
    }
}

fn utf8_number(v: u64, out: &mut [u8; 7]) -> usize {
    if v < 0x80 {
        out[0] = v as u8;
        return 1;
    }
    let len = match v {
        0..0x800 => 2,
        0x800..0x1_0000 => 3,
        0x1_0000..0x20_0000 => 4,
        0x20_0000..0x400_0000 => 5,
        0x400_0000..0x8000_0000 => 6,
        _ => 7,
    };
    let mut x = v;
    for i in (1..len).rev() {
        out[i] = 0x80 | (x & 0x3F) as u8;
        x >>= 6;
    }
    out[0] = ((0xFF00u16 >> len) as u8) | x as u8;
    len
}

#[cfg(test)]
mod tests {
    use super::*;

    fn round_trip(samples: &[f32], channels: usize) -> (Vec<i32>, usize) {
        let mut w = FlacWriter::new(std::io::Cursor::new(Vec::new()), 48000, channels).unwrap();
        // Uneven chunks, to cross block boundaries.
        for c in samples.chunks(1000 * channels) {
            w.write(c).unwrap();
        }
        let bytes = w.finish().unwrap().into_inner();
        let size = bytes.len();
        let mut r = claxon::FlacReader::new(std::io::Cursor::new(bytes)).unwrap();
        assert_eq!(r.streaminfo().channels as usize, channels);
        assert_eq!(
            r.streaminfo().samples,
            Some((samples.len() / channels) as u64)
        );
        (r.samples().map(|s| s.unwrap()).collect(), size)
    }

    #[test]
    fn stereo_and_mono_round_trip_losslessly_and_compress() {
        let n = 48000 + 123;
        let mut s = Vec::with_capacity(n * 2);
        for i in 0..n {
            let t = i as f32 / 48000.0;
            let l = (t * 440.0 * std::f32::consts::TAU).sin() * 0.5;
            let r = l * 0.8 + (t * 3.0).sin() * 0.1;
            s.extend([l, r]);
        }
        let want: Vec<i32> = s.iter().map(|v| (v * 32767.0).round() as i32).collect();
        let (got, size) = round_trip(&s, 2);
        assert_eq!(got, want);
        assert!(size < n * 4 / 2, "{size} bytes: tones compress");
        let mono: Vec<f32> = s.iter().step_by(2).copied().collect();
        let (got, _) = round_trip(&mono, 1);
        assert_eq!(got, want.iter().step_by(2).copied().collect::<Vec<_>>());
    }

    #[test]
    fn noise_and_silence_round_trip() {
        let mut x = 12345u32;
        let mut s: Vec<f32> = (0..10_000)
            .map(|_| {
                x = x.wrapping_mul(1664525).wrapping_add(1013904223);
                (x >> 8) as f32 / (1 << 24) as f32 * 2.0 - 1.0
            })
            .collect();
        s.extend(std::iter::repeat_n(0.0, 9000));
        let want: Vec<i32> = s.iter().map(|v| (v * 32767.0).round() as i32).collect();
        assert_eq!(round_trip(&s, 2).0, want);
    }
}
