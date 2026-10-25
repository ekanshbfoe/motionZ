//! Renders with a real GLES 3 context (Mesa llvmpipe on the host, the GPU on devices).

use std::path::Path;

use mz_gpu::egl::{EglContext, Target};
use mz_gpu::{BlendState, Format, Gpu, QuadDraw};
use mz_testkit::golden::{assert_golden, Tolerance};
use mz_testkit::image::Rgba8Image;

fn setup() -> (EglContext, Gpu) {
    let ctx = EglContext::new(Target::Headless)
        .expect("EGL context (install Mesa: libegl-mesa0, libgl1-mesa-dri)");
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.expect("gpu");
    (ctx, gpu)
}

fn rect(x: f32, y: f32, w: f32, h: f32) -> [f32; 6] {
    [w, 0.0, 0.0, h, x, y]
}

#[test]
fn caps_are_probed() {
    let (_ctx, gpu) = setup();
    let c = gpu.caps();
    assert!(c.version.contains("OpenGL ES 3"), "{}", c.version);
    assert!(c.max_texture_size >= 2048);
    eprintln!(
        "renderer: {} | {} | half-float targets: {}",
        c.renderer, c.version, c.half_float_targets
    );
}

#[test]
fn a_shader_that_fails_is_not_compiled_again() {
    let (_ctx, mut gpu) = setup();
    let vs = "#version 300 es\nvoid main() { gl_Position = vec4(0.0); }\n";
    let bad = "#version 300 es\nthis is not glsl\n";
    let first = gpu.program("bad", vs, bad).unwrap_err().to_string();
    let started = std::time::Instant::now();
    for _ in 0..1000 {
        assert_eq!(gpu.program("bad", vs, bad).unwrap_err().to_string(), first);
    }
    // A thousand compiles take seconds on llvmpipe; cached refusals take microseconds.
    assert!(started.elapsed() < std::time::Duration::from_millis(200));
}

#[test]
fn composites_premultiplied_quads() {
    let (_ctx, mut gpu) = setup();
    let target = gpu.create_target(64, 64, Format::Rgba8).unwrap();
    gpu.bind_target(Some(&target), (0, 0));
    gpu.clear([0.0, 0.0, 0.0, 0.0]);
    // Opaque red square, top-left quadrant.
    gpu.fill_quad(
        rect(0.0, 0.0, 32.0, 32.0),
        [1.0, 0.0, 0.0, 1.0],
        BlendState::Over,
    );
    // Half-transparent blue (premultiplied) over the top half.
    gpu.fill_quad(
        rect(0.0, 0.0, 64.0, 32.0),
        [0.0, 0.0, 0.5, 0.5],
        BlendState::Over,
    );
    // A straight-alpha 2×2 texture stretched over the bottom-right quadrant.
    let pixels = [
        255, 255, 255, 255, 0, 255, 0, 255, 0, 255, 0, 128, 255, 255, 255, 0,
    ];
    let tex = gpu.upload_rgba8(2, 2, &pixels, false).unwrap();
    gpu.draw_quad(QuadDraw {
        texture: &tex,
        transform: rect(32.0, 32.0, 32.0, 32.0),
        tint: [1.0; 4],
        blend: BlendState::Over,
    });
    let px = gpu.read_rgba8(&target).unwrap();
    gpu.check_error("draw").unwrap();
    let img = Rgba8Image {
        width: 64,
        height: 64,
        pixels: px,
    };
    // Red under 50% blue: (0.5, 0, 0.5, 1).
    let p = img.get(8, 8);
    assert!(
        (p[0] as i32 - 128).abs() <= 1
            && p[1] == 0
            && (p[2] as i32 - 128).abs() <= 1
            && p[3] == 255,
        "{p:?}"
    );
    // Top-right: only blue at 50%.
    let q = img.get(56, 8);
    assert!(
        q[0] == 0 && (q[2] as i32 - 128).abs() <= 1 && (q[3] as i32 - 128).abs() <= 1,
        "{q:?}"
    );
    // Bottom-left untouched.
    assert_eq!(img.get(8, 56), [0, 0, 0, 0]);
    // Top-left texel of the texture is white and lands at the top-left of its quad (y is down).
    assert_eq!(img.get(33, 33), [255, 255, 255, 255]);
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "premultiplied_quads",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn half_float_targets_read_back() {
    let (_ctx, mut gpu) = setup();
    if !gpu.caps().half_float_targets {
        eprintln!("skipping: no half-float targets");
        return;
    }
    let t = gpu.create_target(16, 16, Format::Rgba16F).unwrap();
    gpu.bind_target(Some(&t), (0, 0));
    gpu.clear([0.25, 0.5, 0.75, 1.0]);
    let px = gpu.read_rgba8(&t).unwrap();
    assert_eq!(&px[0..4], &[64, 128, 191, 255]);
}

#[test]
fn rejects_oversized_textures_and_bad_shaders() {
    let (_ctx, mut gpu) = setup();
    let max = gpu.caps().max_texture_size;
    assert!(gpu.create_target(max + 1, 4, Format::Rgba8).is_err());
    let err = gpu
        .program(
            "bad",
            "#version 300 es\nvoid main(){}",
            "#version 300 es\nnot glsl",
        )
        .unwrap_err();
    assert!(err.to_string().contains("bad"), "{err}");
}

#[test]
fn msaa_mesh_edges_are_antialiased() {
    let (_ctx, mut gpu) = setup();
    let msaa = match gpu.create_msaa_target(32, 32, 4, Format::Rgba8) {
        Ok(m) => m,
        Err(e) => {
            eprintln!("skipping: {e}");
            return;
        }
    };
    let out = gpu.create_target(32, 32, Format::Rgba8).unwrap();
    gpu.bind_msaa(&msaa);
    gpu.clear([0.0; 4]);
    // A diagonal triangle: its hypotenuse crosses pixels partially.
    gpu.draw_mesh(
        &[0.0, 0.0, 32.0, 0.0, 0.0, 32.0],
        &[0, 1, 2],
        [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
        [1.0, 1.0, 1.0, 1.0],
        BlendState::Over,
    );
    gpu.resolve(&msaa, Some(&out));
    let px = gpu.read_rgba8(&out).unwrap();
    let img = Rgba8Image {
        width: 32,
        height: 32,
        pixels: px,
    };
    assert_eq!(img.get(2, 2)[3], 255);
    assert_eq!(img.get(30, 30)[3], 0);
    // Pixels on the edge are partially covered.
    let partial = (0..32)
        .filter(|&x| {
            let a = img.get(x, 31 - x)[3];
            a > 0 && a < 255
        })
        .count();
    assert!(partial > 10, "only {partial} partially covered edge pixels");
}

/// A 64×64 target with an opaque white `side`×`side` square in the middle.
fn square_target(gpu: &mut Gpu, side: f32) -> mz_gpu::RenderTarget {
    let t = gpu.create_target(64, 64, Format::Rgba8).unwrap();
    gpu.bind_target(Some(&t), (0, 0));
    gpu.clear([0.0; 4]);
    let o = (64.0 - side) / 2.0;
    gpu.fill_quad(rect(o, o, side, side), [1.0; 4], BlendState::Over);
    t
}

fn alpha_sum(px: &[u8]) -> f64 {
    px.chunks_exact(4).map(|p| p[3] as f64 / 255.0).sum()
}

#[test]
fn blur_spreads_but_keeps_coverage() {
    let (_ctx, mut gpu) = setup();
    let src = square_target(&mut gpu, 16.0);
    for sigma in [2.0, 9.0] {
        let out = gpu.blur(&src.texture, sigma).unwrap();
        let (w, h) = (out.width(), out.height());
        let px = gpu.read_rgba8(&out).unwrap();
        // Downsampled for the large sigma; coverage scales with the area.
        let scale = (64.0 * 64.0) / (w * h) as f64;
        let total = alpha_sum(&px) * scale;
        assert!(
            (total - 256.0).abs() < 256.0 * 0.03,
            "sigma {sigma}: {total}"
        );
        // The centre is no longer fully opaque for the big blur, and the edge region is non-zero.
        let at = |x: u32, y: u32| px[((y * w + x) * 4 + 3) as usize];
        assert!(at(w / 2, h / 2) > 0);
        assert!(at(w / 2, h / 2 - (12 * h / 64)) > 0, "sigma {sigma}");
        gpu.release_target(out);
    }
}

#[test]
fn distance_field_spreads_and_draws_borders() {
    let (_ctx, mut gpu) = setup();
    let src = square_target(&mut gpu, 20.0);
    let seeds = gpu.seed_maps(&src.texture).unwrap();
    // Spread by 4: a 28×28 square.
    let grown = gpu.spread(&src.texture, &seeds, 4.0).unwrap();
    let px = gpu.read_rgba8(&grown).unwrap();
    let total = alpha_sum(&px);
    assert!((total - 784.0).abs() < 30.0, "{total}");
    // A 3 px outside border: 26² - 20² = 276 px of coverage.
    let out = gpu.create_target(64, 64, Format::Rgba8).unwrap();
    gpu.bind_target(Some(&out), (0, 0));
    gpu.clear([0.0; 4]);
    gpu.draw_border(
        &src.texture,
        &seeds,
        rect(0.0, 0.0, 64.0, 64.0),
        mz_gpu::fx::BorderBand {
            band: (0.0, 3.0),
            feather: (1.0, 1.0),
        },
        [1.0, 0.0, 0.0, 1.0],
    )
    .unwrap();
    let px = gpu.read_rgba8(&out).unwrap();
    let total = alpha_sum(&px);
    assert!((total - 276.0).abs() < 25.0, "{total}");
    // The inside of the square stays empty; just outside its edge is red.
    let at = |x: usize, y: usize| &px[(y * 64 + x) * 4..(y * 64 + x) * 4 + 4];
    assert_eq!(at(32, 32)[3], 0);
    assert!(at(32, 21 - 2)[0] > 200, "{:?}", at(32, 19));
    gpu.release_seed_maps(seeds);
}
