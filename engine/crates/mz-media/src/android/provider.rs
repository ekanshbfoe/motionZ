//! Supplies the renderer with decoded video frames and still images on Android.

use std::collections::HashMap;
use std::path::PathBuf;

use mz_gpu::android_image::{HardwareBufferImporter, ImportedFrame};
use mz_gpu::{Gpu, Texture};
use mz_model::Id;
use mz_render::ImageProvider;

use crate::android::decoder::VideoDecoder;

pub struct AndroidMediaProvider {
    paths: HashMap<Id, PathBuf>,
    decoders: HashMap<Id, VideoDecoder>,
    imported: HashMap<Id, ImportedFrame>,
    importer: HardwareBufferImporter,
    pub errors: Vec<String>,
}

impl AndroidMediaProvider {
    pub fn new(importer: HardwareBufferImporter, paths: HashMap<Id, PathBuf>) -> Self {
        AndroidMediaProvider {
            paths,
            decoders: HashMap::new(),
            imported: HashMap::new(),
            importer,
            errors: Vec::new(),
        }
    }

    /// Frees GPU imports (call before dropping the GL context).
    pub fn release(&mut self, gpu: &Gpu) {
        for (_, f) in self.imported.drain() {
            self.importer.release(gpu, f);
        }
    }
}

impl ImageProvider for AndroidMediaProvider {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        None
    }

    fn video_frame(&mut self, gpu: &mut Gpu, media: Id, media_time_ms: f64) -> Option<Texture> {
        if !self.decoders.contains_key(&media) {
            let path = self.paths.get(&media)?;
            match VideoDecoder::open(path) {
                Ok(d) => {
                    self.decoders.insert(media, d);
                }
                Err(e) => {
                    self.errors.push(e.to_string());
                    return None;
                }
            }
        }
        let dec = self.decoders.get_mut(&media)?;
        let frame = match dec.frame_at((media_time_ms * 1000.0).round() as i64) {
            Ok(f) => f,
            Err(e) => {
                self.errors.push(e.to_string());
                return None;
            }
        };
        let hb = frame.hardware_buffer().ok()?;
        let (w, h) = (frame.width, frame.height);
        if let Some(old) = self.imported.remove(&media) {
            self.importer.release(gpu, old);
        }
        let imported = unsafe { self.importer.import(gpu, hb.as_ptr() as *const _, w, h) };
        match imported {
            Ok(f) => {
                let t = f.texture.clone();
                self.imported.insert(media, f);
                Some(t)
            }
            Err(e) => {
                self.errors.push(e.to_string());
                None
            }
        }
    }
}
