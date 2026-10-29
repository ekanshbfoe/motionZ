//! Supplies the renderer with decoded video frames and still images on Android.

use std::collections::HashMap;
use std::path::PathBuf;

use mz_gpu::android_image::{HardwareBufferImporter, ImportedFrame};
use mz_gpu::{Gpu, Texture};
use mz_model::Id;
use mz_render::ImageProvider;

use crate::android::decoder::{ReaderMode, VideoDecoder};

pub struct AndroidMediaProvider {
    paths: HashMap<Id, PathBuf>,
    /// The GPU's largest texture edge: stills are scaled to fit it.
    max_texture: u32,
    decoders: HashMap<Id, VideoDecoder>,
    imported: HashMap<Id, ImportedFrame>,
    importer: HardwareBufferImporter,
    /// Uploaded textures and scratch buffers for the CPU (YUV) fallback.
    uploads: HashMap<Id, (Texture, Vec<u8>)>,
    /// Video that failed to open or decode, retried only after a pause.
    backoff: crate::retry::Backoff<Id>,
    /// The longest a frame request may wait on a silent decoder (see [`VideoDecoder::stall`]).
    stall: Option<std::time::Duration>,
    /// Decode through the CPU conversion even where zero-copy frames would work (device checks
    /// of the path that GPUs without external images take).
    cpu_only: bool,
    pub errors: Vec<String>,
}

impl AndroidMediaProvider {
    pub fn new(
        importer: HardwareBufferImporter,
        paths: HashMap<Id, PathBuf>,
        max_texture: u32,
    ) -> Self {
        AndroidMediaProvider {
            paths,
            max_texture,
            decoders: HashMap::new(),
            imported: HashMap::new(),
            importer,
            uploads: HashMap::new(),
            backoff: Default::default(),
            stall: None,
            cpu_only: false,
            errors: Vec::new(),
        }
    }

    /// Caps how long a frame may wait on a decoder. The preview sets a short cap: it renders on
    /// the thread that also takes commands, and a stalled decoder would hold it for seconds.
    /// Exports keep the decoder's own, longer patience.
    /// Always decodes through the CPU conversion (see [`VideoDecoder::open_cpu`]).
    pub fn set_cpu_only(&mut self) {
        self.cpu_only = true;
    }

    pub fn set_stall(&mut self, stall: std::time::Duration) {
        self.stall = Some(stall);
        for d in self.decoders.values_mut() {
            d.stall = stall;
        }
    }

    /// Takes a new media table, keeping the decoders and imports of media whose file did not
    /// change. Every edit sends the table again; reopening every decoder froze video previews.
    pub fn set_paths(&mut self, gpu: &Gpu, paths: HashMap<Id, PathBuf>) {
        for id in crate::paths::stale(&self.paths, &paths) {
            self.backoff.forget(&id);
            self.decoders.remove(&id);
            if let Some(f) = self.imported.remove(&id) {
                self.importer.release(gpu, f);
            }
            if let Some((t, _)) = self.uploads.remove(&id) {
                unsafe { glow::HasContext::delete_texture(gpu.gl(), raw_of(&t)) };
            }
        }
        self.paths = paths;
    }

    /// Frees GPU imports (call before dropping the GL context).
    pub fn release(&mut self, gpu: &Gpu) {
        for (_, f) in self.imported.drain() {
            self.importer.release(gpu, f);
        }
        for (_, (t, _)) in self.uploads.drain() {
            unsafe { glow::HasContext::delete_texture(gpu.gl(), raw_of(&t)) };
        }
    }
}

impl Drop for AndroidMediaProvider {
    /// An export that fails returns before calling [`AndroidMediaProvider::release`]: its EGL
    /// images are freed here (its textures go with the GL context).
    fn drop(&mut self) {
        for (_, f) in self.imported.drain() {
            self.importer.forget(f);
        }
    }
}

impl ImageProvider for AndroidMediaProvider {
    fn image(&mut self, media: Id) -> Option<(u32, u32, Vec<u8>)> {
        let mut f = crate::images::FileImages::new(
            HashMap::from([(media, self.paths.get(&media)?.clone())]),
            self.max_texture,
        );
        let out = f.decode(media);
        self.errors.append(&mut f.errors);
        out
    }

    fn lut(&mut self, media: Id) -> Option<mz_effects::cube::Lut> {
        let mut f = crate::images::FileImages::new(
            HashMap::from([(media, self.paths.get(&media)?.clone())]),
            64,
        );
        let out = f.load_lut(media);
        self.errors.append(&mut f.errors);
        out
    }

    fn video_frame(&mut self, gpu: &mut Gpu, media: Id, media_time_ms: f64) -> Option<Texture> {
        let now = std::time::Instant::now();
        if !self.backoff.ready(&media, now) {
            return None;
        }
        if !self.decoders.contains_key(&media) {
            let path = self.paths.get(&media)?;
            let opened = if gpu.caps().external_images && !self.cpu_only {
                VideoDecoder::open(path)
            } else {
                VideoDecoder::open_cpu(path)
            };
            match opened {
                Ok(mut d) => {
                    if let Some(s) = self.stall {
                        d.stall = s;
                    }
                    self.decoders.insert(media, d);
                }
                Err(e) => {
                    self.errors.push(e.to_string());
                    self.backoff.failed(media, now);
                    return None;
                }
            }
        }
        let dec = self.decoders.get_mut(&media)?;
        let (matrix, full) = (dec.matrix, dec.full_range);
        let frame = match dec.frame_at((media_time_ms * 1000.0).round() as i64) {
            Ok(f) => {
                self.backoff.succeeded(&media);
                f
            }
            Err(e) => {
                // A decoder that stalled is in an unknown state: start it afresh next time.
                self.errors.push(e.to_string());
                self.decoders.remove(&media);
                self.backoff.failed(media, now);
                return None;
            }
        };
        if frame.mode == ReaderMode::CpuYuv {
            let (w, h) = (frame.width, frame.height);
            let entry = self.uploads.entry(media);
            let slot = match entry {
                std::collections::hash_map::Entry::Occupied(o) => o.into_mut(),
                std::collections::hash_map::Entry::Vacant(v) => {
                    let tex = match gpu.upload_rgba8(w, h, &vec![0; (w * h * 4) as usize], true) {
                        Ok(t) => t,
                        Err(e) => {
                            self.errors.push(e.to_string());
                            return None;
                        }
                    };
                    v.insert((tex, Vec::new()))
                }
            };
            if let Err(e) = frame.to_rgba(matrix, full, &mut slot.1) {
                self.errors.push(e.to_string());
                return None;
            }
            if let Err(e) = gpu.update_rgba8(&slot.0, &slot.1) {
                self.errors.push(e.to_string());
                return None;
            }
            return Some(slot.0.clone());
        }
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

fn raw_of(t: &Texture) -> glow::Texture {
    t.raw()
}
