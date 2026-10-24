//! Median-cut palettes over a 15-bit colour histogram, nearest-colour lookup with a cache, and
//! Floyd–Steinberg dithering.

/// Histogram bin of a colour: 5 bits per channel.
fn bin(r: u8, g: u8, b: u8) -> usize {
    ((r as usize >> 3) << 10) | ((g as usize >> 3) << 5) | (b as usize >> 3)
}

/// Accumulates colours (optionally over many frames) for a palette.
#[derive(Clone)]
pub struct Histogram {
    count: Vec<u32>,
    sum: Vec<[u64; 3]>,
}

impl Default for Histogram {
    fn default() -> Self {
        Histogram {
            count: vec![0; 1 << 15],
            sum: vec![[0; 3]; 1 << 15],
        }
    }
}

impl Histogram {
    /// Adds the opaque pixels (alpha ≥ 128) of an RGBA buffer.
    pub fn add_rgba(&mut self, rgba: &[u8]) {
        for p in rgba.chunks_exact(4) {
            if p[3] >= 128 {
                let i = bin(p[0], p[1], p[2]);
                self.count[i] += 1;
                let s = &mut self.sum[i];
                s[0] += p[0] as u64;
                s[1] += p[1] as u64;
                s[2] += p[2] as u64;
            }
        }
    }

    /// Up to `max` colours by median cut: the box with the most pixels × widest channel range
    /// is split at its pixel median along that channel; each colour is its box's exact mean.
    pub fn palette(&self, max: usize) -> Palette {
        let mut bins: Vec<usize> = (0..1 << 15).filter(|&i| self.count[i] > 0).collect();
        if bins.is_empty() {
            return Palette::new(vec![[0, 0, 0]]);
        }
        let mut boxes = vec![(0usize, bins.len())];
        let chan = |i: usize, c: usize| (i >> (10 - 5 * c)) & 31;
        while boxes.len() < max.max(1) {
            // Pick the box to split.
            let mut best = None;
            for (k, &(s, e)) in boxes.iter().enumerate() {
                if e - s < 2 {
                    continue;
                }
                let (mut lo, mut hi) = ([31; 3], [0; 3]);
                let mut n = 0u64;
                for &b in &bins[s..e] {
                    n += self.count[b] as u64;
                    for c in 0..3 {
                        lo[c] = lo[c].min(chan(b, c));
                        hi[c] = hi[c].max(chan(b, c));
                    }
                }
                let (axis, range) = (0..3)
                    .map(|c| (c, hi[c] - lo[c]))
                    .max_by_key(|x| x.1)
                    .unwrap();
                let score = n * (range as u64 + 1);
                if best.is_none_or(|(_, sc, _)| score > sc) {
                    best = Some((k, score, axis));
                }
            }
            let Some((k, _, axis)) = best else { break };
            let (s, e) = boxes[k];
            bins[s..e].sort_by_key(|&b| chan(b, axis));
            let total: u64 = bins[s..e].iter().map(|&b| self.count[b] as u64).sum();
            let mut acc = 0u64;
            let mut cut = s + 1;
            for (j, &b) in bins[s..e].iter().enumerate() {
                acc += self.count[b] as u64;
                if acc * 2 >= total {
                    cut = (s + j + 1).clamp(s + 1, e - 1);
                    break;
                }
            }
            boxes[k] = (s, cut);
            boxes.push((cut, e));
        }
        let colors = boxes
            .iter()
            .map(|&(s, e)| {
                let (mut n, mut sum) = (0u64, [0u64; 3]);
                for &b in &bins[s..e] {
                    n += self.count[b] as u64;
                    for (acc, v) in sum.iter_mut().zip(self.sum[b]) {
                        *acc += v;
                    }
                }
                sum.map(|v| ((v + n / 2) / n.max(1)) as u8)
            })
            .collect();
        Palette::new(colors)
    }
}

/// A palette with a nearest-colour cache (by 15-bit bin).
#[derive(Clone)]
pub struct Palette {
    pub colors: Vec<[u8; 3]>,
    cache: Vec<u16>,
}

const EMPTY: u16 = u16::MAX;

impl Palette {
    pub fn new(colors: Vec<[u8; 3]>) -> Self {
        Palette {
            colors,
            cache: vec![EMPTY; 1 << 15],
        }
    }

    /// Index of the closest colour (squared distance, weighted toward green as the eye is).
    pub fn nearest(&mut self, r: u8, g: u8, b: u8) -> u8 {
        let k = bin(r, g, b);
        if self.cache[k] != EMPTY {
            return self.cache[k] as u8;
        }
        // Search from the bin's centre so every colour in the bin maps alike.
        let (cr, cg, cb) = (
            ((r >> 3) << 3 | 4) as i32,
            ((g >> 3) << 3 | 4) as i32,
            ((b >> 3) << 3 | 4) as i32,
        );
        let i = self
            .colors
            .iter()
            .enumerate()
            .min_by_key(|(_, c)| {
                let (dr, dg, db) = (c[0] as i32 - cr, c[1] as i32 - cg, c[2] as i32 - cb);
                2 * dr * dr + 4 * dg * dg + 3 * db * db
            })
            .map_or(0, |(i, _)| i);
        self.cache[k] = i as u16;
        i as u8
    }

    /// Maps an RGBA frame to indices. Pixels with alpha < 128 get `transparent` when given.
    /// Dithering diffuses each pixel's error to its neighbours (Floyd–Steinberg, serpentine).
    pub fn index(
        &mut self,
        width: usize,
        rgba: &[u8],
        dither: bool,
        transparent: Option<u8>,
    ) -> Vec<u8> {
        let n = rgba.len() / 4;
        let height = n / width.max(1);
        let mut out = vec![0u8; n];
        if !dither {
            for (i, p) in rgba.chunks_exact(4).enumerate() {
                out[i] = match transparent {
                    Some(t) if p[3] < 128 => t,
                    _ => self.nearest(p[0], p[1], p[2]),
                };
            }
            return out;
        }
        // Error rows (current and next), in 1/16 units, with a pixel of padding each side.
        let mut cur = vec![[0i32; 3]; width + 2];
        let mut next = vec![[0i32; 3]; width + 2];
        for y in 0..height {
            let rtl = y % 2 == 1;
            for step in 0..width {
                let x = if rtl { width - 1 - step } else { step };
                let i = y * width + x;
                let p = &rgba[i * 4..i * 4 + 4];
                if let (Some(t), true) = (transparent, p[3] < 128) {
                    out[i] = t;
                    continue;
                }
                let e = cur[x + 1];
                let want = [0, 1, 2].map(|c| (p[c] as i32 + e[c] / 16).clamp(0, 255));
                let k = self.nearest(want[0] as u8, want[1] as u8, want[2] as u8);
                out[i] = k;
                let got = self.colors[k as usize];
                let d = [0, 1, 2].map(|c| want[c] - got[c] as i32);
                let (fwd, back) = if rtl { (x, x + 2) } else { (x + 2, x) };
                for c in 0..3 {
                    cur[fwd][c] += d[c] * 7;
                    next[back][c] += d[c] * 3;
                    next[x + 1][c] += d[c] * 5;
                    next[fwd][c] += d[c];
                }
            }
            std::mem::swap(&mut cur, &mut next);
            next.iter_mut().for_each(|e| *e = [0; 3]);
        }
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn median_cut_finds_the_distinct_colours() {
        let mut h = Histogram::default();
        let mut px = Vec::new();
        for c in [[255u8, 0, 0], [0, 255, 0], [0, 0, 255], [250, 250, 250]] {
            for _ in 0..100 {
                px.extend_from_slice(&[c[0], c[1], c[2], 255]);
            }
        }
        h.add_rgba(&px);
        let mut p = h.palette(4);
        assert_eq!(p.colors.len(), 4);
        for c in [[255u8, 0, 0], [0, 255, 0], [0, 0, 255], [250, 250, 250]] {
            let i = p.nearest(c[0], c[1], c[2]) as usize;
            assert_eq!(p.colors[i], c);
        }
    }

    #[test]
    fn dithering_keeps_the_average_colour() {
        // A flat mid grey with a black-and-white palette dithers to about half white.
        let mut p = Palette::new(vec![[0, 0, 0], [255, 255, 255]]);
        let px: Vec<u8> = (0..64 * 64).flat_map(|_| [128, 128, 128, 255]).collect();
        let idx = p.index(64, &px, true, None);
        let white = idx.iter().filter(|&&i| i == 1).count() as f32 / idx.len() as f32;
        assert!((white - 0.5).abs() < 0.03, "{white}");
        let flat = p.index(64, &px, false, None);
        assert!(flat.iter().all(|&i| i == flat[0]));
    }

    #[test]
    fn transparent_pixels_get_the_reserved_index() {
        let mut p = Palette::new(vec![[10, 10, 10]]);
        let idx = p.index(2, &[10, 10, 10, 255, 0, 0, 0, 0], false, Some(1));
        assert_eq!(idx, [0, 1]);
    }
}
