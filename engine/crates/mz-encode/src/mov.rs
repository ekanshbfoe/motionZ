//! QuickTime MOV (also valid as ISO-BMFF MP4 with the `isom` brand): samples are written to one
//! `mdat` as they arrive; sample tables are kept in memory and written into `moov` at the end.
//! One sample per chunk, 64-bit chunk offsets, no composition offsets (encoders run without
//! B-frames).

use std::io::{Seek, SeekFrom, Write};

use crate::EncodeError;

#[derive(Clone, Debug, PartialEq)]
pub enum MovCodec {
    /// `avcC` record.
    Avc(Vec<u8>),
    /// `hvcC` record.
    Hevc(Vec<u8>),
    /// AAC `AudioSpecificConfig`.
    Aac(Vec<u8>),
}

#[derive(Clone, Debug, PartialEq)]
pub struct MovTrack {
    pub codec: MovCodec,
    /// Video size, or (sample rate, channels) for audio.
    pub width: u32,
    pub height: u32,
    pub rate: u32,
    pub channels: u16,
}

impl MovTrack {
    fn is_video(&self) -> bool {
        !matches!(self.codec, MovCodec::Aac(_))
    }
    fn timescale(&self) -> u32 {
        if self.is_video() {
            90_000
        } else {
            self.rate
        }
    }
}

#[derive(Default)]
struct Table {
    sizes: Vec<u32>,
    offsets: Vec<u64>,
    /// Decode times in the track's timescale.
    times: Vec<u64>,
    keys: Vec<u32>,
    last_duration: u64,
}

pub struct MovWriter<W: Write + Seek> {
    out: W,
    quicktime: bool,
    tracks: Vec<MovTrack>,
    tables: Vec<Table>,
    mdat_start: u64,
}

/// µs → track ticks, to the nearest tick. Truncating puts every frame whose µs time was itself
/// rounded down (frame 1 at 30 fps is 33 333 µs) one tick (11 µs at 90 kHz) early.
fn ticks(us: i64, scale: i128) -> u64 {
    ((us as i128 * scale + 500_000) / 1_000_000) as u64
}

fn boxed(kind: &[u8; 4], body: &[u8]) -> Vec<u8> {
    let mut v = Vec::with_capacity(body.len() + 8);
    v.extend_from_slice(&(body.len() as u32 + 8).to_be_bytes());
    v.extend_from_slice(kind);
    v.extend_from_slice(body);
    v
}

fn full(kind: &[u8; 4], version: u8, flags: u32, body: &[u8]) -> Vec<u8> {
    let mut b = Vec::with_capacity(body.len() + 4);
    b.push(version);
    b.extend_from_slice(&flags.to_be_bytes()[1..]);
    b.extend_from_slice(body);
    boxed(kind, &b)
}

const MATRIX: [u32; 9] = [0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x4000_0000];

fn matrix() -> Vec<u8> {
    MATRIX.iter().flat_map(|v| v.to_be_bytes()).collect()
}

/// An MPEG-4 descriptor with a 4-byte length.
fn descriptor(tag: u8, body: &[u8]) -> Vec<u8> {
    let n = body.len() as u32;
    let mut v = vec![
        tag,
        0x80 | (n >> 21) as u8 & 0x7F,
        0x80 | (n >> 14) as u8 & 0x7F,
        0x80 | (n >> 7) as u8 & 0x7F,
        n as u8 & 0x7F,
    ];
    v.extend_from_slice(body);
    v
}

impl<W: Write + Seek> MovWriter<W> {
    /// `quicktime` writes a `.mov` (`qt  ` brand); otherwise an `.mp4` (`isom`).
    pub fn new(mut out: W, quicktime: bool, tracks: Vec<MovTrack>) -> Result<Self, EncodeError> {
        let ftyp = if quicktime {
            boxed(b"ftyp", b"qt  \x00\x00\x02\x00qt  ")
        } else {
            boxed(b"ftyp", b"isom\x00\x00\x02\x00isomiso2mp41")
        };
        out.write_all(&ftyp)?;
        // mdat with a 64-bit size patched in `finish`.
        out.write_all(&1u32.to_be_bytes())?;
        out.write_all(b"mdat")?;
        out.write_all(&0u64.to_be_bytes())?;
        let mdat_start = out.stream_position()? - 16;
        let n = tracks.len();
        Ok(MovWriter {
            out,
            quicktime,
            tracks,
            tables: (0..n).map(|_| Table::default()).collect(),
            mdat_start,
        })
    }

    /// One access unit (length-prefixed NALs for video, a raw AAC frame for audio), in decode
    /// order with presentation time `pts_us` and duration `duration_us`.
    pub fn write(
        &mut self,
        track: usize,
        pts_us: i64,
        duration_us: i64,
        keyframe: bool,
        data: &[u8],
    ) -> Result<(), EncodeError> {
        let scale = self.tracks[track].timescale() as i128;
        let t = &mut self.tables[track];
        let offset = self.out.stream_position()?;
        self.out.write_all(data)?;
        t.sizes.push(data.len() as u32);
        t.offsets.push(offset);
        t.times.push(ticks(pts_us.max(0), scale));
        t.last_duration = ticks(duration_us.max(1), scale);
        if keyframe {
            t.keys.push(t.sizes.len() as u32);
        }
        Ok(())
    }

    pub fn finish(mut self) -> Result<W, EncodeError> {
        let end = self.out.stream_position()?;
        self.out.seek(SeekFrom::Start(self.mdat_start + 8))?;
        self.out.write_all(&(end - self.mdat_start).to_be_bytes())?;
        self.out.seek(SeekFrom::Start(end))?;
        let movie_scale = 1000u64;
        let mut traks = Vec::new();
        let mut movie_duration = 0u64;
        for (i, (tr, t)) in self.tracks.iter().zip(&self.tables).enumerate() {
            let scale = tr.timescale() as u64;
            let durations: Vec<u64> = t
                .times
                .windows(2)
                .map(|w| w[1].saturating_sub(w[0]).max(1))
                .chain(std::iter::once(t.last_duration.max(1)))
                .take(t.times.len())
                .collect();
            let media_duration: u64 = durations.iter().sum();
            let track_duration = media_duration * movie_scale / scale;
            movie_duration = movie_duration.max(track_duration);
            traks.push(self.trak(i, tr, t, &durations, media_duration, track_duration));
        }
        let mut mvhd = Vec::new();
        mvhd.extend_from_slice(&[0u8; 8]);
        mvhd.extend_from_slice(&(movie_scale as u32).to_be_bytes());
        mvhd.extend_from_slice(&(movie_duration as u32).to_be_bytes());
        mvhd.extend_from_slice(&0x10000u32.to_be_bytes());
        mvhd.extend_from_slice(&0x100u16.to_be_bytes());
        mvhd.extend_from_slice(&[0u8; 10]);
        mvhd.extend(matrix());
        mvhd.extend_from_slice(&[0u8; 24]);
        mvhd.extend_from_slice(&(self.tracks.len() as u32 + 1).to_be_bytes());
        let mut moov = full(b"mvhd", 0, 0, &mvhd);
        for t in traks {
            moov.extend(t);
        }
        self.out.write_all(&boxed(b"moov", &moov))?;
        Ok(self.out)
    }

    fn trak(
        &self,
        index: usize,
        tr: &MovTrack,
        t: &Table,
        durations: &[u64],
        media_duration: u64,
        track_duration: u64,
    ) -> Vec<u8> {
        let video = tr.is_video();
        let mut tkhd = Vec::new();
        tkhd.extend_from_slice(&[0u8; 8]);
        tkhd.extend_from_slice(&(index as u32 + 1).to_be_bytes());
        tkhd.extend_from_slice(&[0u8; 4]);
        tkhd.extend_from_slice(&(track_duration as u32).to_be_bytes());
        tkhd.extend_from_slice(&[0u8; 8]);
        tkhd.extend_from_slice(&0u16.to_be_bytes());
        tkhd.extend_from_slice(&0u16.to_be_bytes());
        tkhd.extend_from_slice(&(if video { 0u16 } else { 0x100 }).to_be_bytes());
        tkhd.extend_from_slice(&[0u8; 2]);
        tkhd.extend(matrix());
        let (w, h) = if video { (tr.width, tr.height) } else { (0, 0) };
        tkhd.extend_from_slice(&(w << 16).to_be_bytes());
        tkhd.extend_from_slice(&(h << 16).to_be_bytes());
        let tkhd = full(b"tkhd", 0, 7, &tkhd);

        let mut mdhd = Vec::new();
        mdhd.extend_from_slice(&[0u8; 8]);
        mdhd.extend_from_slice(&tr.timescale().to_be_bytes());
        mdhd.extend_from_slice(&(media_duration as u32).to_be_bytes());
        mdhd.extend_from_slice(&0x55C4u16.to_be_bytes()); // "und"
        mdhd.extend_from_slice(&[0u8; 2]);
        let mdhd = full(b"mdhd", 0, 0, &mdhd);
        let mut hdlr = Vec::new();
        hdlr.extend_from_slice(if self.quicktime { b"mhlr" } else { b"\0\0\0\0" });
        hdlr.extend_from_slice(if video { b"vide" } else { b"soun" });
        hdlr.extend_from_slice(&[0u8; 12]);
        hdlr.extend_from_slice(if video {
            b"VideoHandler\0"
        } else {
            b"SoundHandler\0"
        });
        let hdlr = full(b"hdlr", 0, 0, &hdlr);

        let header = if video {
            full(b"vmhd", 0, 1, &[0u8; 8])
        } else {
            full(b"smhd", 0, 0, &[0u8; 4])
        };
        let dref = full(
            b"dref",
            0,
            0,
            &[&1u32.to_be_bytes()[..], &full(b"url ", 0, 1, &[])].concat(),
        );
        let dinf = boxed(b"dinf", &dref);

        let stsd = full(
            b"stsd",
            0,
            0,
            &[&1u32.to_be_bytes()[..], &sample_entry(tr)].concat(),
        );
        // Run-length decode times.
        let mut stts = Vec::new();
        let mut runs: Vec<(u32, u64)> = Vec::new();
        for &d in durations {
            match runs.last_mut() {
                Some((n, v)) if *v == d => *n += 1,
                _ => runs.push((1, d)),
            }
        }
        stts.extend_from_slice(&(runs.len() as u32).to_be_bytes());
        for (n, d) in runs {
            stts.extend_from_slice(&n.to_be_bytes());
            stts.extend_from_slice(&(d as u32).to_be_bytes());
        }
        let stts = full(b"stts", 0, 0, &stts);
        let mut stsc = 1u32.to_be_bytes().to_vec();
        for v in [1u32, 1, 1] {
            stsc.extend_from_slice(&v.to_be_bytes());
        }
        let stsc = full(b"stsc", 0, 0, &stsc);
        let mut stsz = 0u32.to_be_bytes().to_vec();
        stsz.extend_from_slice(&(t.sizes.len() as u32).to_be_bytes());
        for s in &t.sizes {
            stsz.extend_from_slice(&s.to_be_bytes());
        }
        let stsz = full(b"stsz", 0, 0, &stsz);
        let mut co64 = (t.offsets.len() as u32).to_be_bytes().to_vec();
        for o in &t.offsets {
            co64.extend_from_slice(&o.to_be_bytes());
        }
        let co64 = full(b"co64", 0, 0, &co64);
        let mut stbl = [stsd, stts, stsc, stsz, co64].concat();
        if video && t.keys.len() < t.sizes.len() {
            let mut stss = (t.keys.len() as u32).to_be_bytes().to_vec();
            for k in &t.keys {
                stss.extend_from_slice(&k.to_be_bytes());
            }
            stbl.extend(full(b"stss", 0, 0, &stss));
        }
        let minf = boxed(b"minf", &[header, dinf, boxed(b"stbl", &stbl)].concat());
        let mdia = boxed(b"mdia", &[mdhd, hdlr, minf].concat());
        boxed(b"trak", &[tkhd, mdia].concat())
    }
}

fn sample_entry(tr: &MovTrack) -> Vec<u8> {
    match &tr.codec {
        MovCodec::Avc(c) | MovCodec::Hevc(c) => {
            let (kind, cfg) = match &tr.codec {
                MovCodec::Avc(_) => (b"avc1", boxed(b"avcC", c)),
                _ => (b"hvc1", boxed(b"hvcC", c)),
            };
            let mut v = vec![0u8; 6];
            v.extend_from_slice(&1u16.to_be_bytes());
            v.extend_from_slice(&[0u8; 16]);
            v.extend_from_slice(&(tr.width as u16).to_be_bytes());
            v.extend_from_slice(&(tr.height as u16).to_be_bytes());
            v.extend_from_slice(&0x0048_0000u32.to_be_bytes());
            v.extend_from_slice(&0x0048_0000u32.to_be_bytes());
            v.extend_from_slice(&0u32.to_be_bytes());
            v.extend_from_slice(&1u16.to_be_bytes());
            let mut name = [0u8; 32];
            name[0] = 7;
            name[1..8].copy_from_slice(b"motionZ");
            v.extend_from_slice(&name);
            v.extend_from_slice(&0x18u16.to_be_bytes());
            v.extend_from_slice(&(-1i16).to_be_bytes());
            v.extend(cfg);
            boxed(kind, &v)
        }
        MovCodec::Aac(asc) => {
            let mut v = vec![0u8; 6];
            v.extend_from_slice(&1u16.to_be_bytes());
            v.extend_from_slice(&[0u8; 8]);
            v.extend_from_slice(&tr.channels.to_be_bytes());
            v.extend_from_slice(&16u16.to_be_bytes());
            v.extend_from_slice(&[0u8; 4]);
            v.extend_from_slice(&((tr.rate.min(65535)) << 16).to_be_bytes());
            // ES descriptor: decoder config (AAC, audio stream) with the AudioSpecificConfig.
            let mut dc = vec![0x40, 0x15, 0, 0, 0];
            dc.extend_from_slice(&0u32.to_be_bytes());
            dc.extend_from_slice(&0u32.to_be_bytes());
            dc.extend(descriptor(0x05, asc));
            let mut es = vec![0, 1, 0];
            es.extend(descriptor(0x04, &dc));
            es.extend(descriptor(0x06, &[0x02]));
            v.extend(full(b"esds", 0, 0, &descriptor(0x03, &es)));
            boxed(b"mp4a", &v)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::ticks;

    /// Frame times (ns, rounded to µs as MediaCodec carries them) land on their exact tick.
    #[test]
    fn frame_times_land_on_their_exact_tick() {
        for (num, den, step) in [
            (30i64, 1i64, 3000u64),
            (24, 1, 3750),
            (25, 1, 3600),
            (60, 1, 1500),
            (30000, 1001, 3003),
        ] {
            for n in 0..600i64 {
                let us = (n * 1_000_000_000 * den / num + 500) / 1000;
                assert_eq!(ticks(us, 90_000), n as u64 * step, "{num}/{den} frame {n}");
            }
        }
        assert_eq!(ticks(21_333, 48_000), 1024);
    }
}
