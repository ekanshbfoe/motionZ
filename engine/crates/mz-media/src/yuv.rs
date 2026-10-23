//! YUV 4:2:0 → RGBA8 conversion for decoders that cannot hand frames to the GPU directly.

/// Colour matrix of the source (MediaFormat `color-standard`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Matrix {
    Bt601,
    Bt709,
    Bt2020,
}

impl Matrix {
    /// From MediaFormat `color-standard` (1 = BT.709, 2/4 = BT.601, 6 = BT.2020), defaulting by size.
    pub fn from_standard(standard: Option<i32>, height: u32) -> Matrix {
        match standard {
            Some(1) => Matrix::Bt709,
            Some(2) | Some(4) => Matrix::Bt601,
            Some(6) => Matrix::Bt2020,
            _ if height >= 720 => Matrix::Bt709,
            _ => Matrix::Bt601,
        }
    }

    /// (Kr, Kb) luma coefficients.
    fn k(self) -> (f32, f32) {
        match self {
            Matrix::Bt601 => (0.299, 0.114),
            Matrix::Bt709 => (0.2126, 0.0722),
            Matrix::Bt2020 => (0.2627, 0.0593),
        }
    }
}

/// One plane: bytes, bytes per row, bytes between neighbouring samples in a row.
#[derive(Clone, Copy)]
pub struct Plane<'a> {
    pub data: &'a [u8],
    pub row_stride: usize,
    pub pixel_stride: usize,
}

/// Converts a 4:2:0 frame (any planar or semi-planar layout described by strides) to RGBA8.
/// `full_range` is MediaFormat `color-range` == 1; otherwise video (16–235) range is assumed.
#[allow(clippy::too_many_arguments)]
pub fn yuv420_to_rgba(
    y: Plane<'_>,
    u: Plane<'_>,
    v: Plane<'_>,
    width: usize,
    height: usize,
    matrix: Matrix,
    full_range: bool,
    out: &mut [u8],
) {
    assert!(out.len() >= width * height * 4);
    let (kr, kb) = matrix.k();
    let kg = 1.0 - kr - kb;
    // R = Y + cr·V, G = Y - cgu·U - cgv·V, B = Y + cb·U  (U, V centred on 0).
    let cr = 2.0 * (1.0 - kr);
    let cb = 2.0 * (1.0 - kb);
    let cgu = cb * kb / kg;
    let cgv = cr * kr / kg;
    let (ys, yo, cs) = if full_range {
        (1.0, 0.0, 1.0)
    } else {
        (255.0 / 219.0, 16.0, 255.0 / 224.0)
    };
    let px = |v: f32| v.round().clamp(0.0, 255.0) as u8;
    for row in 0..height {
        let yrow = &y.data[row * y.row_stride..];
        let crow = row / 2;
        let urow = &u.data[crow * u.row_stride..];
        let vrow = &v.data[crow * v.row_stride..];
        let orow = &mut out[row * width * 4..(row + 1) * width * 4];
        for col in 0..width {
            let yy = (yrow[col * y.pixel_stride] as f32 - yo) * ys;
            let c = col / 2;
            let uu = (urow[c * u.pixel_stride] as f32 - 128.0) * cs;
            let vv = (vrow[c * v.pixel_stride] as f32 - 128.0) * cs;
            let o = &mut orow[col * 4..col * 4 + 4];
            o[0] = px(yy + cr * vv);
            o[1] = px(yy - cgu * uu - cgv * vv);
            o[2] = px(yy + cb * uu);
            o[3] = 255;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn convert(yv: u8, uv: u8, vv: u8, m: Matrix, full: bool) -> [u8; 4] {
        let y = [yv; 4];
        let u = [uv; 1];
        let v = [vv; 1];
        let mut out = [0u8; 16];
        yuv420_to_rgba(
            Plane {
                data: &y,
                row_stride: 2,
                pixel_stride: 1,
            },
            Plane {
                data: &u,
                row_stride: 1,
                pixel_stride: 1,
            },
            Plane {
                data: &v,
                row_stride: 1,
                pixel_stride: 1,
            },
            2,
            2,
            m,
            full,
            &mut out,
        );
        [out[0], out[1], out[2], out[3]]
    }

    #[test]
    fn greys_and_limited_range() {
        assert_eq!(convert(16, 128, 128, Matrix::Bt709, false), [0, 0, 0, 255]);
        assert_eq!(
            convert(235, 128, 128, Matrix::Bt709, false),
            [255, 255, 255, 255]
        );
        assert_eq!(
            convert(128, 128, 128, Matrix::Bt601, true),
            [128, 128, 128, 255]
        );
    }

    #[test]
    fn bt709_red() {
        // Pure red in BT.709 limited range: Y=63, U=102, V=240.
        let p = convert(63, 102, 240, Matrix::Bt709, false);
        assert!(p[0] >= 252 && p[1] <= 3 && p[2] <= 3, "{p:?}");
    }

    #[test]
    fn semi_planar_interleaved_chroma() {
        // NV12-style: U and V interleaved with pixel stride 2.
        let y = [235u8; 4];
        let uv = [128u8, 128];
        let mut out = [0u8; 16];
        yuv420_to_rgba(
            Plane {
                data: &y,
                row_stride: 2,
                pixel_stride: 1,
            },
            Plane {
                data: &uv,
                row_stride: 2,
                pixel_stride: 2,
            },
            Plane {
                data: &uv[1..],
                row_stride: 2,
                pixel_stride: 2,
            },
            2,
            2,
            Matrix::Bt601,
            false,
            &mut out,
        );
        assert_eq!(&out[..4], &[255, 255, 255, 255]);
    }
}
