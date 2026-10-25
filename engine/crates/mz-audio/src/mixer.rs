//! Timeline mixer: renders any range of the document's audio at [`RATE`](crate::RATE), stereo.

use mz_model::content::{Content, GroupContent};
use mz_model::{ClipTiming, Document, Element, Id, Scene, Track};
use mz_time::{Lifespan, Ms};

use crate::limiter::Limiter;
use crate::sinc::SincResampler;
use crate::source::PcmSource;
use crate::{CHANNELS, RATE};

/// Gain and source positions are evaluated on this absolute frame grid (10 ms), so the output
/// never depends on how a caller splits the timeline into blocks.
pub const GRID: i64 = 480;

/// -1 dBFS.
pub const CEILING: f32 = 0.891;

/// Finds decoded audio for media ids.
pub trait AudioProvider {
    fn source(&mut self, media: Id) -> Option<&mut dyn PcmSource>;
}

struct Voice<'a> {
    element: &'a Element,
    media: Id,
    timing: &'a ClipTiming,
    volume: &'a Track<f32>,
    fade_in_ms: u32,
    fade_out_ms: u32,
    media_duration: Option<Ms>,
    /// The groups the clip sits in, outermost first: their timing maps timeline time to the
    /// clip's own scene time.
    groups: Vec<(&'a Element, &'a GroupContent)>,
}

fn voices(doc: &Document) -> Vec<Voice<'_>> {
    let mut out = Vec::new();
    collect(doc, &doc.root, &[], &mut out);
    out
}

fn collect<'a>(
    doc: &'a Document,
    scene: &'a Scene,
    groups: &[(&'a Element, &'a GroupContent)],
    out: &mut Vec<Voice<'a>>,
) {
    for e in &scene.elements {
        if e.hidden {
            continue;
        }
        match &e.content {
            Content::Group(g) => {
                let mut inner = groups.to_vec();
                inner.push((e, g));
                collect(doc, &g.scene, &inner, out);
            }
            Content::Audio(a) => out.push(Voice {
                groups: groups.to_vec(),
                element: e,
                media: a.media,
                timing: &a.timing,
                volume: &a.volume,
                fade_in_ms: a.fade_in_ms,
                fade_out_ms: a.fade_out_ms,
                media_duration: doc.media.get(&a.media).and_then(|m| m.duration_ms),
            }),
            Content::Media(m)
                if !m.muted && doc.media.get(&m.media).is_some_and(|i| i.has_audio) =>
            {
                out.push(Voice {
                    groups: groups.to_vec(),
                    element: e,
                    media: m.media,
                    timing: &m.timing,
                    volume: &m.volume,
                    fade_in_ms: 0,
                    fade_out_ms: 0,
                    media_duration: doc.media.get(&m.media).and_then(|i| i.duration_ms),
                })
            }
            _ => {}
        }
    }
}

/// Smooth (sine-squared) fade factor.
fn fade(x: f64) -> f32 {
    let s = (x.clamp(0.0, 1.0) * std::f64::consts::FRAC_PI_2).sin();
    (s * s) as f32
}

impl Voice<'_> {
    /// Where the clip can sound on the timeline: inside its outermost group, if any.
    fn span(&self) -> Lifespan {
        self.groups.first().map_or(self.element.span, |g| g.0.span)
    }

    /// The clip's own scene time at timeline time `t_ms`, through its groups' timing; `None`
    /// where a group shows nothing.
    fn local(&self, t_ms: f64) -> Option<f64> {
        self.groups.iter().try_fold(t_ms, |t, (e, g)| {
            if t < e.span.start as f64 || t >= e.span.end as f64 {
                return None;
            }
            g.time_at(e.span, t)
        })
    }

    /// Volume × fades at timeline time `t_ms` (0 once the media has run out).
    fn gain(&self, t_ms: f64) -> f32 {
        let Some(t_ms) = self.local(t_ms) else {
            return 0.0;
        };
        let span = self.element.span;
        if t_ms < span.start as f64 || t_ms >= span.end as f64 {
            return 0.0;
        }
        if self.timing.is_exhausted(span, self.media_duration, t_ms) {
            return 0.0;
        }
        let v = self.volume.sample(self.element.ctx_at(t_ms)).max(0.0);
        let into = t_ms - span.start as f64;
        let left = span.end as f64 - t_ms;
        let fi = if self.fade_in_ms > 0 {
            fade(into / self.fade_in_ms as f64)
        } else {
            1.0
        };
        let fo = if self.fade_out_ms > 0 {
            fade(left / self.fade_out_ms as f64)
        } else {
            1.0
        };
        v * fi * fo
    }

    fn media_ms(&self, t_ms: f64) -> f64 {
        self.local(t_ms).map_or(0.0, |t| {
            self.timing
                .media_time(self.element.span, self.media_duration, t)
        })
    }
}

/// Whether the document has anything audible (decides if an export gets an audio track).
pub fn has_audio(doc: &Document) -> bool {
    !voices(doc).is_empty()
}

pub struct Mixer {
    resampler: SincResampler,
    limiter: Limiter,
    /// Timeline frame the next contiguous call is expected to start at.
    next: Option<i64>,
    mix: Vec<f32>,
    tmp: Vec<f32>,
}

impl Default for Mixer {
    fn default() -> Self {
        Self::new()
    }
}

fn frame_ms(f: i64) -> f64 {
    f as f64 * 1000.0 / RATE as f64
}

impl Mixer {
    pub fn new() -> Self {
        Mixer {
            resampler: SincResampler::new(),
            limiter: Limiter::new(RATE, CEILING),
            next: None,
            mix: Vec::new(),
            tmp: Vec::new(),
        }
    }

    /// Renders timeline frames `[first, first + out.len()/2)` (interleaved stereo) into `out`.
    /// Contiguous calls continue seamlessly; any jump resets the limiter (a seek).
    pub fn render(
        &mut self,
        doc: &Document,
        first: i64,
        out: &mut [f32],
        provider: &mut dyn AudioProvider,
    ) {
        let n = out.len() / CHANNELS;
        let lat = self.limiter.latency() as i64;
        if self.next != Some(first) {
            // Seek: prime the limiter with the frames just before so output starts exactly at `first`.
            self.limiter.reset();
            let mut prime = vec![0.0; lat as usize * CHANNELS];
            self.mix_range(doc, first, &mut prime, provider);
            self.limiter.process(&mut prime);
        }
        self.mix.resize(n * CHANNELS, 0.0);
        let mut mix = std::mem::take(&mut self.mix);
        self.mix_range(doc, first + lat, &mut mix, provider);
        self.limiter.process(&mut mix);
        out.copy_from_slice(&mix);
        self.mix = mix;
        self.next = Some(first + n as i64);
    }

    /// Sums all voices for `[first, first + buf.len()/2)` into `buf` (no limiting).
    fn mix_range(
        &mut self,
        doc: &Document,
        first: i64,
        buf: &mut [f32],
        provider: &mut dyn AudioProvider,
    ) {
        buf.fill(0.0);
        let n = (buf.len() / CHANNELS) as i64;
        let last = first + n;
        for v in voices(doc) {
            let span = v.span();
            let (s0, s1) = (
                (span.start * RATE as i64).div_euclid(1000),
                (span.end * RATE as i64).div_euclid(1000),
            );
            let (a, b) = (first.max(s0), last.min(s1));
            if a >= b {
                continue;
            }
            let Some(src) = provider.source(v.media) else {
                continue;
            };
            let src_rate = src.sample_rate() as f64;
            // Walk the absolute grid cells that intersect [a, b).
            let mut cell = a.div_euclid(GRID) * GRID;
            while cell < b {
                let (c0, c1) = (cell, cell + GRID);
                let (lo, hi) = (a.max(c0), b.min(c1));
                let (m0, m1) = (v.media_ms(frame_ms(c0)), v.media_ms(frame_ms(c1)));
                let (g0, g1) = (v.gain(frame_ms(c0)), v.gain(frame_ms(c1)));
                let step = (m1 - m0) / 1000.0 * src_rate / GRID as f64;
                let len = (hi - lo) as usize;
                self.tmp.resize(len * CHANNELS, 0.0);
                let wrapped = (step < 0.0) != v.timing.reversed;
                if wrapped || step.abs() > 64.0 {
                    // A loop boundary inside this cell: evaluate each frame's position directly.
                    for (k, f) in (lo..hi).enumerate() {
                        let p = v.media_ms(frame_ms(f)) / 1000.0 * src_rate;
                        let mut one = [0.0f32; 2];
                        self.resampler.render(src, p, 1.0, 1, &mut one);
                        self.tmp[k * 2] = one[0];
                        self.tmp[k * 2 + 1] = one[1];
                    }
                } else {
                    let p0 = m0 / 1000.0 * src_rate + step * (lo - c0) as f64;
                    let mut tmp = std::mem::take(&mut self.tmp);
                    self.resampler.render(src, p0, step, len, &mut tmp);
                    self.tmp = tmp;
                }
                for (k, f) in (lo..hi).enumerate() {
                    let x = (f - c0) as f32 / GRID as f32;
                    let g = g0 + (g1 - g0) * x;
                    let o = ((f - first) as usize) * CHANNELS;
                    buf[o] += self.tmp[k * 2] * g;
                    buf[o + 1] += self.tmp[k * 2 + 1] * g;
                }
                cell += GRID;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::source::MemoryPcm;
    use mz_model::content::AudioContent;
    use mz_model::{Keyframe, MediaItem, MediaKind, Speed};
    use mz_time::FrameRate;
    use std::collections::HashMap;
    use std::sync::Arc;

    struct Sources(HashMap<Id, MemoryPcm>);

    impl AudioProvider for Sources {
        fn source(&mut self, media: Id) -> Option<&mut dyn PcmSource> {
            self.0.get_mut(&media).map(|s| s as &mut dyn PcmSource)
        }
    }

    fn doc_with(
        clips: Vec<(Lifespan, AudioContent)>,
        src_rate: u32,
        seconds: f64,
    ) -> (Document, Sources) {
        let mut doc = Document::new("a", 640, 360, FrameRate::FPS_30, 10_000, 0, "t");
        let mut sources = HashMap::new();
        for (i, (span, a)) in clips.into_iter().enumerate() {
            let id = a.media;
            doc.media.insert(
                id,
                MediaItem {
                    id,
                    kind: MediaKind::Audio,
                    sha256: String::new(),
                    name: format!("{i}.wav"),
                    mime: "audio/wav".into(),
                    byte_len: 0,
                    width: None,
                    height: None,
                    rotation: 0,
                    duration_ms: Some((seconds * 1000.0) as i64),
                    frame_rate: None,
                    has_audio: true,
                    hdr: false,
                },
            );
            sources
                .entry(id)
                .or_insert_with(|| MemoryPcm::sine(src_rate, 1, 440.0, seconds, 0.5));
            doc.root
                .elements
                .push(Arc::new(Element::new("clip", span, Content::Audio(a))));
        }
        (doc, Sources(sources))
    }

    fn audio(media: u128) -> AudioContent {
        AudioContent {
            media: Id::from_u128(media),
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            preserve_pitch: false,
            fade_in_ms: 0,
            fade_out_ms: 0,
        }
    }

    fn render(doc: &Document, src: &mut Sources, first: i64, n: usize) -> Vec<f32> {
        let mut m = Mixer::new();
        let mut out = vec![0.0; n * 2];
        m.render(doc, first, &mut out, src);
        out
    }

    #[test]
    fn clips_start_on_their_timeline_frame() {
        let (doc, mut src) = doc_with(vec![(Lifespan::new(500, 2000), audio(1))], 48_000, 2.0);
        let out = render(&doc, &mut src, 0, 48_000);
        let first = out.iter().step_by(2).position(|v| v.abs() > 1e-3).unwrap();
        // 500 ms = frame 24000; the source starts at a zero crossing, so the first audible sample is just after.
        assert!((24_000..24_010).contains(&first), "{first}");
        assert!(out[..23_990 * 2].iter().all(|v| v.abs() < 1e-3));
    }

    #[test]
    fn clips_inside_groups_are_heard_at_the_group_time() {
        let (inner, mut src) = doc_with(vec![(Lifespan::new(0, 1000), audio(1))], 48_000, 1.0);
        let mut scene = inner.root.clone();
        scene.duration = 1000;
        let group = Element::new(
            "group",
            Lifespan::new(2000, 3000),
            Content::Group(GroupContent {
                scene: Arc::new(scene),
                precompose: Default::default(),
                retime: Default::default(),
                timing: ClipTiming::default(),
                show_background: false,
            }),
        );
        let mut doc = inner.clone();
        doc.root.elements = vec![Arc::new(group)];
        assert!(has_audio(&doc));
        let out = render(&doc, &mut src, 0, 48_000 * 3);
        let first = out.iter().step_by(2).position(|v| v.abs() > 1e-3).unwrap();
        assert!((96_000..96_010).contains(&first), "{first}");
        assert!(out[(144_000 - 100) * 2..].iter().any(|v| v.abs() > 1e-3));
    }

    #[test]
    fn output_does_not_depend_on_block_size() {
        let mut a = audio(1);
        a.volume = Track::keyed(vec![Keyframe::new(0.0, 0.2), Keyframe::new(1.0, 1.0)]);
        a.fade_out_ms = 300;
        let (doc, mut src) = doc_with(vec![(Lifespan::new(0, 3000), a)], 44_100, 3.0);
        let whole = render(&doc, &mut src, 1000, 9000);
        let mut m = Mixer::new();
        let mut parts = vec![0.0; 18_000];
        let mut at = 0;
        for chunk in [1000usize, 333, 4000, 2667, 1000] {
            m.render(
                &doc,
                1000 + at as i64,
                &mut parts[at * 2..(at + chunk) * 2],
                &mut src,
            );
            at += chunk;
        }
        assert_eq!(whole, parts);
    }

    #[test]
    fn volume_keyframes_and_fades_shape_the_level() {
        let mut a = audio(1);
        a.volume = Track::keyed(vec![Keyframe::new(0.0, 0.0), Keyframe::new(1.0, 1.0)]);
        let (doc, mut src) = doc_with(vec![(Lifespan::new(0, 2000), a)], 48_000, 2.0);
        let out = render(&doc, &mut src, 0, 96_000);
        let peak = |from: usize, to: usize| {
            out[from * 2..to * 2]
                .iter()
                .fold(0f32, |m, v| m.max(v.abs()))
        };
        assert!(peak(0, 4800) < 0.03);
        assert!(
            (peak(45_000, 51_000) - 0.25).abs() < 0.03,
            "{}",
            peak(45_000, 51_000)
        );
        assert!(peak(90_000, 96_000) > 0.45);
    }

    #[test]
    fn speed_two_halves_duration_and_doubles_pitch() {
        let mut a = audio(1);
        a.timing.speed = Speed::Constant(2.0);
        let (doc, mut src) = doc_with(vec![(Lifespan::new(0, 4000), a)], 48_000, 2.0);
        let out = render(&doc, &mut src, 0, 96_000);
        let left: Vec<f32> = out.iter().step_by(2).copied().collect();
        let crossings = left[..24_000]
            .windows(2)
            .filter(|w| w[0] <= 0.0 && w[1] > 0.0)
            .count();
        assert!(
            (crossings as i64 - 440).abs() <= 2,
            "{crossings} crossings in 0.5 s"
        );
        // 2 s of media at 2× is exhausted after 1 s: the clip then holds silence (out point reached).
        assert!(left[50_000..].iter().all(|v| v.abs() < 0.05));
    }

    #[test]
    fn loud_mixes_are_limited() {
        let clips = (0..6)
            .map(|i| (Lifespan::new(0, 1000), audio(10 + i)))
            .collect();
        let (doc, mut src) = doc_with(clips, 48_000, 1.0);
        let out = render(&doc, &mut src, 0, 48_000);
        assert!(out.iter().all(|v| v.abs() <= CEILING + 1e-6));
        assert!(out.iter().any(|v| v.abs() > 0.8));
    }
}
