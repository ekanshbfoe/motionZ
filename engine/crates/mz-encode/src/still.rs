//! Still images: PNG (keeps alpha) and JPEG (flattened onto a background colour).

use std::io::Write;

use crate::{err, EncodeError, Frame};

pub fn write_png<W: Write>(out: W, f: Frame<'_>) -> Result<(), EncodeError> {
    let mut e = png::Encoder::new(out, f.width, f.height);
    e.set_color(png::ColorType::Rgba);
    e.set_depth(png::BitDepth::Eight);
    e.set_compression(png::Compression::Fast);
    let mut w = e.write_header().map_err(err("png header"))?;
    w.write_image_data(f.rgba).map_err(err("png data"))?;
    w.finish().map_err(err("png finish"))
}

/// `quality` 1..100; transparent areas are composited over `background` (RGB).
pub fn write_jpeg<W: Write>(
    out: W,
    f: Frame<'_>,
    quality: u8,
    background: [u8; 3],
) -> Result<(), EncodeError> {
    let rgb: Vec<u8> = f
        .rgba
        .chunks_exact(4)
        .flat_map(|p| {
            let a = p[3] as u32;
            [0, 1, 2]
                .map(|c| ((p[c] as u32 * a + background[c] as u32 * (255 - a) + 127) / 255) as u8)
        })
        .collect();
    let mut e = image::codecs::jpeg::JpegEncoder::new_with_quality(out, quality.clamp(1, 100));
    e.encode(&rgb, f.width, f.height, image::ExtendedColorType::Rgb8)
        .map_err(err("jpeg"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn png_round_trips_and_jpeg_flattens_alpha() {
        let px: Vec<u8> = (0..16u8)
            .flat_map(|i| [i * 16, 255 - i * 16, 7, i * 17])
            .collect();
        let f = Frame {
            width: 4,
            height: 4,
            rgba: &px,
        };
        let mut png_bytes = Vec::new();
        write_png(&mut png_bytes, f).unwrap();
        let d = png::Decoder::new(std::io::Cursor::new(png_bytes));
        let mut r = d.read_info().unwrap();
        let mut buf = vec![0; r.output_buffer_size().unwrap()];
        r.next_frame(&mut buf).unwrap();
        assert_eq!(buf, px);
        let mut jpg = Vec::new();
        write_jpeg(&mut jpg, f, 90, [255, 255, 255]).unwrap();
        assert_eq!(&jpg[..2], &[0xFF, 0xD8]);
    }
}
