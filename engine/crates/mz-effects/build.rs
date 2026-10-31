//! Embeds every effect manifest under `engine/effects/` into the crate.

use std::fmt::Write;
use std::path::{Path, PathBuf};

fn collect(dir: &Path, out: &mut Vec<PathBuf>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for e in entries.flatten() {
        let p = e.path();
        if p.is_dir() {
            collect(&p, out);
        } else if p.extension().is_some_and(|x| x == "toml" || x == "xml") {
            out.push(p);
        }
    }
}

fn main() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../effects");
    println!("cargo:rerun-if-changed={}", root.display());
    let mut files = Vec::new();
    collect(&root, &mut files);
    files.sort();
    let (xml, files): (Vec<PathBuf>, Vec<PathBuf>) = files
        .into_iter()
        .partition(|f| f.extension().is_some_and(|x| x == "xml"));
    // Gold effect XMLs (ADR-0024): one deflated blob of `path \0 xml \0` records, unpacked on
    // first use, so the 13 MB of text costs about 2 MB in the library.
    let mut blob = Vec::new();
    for f in &xml {
        println!("cargo:rerun-if-changed={}", f.display());
        let rel = f
            .strip_prefix(&root)
            .unwrap()
            .to_string_lossy()
            .replace('\\', "/");
        blob.extend_from_slice(rel.as_bytes());
        blob.push(0);
        blob.extend_from_slice(&std::fs::read(f).unwrap());
        blob.push(0);
    }
    let packed = miniz_oxide::deflate::compress_to_vec(&blob, 9);
    // Images Gold effects sample (`srcType="image"`), by their path in the effect XMLs.
    let mut images = String::from("pub static IMAGES: &[(&str, &[u8])] = &[\n");
    let textures = root.join("gm/textures");
    if let Ok(entries) = std::fs::read_dir(&textures) {
        println!("cargo:rerun-if-changed={}", textures.display());
        let mut files: Vec<PathBuf> = entries.flatten().map(|e| e.path()).collect();
        files.sort();
        for f in files {
            let name = f.file_name().unwrap().to_string_lossy().to_string();
            writeln!(
                images,
                "    (\"textures/{name}\", include_bytes!({:?})),",
                f.canonicalize().unwrap().display().to_string()
            )
            .unwrap();
        }
    }
    images.push_str("];\n");
    let out_dir = PathBuf::from(std::env::var("OUT_DIR").unwrap());
    std::fs::write(out_dir.join("am.deflate"), packed).unwrap();
    let mut src = String::from("pub static SOURCES: &[(&str, &str)] = &[\n");
    for f in &files {
        println!("cargo:rerun-if-changed={}", f.display());
        let rel = f
            .strip_prefix(&root)
            .unwrap()
            .to_string_lossy()
            .replace('\\', "/");
        let abs = f.canonicalize().unwrap();
        writeln!(
            src,
            "    ({rel:?}, include_str!({:?})),",
            abs.display().to_string()
        )
        .unwrap();
    }
    src.push_str("];\n");
    src.push_str(&images);
    src.push_str(
        "pub static AM: &[u8] = include_bytes!(concat!(env!(\"OUT_DIR\"), \"/am.deflate\"));\n",
    );
    let out = PathBuf::from(std::env::var("OUT_DIR").unwrap()).join("sources.rs");
    std::fs::write(out, src).unwrap();
}
