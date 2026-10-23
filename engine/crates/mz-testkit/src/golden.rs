//! Golden-image assertions.
//!
//! Goldens live under `<crate>/tests/goldens/<backend>/<name>.png`. Set `MZ_UPDATE_GOLDENS=1`
//! to write the current output as the new golden (reviewed through git diffs, never automatic).
//! On mismatch the actual image and a diff map are written next to the target dir for inspection.

use std::path::{Path, PathBuf};

use crate::image::Rgba8Image;
use crate::ssim::mean_ssim;

#[derive(Clone, Copy, Debug)]
pub struct Tolerance {
    /// Largest allowed absolute difference in any channel of any pixel.
    pub max_channel_delta: u8,
    /// Smallest allowed mean SSIM.
    pub min_ssim: f64,
}

impl Tolerance {
    /// For the deterministic host reference (Mesa llvmpipe).
    pub const EXACT_ISH: Tolerance = Tolerance {
        max_channel_delta: 2,
        min_ssim: 0.999,
    };
    /// For GPU families on real devices.
    pub const DEVICE: Tolerance = Tolerance {
        max_channel_delta: 12,
        min_ssim: 0.98,
    };
}

#[derive(Debug, Clone, PartialEq)]
pub struct Comparison {
    pub max_channel_delta: u8,
    pub differing_pixels: usize,
    pub ssim: f64,
}

impl Comparison {
    pub fn passes(&self, tol: Tolerance) -> bool {
        self.max_channel_delta <= tol.max_channel_delta && self.ssim >= tol.min_ssim
    }
}

pub fn compare(expected: &Rgba8Image, actual: &Rgba8Image) -> Comparison {
    assert_eq!(
        (expected.width, expected.height),
        (actual.width, actual.height),
        "golden size mismatch"
    );
    let mut max = 0u8;
    let mut differing = 0usize;
    for (e, a) in expected
        .pixels
        .chunks_exact(4)
        .zip(actual.pixels.chunks_exact(4))
    {
        let d = e
            .iter()
            .zip(a)
            .map(|(x, y)| x.abs_diff(*y))
            .max()
            .unwrap_or(0);
        if d > 0 {
            differing += 1;
        }
        max = max.max(d);
    }
    Comparison {
        max_channel_delta: max,
        differing_pixels: differing,
        ssim: mean_ssim(expected, actual),
    }
}

/// Visualises differences: red intensity = channel delta (×4), over a dimmed copy of the expected image.
pub fn diff_image(expected: &Rgba8Image, actual: &Rgba8Image) -> Rgba8Image {
    Rgba8Image::from_fn(expected.width, expected.height, |x, y| {
        let (e, a) = (expected.get(x, y), actual.get(x, y));
        let d = e
            .iter()
            .zip(a.iter())
            .map(|(p, q)| p.abs_diff(*q))
            .max()
            .unwrap_or(0);
        if d == 0 {
            [e[0] / 4, e[1] / 4, e[2] / 4, 255]
        } else {
            [d.saturating_mul(4).max(64), 0, 0, 255]
        }
    })
}

/// Asserts `actual` matches the golden `name` for `backend`, or records it when updating.
pub fn assert_golden(
    crate_dir: &Path,
    backend: &str,
    name: &str,
    actual: &Rgba8Image,
    tol: Tolerance,
) {
    let path = golden_path(crate_dir, backend, name);
    if std::env::var_os("MZ_UPDATE_GOLDENS").is_some() {
        actual.write_png(&path).expect("write golden");
        return;
    }
    let expected = Rgba8Image::read_png(&path).unwrap_or_else(|e| {
        panic!(
            "missing golden {} ({e}); run with MZ_UPDATE_GOLDENS=1 to create it",
            path.display()
        )
    });
    let cmp = compare(&expected, actual);
    if !cmp.passes(tol) {
        let out = crate_dir.join("target-golden-failures").join(backend);
        let _ = actual.write_png(&out.join(format!("{name}.actual.png")));
        let _ = diff_image(&expected, actual).write_png(&out.join(format!("{name}.diff.png")));
        panic!(
            "golden {name} ({backend}) mismatch: {cmp:?}, tolerance {tol:?}; see {}",
            out.display()
        );
    }
}

pub fn golden_path(crate_dir: &Path, backend: &str, name: &str) -> PathBuf {
    crate_dir
        .join("tests")
        .join("goldens")
        .join(backend)
        .join(format!("{name}.png"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn identical_images_pass_exactly() {
        let a = Rgba8Image::from_fn(16, 16, |x, y| [x as u8, y as u8, 0, 255]);
        let c = compare(&a, &a);
        assert_eq!(c.max_channel_delta, 0);
        assert_eq!(c.differing_pixels, 0);
        assert!(c.passes(Tolerance::EXACT_ISH));
    }

    #[test]
    fn small_rounding_passes_device_but_large_fails() {
        let a = Rgba8Image::from_fn(16, 16, |x, y| [x as u8 * 10, y as u8 * 10, 50, 255]);
        let near = Rgba8Image::from_fn(16, 16, |x, y| [x as u8 * 10 + 1, y as u8 * 10, 50, 255]);
        assert!(compare(&a, &near).passes(Tolerance::EXACT_ISH));
        let mut far = a.clone();
        far.set(3, 3, [255, 0, 0, 255]);
        let c = compare(&a, &far);
        assert_eq!(c.differing_pixels, 1);
        assert!(!c.passes(Tolerance::DEVICE));
    }

    #[test]
    fn update_then_assert_round_trip() {
        let dir = std::env::temp_dir().join(format!("mz-golden-{}", std::process::id()));
        let img = Rgba8Image::from_fn(8, 8, |x, _| [x as u8 * 30, 0, 0, 255]);
        img.write_png(&golden_path(&dir, "host", "g")).unwrap();
        assert_golden(&dir, "host", "g", &img, Tolerance::EXACT_ISH);
        std::fs::remove_dir_all(dir).unwrap();
    }
}
