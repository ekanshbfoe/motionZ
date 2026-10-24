//! Adobe/Resolve `.cube` 3D LUTs, packed into a 2D strip texture: blue slices side by side, so
//! a shader can look colours up with two 2D samples (no 3D textures needed).

/// A 3D colour lookup table: `size`³ RGB entries, red varying fastest.
#[derive(Clone, Debug, PartialEq)]
pub struct Lut {
    pub size: u32,
    pub data: Vec<[f32; 3]>,
}

/// Largest LUT accepted (65³ is the usual maximum; the strip is then 4225 px wide).
pub const MAX_SIZE: u32 = 65;

pub fn parse(text: &str) -> Result<Lut, String> {
    let mut size = 0u32;
    let (mut lo, mut hi) = ([0.0f32; 3], [1.0f32; 3]);
    let mut data = Vec::new();
    for (n, line) in text.lines().enumerate() {
        let line = line.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let mut parts = line.split_whitespace();
        let head = parts.next().unwrap_or("");
        let nums = |parts: std::str::SplitWhitespace<'_>| -> Result<Vec<f32>, String> {
            parts
                .map(|p| {
                    p.parse::<f32>()
                        .map_err(|_| format!("line {}: bad number {p}", n + 1))
                })
                .collect()
        };
        match head {
            "TITLE" => {}
            "LUT_3D_SIZE" => {
                size = parts
                    .next()
                    .and_then(|s| s.parse().ok())
                    .ok_or_else(|| format!("line {}: bad LUT_3D_SIZE", n + 1))?;
                if !(2..=MAX_SIZE).contains(&size) {
                    return Err(format!("LUT size {size} is outside 2..{MAX_SIZE}"));
                }
            }
            "LUT_1D_SIZE" => return Err("1D LUTs are not supported".into()),
            "DOMAIN_MIN" => {
                let v = nums(parts)?;
                lo = [v[0], v[1], v[2]];
            }
            "DOMAIN_MAX" => {
                let v = nums(parts)?;
                hi = [v[0], v[1], v[2]];
            }
            _ => {
                let mut v = vec![head
                    .parse::<f32>()
                    .map_err(|_| format!("line {}: unknown keyword {head}", n + 1))?];
                v.extend(nums(parts)?);
                if v.len() != 3 {
                    return Err(format!("line {}: expected three values", n + 1));
                }
                // Normalise the domain to 0..1.
                data.push([0, 1, 2].map(|i| (v[i] - lo[i]) / (hi[i] - lo[i]).max(1e-6)));
            }
        }
    }
    if size == 0 {
        return Err("missing LUT_3D_SIZE".into());
    }
    if data.len() != (size * size * size) as usize {
        return Err(format!(
            "expected {} entries, found {}",
            size.pow(3),
            data.len()
        ));
    }
    Ok(Lut { size, data })
}

impl Lut {
    /// The identity table (handy for tests).
    pub fn identity(size: u32) -> Lut {
        let s = (size - 1) as f32;
        let mut data = Vec::new();
        for b in 0..size {
            for g in 0..size {
                for r in 0..size {
                    data.push([r as f32 / s, g as f32 / s, b as f32 / s]);
                }
            }
        }
        Lut { size, data }
    }

    /// RGBA8 strip of `size² × size` pixels, top-down: pixel (r + b·size, g) holds entry (r, g, b).
    pub fn strip_rgba8(&self) -> (u32, u32, Vec<u8>) {
        let n = self.size as usize;
        let (w, h) = (n * n, n);
        let mut px = vec![0u8; w * h * 4];
        for b in 0..n {
            for g in 0..n {
                for r in 0..n {
                    let c = self.data[r + g * n + b * n * n];
                    let i = ((g * w) + r + b * n) * 4;
                    for k in 0..3 {
                        px[i + k] = (c[k].clamp(0.0, 1.0) * 255.0).round() as u8;
                    }
                    px[i + 3] = 255;
                }
            }
        }
        (w as u32, h as u32, px)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_tables_and_domains() {
        let text = "TITLE \"t\"\n# comment\nLUT_3D_SIZE 2\nDOMAIN_MIN 0 0 0\nDOMAIN_MAX 2 2 2\n\
                    0 0 0\n2 0 0\n0 2 0\n2 2 0\n0 0 2\n2 0 2\n0 2 2\n2 2 2\n";
        let lut = parse(text).unwrap();
        assert_eq!(lut, Lut::identity(2));
        let (w, h, px) = lut.strip_rgba8();
        assert_eq!((w, h), (4, 2));
        // (r=1, g=0, b=1) sits at pixel (1 + 1·2, 0): magenta.
        assert_eq!(&px[3 * 4..3 * 4 + 4], &[255, 0, 255, 255]);
    }

    #[test]
    fn rejects_bad_tables() {
        assert!(parse("0 0 0\n").is_err());
        assert!(parse("LUT_3D_SIZE 2\n0 0 0\n").is_err());
        assert!(parse("LUT_3D_SIZE 900\n").is_err());
        assert!(parse("LUT_1D_SIZE 16\n").is_err());
        assert!(parse("LUT_3D_SIZE 2\nfoo 1 2\n").is_err());
    }
}
