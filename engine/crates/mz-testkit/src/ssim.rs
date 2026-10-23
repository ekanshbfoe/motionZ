use crate::image::Rgba8Image;

/// Mean SSIM over 8×8 windows (stride 4) on Rec.709 luma, premultiplied over black.
/// Returns 1.0 for identical images.
pub fn mean_ssim(a: &Rgba8Image, b: &Rgba8Image) -> f64 {
    assert_eq!(
        (a.width, a.height),
        (b.width, b.height),
        "ssim needs equal sizes"
    );
    let la = luma(a);
    let lb = luma(b);
    let (w, h) = (a.width as usize, a.height as usize);
    const WIN: usize = 8;
    const STRIDE: usize = 4;
    const C1: f64 = (0.01 * 255.0) * (0.01 * 255.0);
    const C2: f64 = (0.03 * 255.0) * (0.03 * 255.0);
    if w < WIN || h < WIN {
        return if la == lb {
            1.0
        } else {
            global_ssim(&la, &lb, C1, C2)
        };
    }
    let mut total = 0.0;
    let mut count = 0usize;
    let mut y = 0;
    while y + WIN <= h {
        let mut x = 0;
        while x + WIN <= w {
            let (mut sa, mut sb, mut saa, mut sbb, mut sab) = (0.0, 0.0, 0.0, 0.0, 0.0);
            for yy in y..y + WIN {
                for xx in x..x + WIN {
                    let (p, q) = (la[yy * w + xx], lb[yy * w + xx]);
                    sa += p;
                    sb += q;
                    saa += p * p;
                    sbb += q * q;
                    sab += p * q;
                }
            }
            let n = (WIN * WIN) as f64;
            let (ma, mb) = (sa / n, sb / n);
            let va = saa / n - ma * ma;
            let vb = sbb / n - mb * mb;
            let cov = sab / n - ma * mb;
            total += ((2.0 * ma * mb + C1) * (2.0 * cov + C2))
                / ((ma * ma + mb * mb + C1) * (va + vb + C2));
            count += 1;
            x += STRIDE;
        }
        y += STRIDE;
    }
    total / count as f64
}

fn global_ssim(a: &[f64], b: &[f64], c1: f64, c2: f64) -> f64 {
    let n = a.len() as f64;
    let ma = a.iter().sum::<f64>() / n;
    let mb = b.iter().sum::<f64>() / n;
    let va = a.iter().map(|p| (p - ma).powi(2)).sum::<f64>() / n;
    let vb = b.iter().map(|q| (q - mb).powi(2)).sum::<f64>() / n;
    let cov = a
        .iter()
        .zip(b)
        .map(|(p, q)| (p - ma) * (q - mb))
        .sum::<f64>()
        / n;
    ((2.0 * ma * mb + c1) * (2.0 * cov + c2)) / ((ma * ma + mb * mb + c1) * (va + vb + c2))
}

fn luma(img: &Rgba8Image) -> Vec<f64> {
    img.pixels
        .chunks_exact(4)
        .map(|p| {
            let a = p[3] as f64 / 255.0;
            (0.2126 * p[0] as f64 + 0.7152 * p[1] as f64 + 0.0722 * p[2] as f64) * a
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn gradient() -> Rgba8Image {
        Rgba8Image::from_fn(32, 32, |x, y| [(x * 8) as u8, (y * 8) as u8, 128, 255])
    }

    #[test]
    fn identical_is_one() {
        let g = gradient();
        assert!((mean_ssim(&g, &g) - 1.0).abs() < 1e-12);
    }

    #[test]
    fn noise_lowers_score() {
        let g = gradient();
        let noisy = Rgba8Image::from_fn(32, 32, |x, y| {
            let p = g.get(x, y);
            let n = if (x * 7 + y * 13) % 3 == 0 { 60 } else { 0 };
            [p[0].saturating_add(n), p[1], p[2], 255]
        });
        let s = mean_ssim(&g, &noisy);
        assert!(s < 0.95 && s > 0.0, "ssim {s}");
    }
}
