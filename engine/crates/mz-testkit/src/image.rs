use std::fs::File;
use std::io::BufWriter;
use std::path::Path;

/// An RGBA8 image, rows top to bottom, 4 bytes per pixel.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Rgba8Image {
    pub width: u32,
    pub height: u32,
    pub pixels: Vec<u8>,
}

#[derive(Debug)]
pub enum ImageError {
    Io(std::io::Error),
    Decode(png::DecodingError),
    Encode(png::EncodingError),
    Unsupported(String),
}

impl std::fmt::Display for ImageError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            ImageError::Io(e) => write!(f, "io: {e}"),
            ImageError::Decode(e) => write!(f, "png decode: {e}"),
            ImageError::Encode(e) => write!(f, "png encode: {e}"),
            ImageError::Unsupported(s) => write!(f, "unsupported png: {s}"),
        }
    }
}

impl std::error::Error for ImageError {}

impl Rgba8Image {
    pub fn new(width: u32, height: u32) -> Self {
        Self {
            width,
            height,
            pixels: vec![0; (width * height * 4) as usize],
        }
    }

    pub fn from_fn(width: u32, height: u32, f: impl Fn(u32, u32) -> [u8; 4]) -> Self {
        let mut img = Self::new(width, height);
        for y in 0..height {
            for x in 0..width {
                img.set(x, y, f(x, y));
            }
        }
        img
    }

    pub fn get(&self, x: u32, y: u32) -> [u8; 4] {
        let i = ((y * self.width + x) * 4) as usize;
        [
            self.pixels[i],
            self.pixels[i + 1],
            self.pixels[i + 2],
            self.pixels[i + 3],
        ]
    }

    pub fn set(&mut self, x: u32, y: u32, px: [u8; 4]) {
        let i = ((y * self.width + x) * 4) as usize;
        self.pixels[i..i + 4].copy_from_slice(&px);
    }

    /// Flips rows; GL readbacks are bottom-up.
    pub fn flip_vertical(&mut self) {
        let row = (self.width * 4) as usize;
        let h = self.height as usize;
        for y in 0..h / 2 {
            let (top, bottom) = self.pixels.split_at_mut((h - 1 - y) * row);
            top[y * row..(y + 1) * row].swap_with_slice(&mut bottom[..row]);
        }
    }

    pub fn read_png(path: &Path) -> Result<Self, ImageError> {
        let decoder = png::Decoder::new(File::open(path).map_err(ImageError::Io)?);
        let mut reader = decoder.read_info().map_err(ImageError::Decode)?;
        let mut buf = vec![0; reader.output_buffer_size()];
        let info = reader.next_frame(&mut buf).map_err(ImageError::Decode)?;
        if info.color_type != png::ColorType::Rgba || info.bit_depth != png::BitDepth::Eight {
            return Err(ImageError::Unsupported(format!(
                "{:?} {:?}",
                info.color_type, info.bit_depth
            )));
        }
        buf.truncate(info.buffer_size());
        Ok(Self {
            width: info.width,
            height: info.height,
            pixels: buf,
        })
    }

    pub fn write_png(&self, path: &Path) -> Result<(), ImageError> {
        if let Some(dir) = path.parent() {
            std::fs::create_dir_all(dir).map_err(ImageError::Io)?;
        }
        let w = BufWriter::new(File::create(path).map_err(ImageError::Io)?);
        let mut enc = png::Encoder::new(w, self.width, self.height);
        enc.set_color(png::ColorType::Rgba);
        enc.set_depth(png::BitDepth::Eight);
        let mut writer = enc.write_header().map_err(ImageError::Encode)?;
        writer
            .write_image_data(&self.pixels)
            .map_err(ImageError::Encode)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn png_round_trip() {
        let img = Rgba8Image::from_fn(7, 5, |x, y| [x as u8 * 30, y as u8 * 40, 7, 255 - x as u8]);
        let dir = std::env::temp_dir().join(format!("mz-testkit-{}", std::process::id()));
        let path = dir.join("rt.png");
        img.write_png(&path).unwrap();
        assert_eq!(Rgba8Image::read_png(&path).unwrap(), img);
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn flip_vertical_swaps_rows() {
        let mut img = Rgba8Image::from_fn(2, 3, |_, y| [y as u8, 0, 0, 255]);
        img.flip_vertical();
        assert_eq!(img.get(0, 0)[0], 2);
        assert_eq!(img.get(1, 1)[0], 1);
        assert_eq!(img.get(0, 2)[0], 0);
    }
}
