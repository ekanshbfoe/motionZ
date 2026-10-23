//! Deterministic simplex noise (2D and 3D), used by noise easing and wiggle modifiers.
//!
//! The permutation table is generated from a fixed seed with xorshift, so values are identical on
//! every device and in export. Output is roughly in -1..1.

use std::sync::OnceLock;

fn perm() -> &'static [u8; 512] {
    static PERM: OnceLock<[u8; 512]> = OnceLock::new();
    PERM.get_or_init(|| {
        let mut p: [u8; 256] = std::array::from_fn(|i| i as u8);
        let mut s: u32 = 0x6d6f_7a5a; // fixed seed
        for i in (1..256).rev() {
            s ^= s << 13;
            s ^= s >> 17;
            s ^= s << 5;
            p.swap(i, (s % (i as u32 + 1)) as usize);
        }
        std::array::from_fn(|i| p[i & 255])
    })
}

const GRAD3: [[f64; 3]; 12] = [
    [1.0, 1.0, 0.0],
    [-1.0, 1.0, 0.0],
    [1.0, -1.0, 0.0],
    [-1.0, -1.0, 0.0],
    [1.0, 0.0, 1.0],
    [-1.0, 0.0, 1.0],
    [1.0, 0.0, -1.0],
    [-1.0, 0.0, -1.0],
    [0.0, 1.0, 1.0],
    [0.0, -1.0, 1.0],
    [0.0, 1.0, -1.0],
    [0.0, -1.0, -1.0],
];

fn fast_floor(x: f64) -> i64 {
    x.floor() as i64
}

/// 2D simplex noise.
pub fn simplex2(x: f64, y: f64) -> f64 {
    let p = perm();
    let f2 = 0.5 * (3f64.sqrt() - 1.0);
    let g2 = (3.0 - 3f64.sqrt()) / 6.0;
    let s = (x + y) * f2;
    let (i, j) = (fast_floor(x + s), fast_floor(y + s));
    let t = (i + j) as f64 * g2;
    let (x0, y0) = (x - (i as f64 - t), y - (j as f64 - t));
    let (i1, j1) = if x0 > y0 { (1, 0) } else { (0, 1) };
    let (x1, y1) = (x0 - i1 as f64 + g2, y0 - j1 as f64 + g2);
    let (x2, y2) = (x0 - 1.0 + 2.0 * g2, y0 - 1.0 + 2.0 * g2);
    let (ii, jj) = ((i & 255) as usize, (j & 255) as usize);
    let corners = [
        (x0, y0, p[ii + p[jj] as usize] as usize % 12),
        (x1, y1, p[ii + i1 + p[jj + j1] as usize] as usize % 12),
        (x2, y2, p[ii + 1 + p[jj + 1] as usize] as usize % 12),
    ];
    let mut n = 0.0;
    for (cx, cy, g) in corners {
        let t = 0.5 - cx * cx - cy * cy;
        if t > 0.0 {
            let t2 = t * t;
            n += t2 * t2 * (GRAD3[g][0] * cx + GRAD3[g][1] * cy);
        }
    }
    70.0 * n
}

/// 3D simplex noise.
pub fn simplex3(x: f64, y: f64, z: f64) -> f64 {
    let p = perm();
    const F3: f64 = 1.0 / 3.0;
    const G3: f64 = 1.0 / 6.0;
    let s = (x + y + z) * F3;
    let (i, j, k) = (fast_floor(x + s), fast_floor(y + s), fast_floor(z + s));
    let t = (i + j + k) as f64 * G3;
    let (x0, y0, z0) = (x - (i as f64 - t), y - (j as f64 - t), z - (k as f64 - t));
    let (i1, j1, k1, i2, j2, k2) = if x0 >= y0 {
        if y0 >= z0 {
            (1, 0, 0, 1, 1, 0)
        } else if x0 >= z0 {
            (1, 0, 0, 1, 0, 1)
        } else {
            (0, 0, 1, 1, 0, 1)
        }
    } else if y0 < z0 {
        (0, 0, 1, 0, 1, 1)
    } else if x0 < z0 {
        (0, 1, 0, 0, 1, 1)
    } else {
        (0, 1, 0, 1, 1, 0)
    };
    let offs = [
        (0.0, 0.0, 0.0, 0usize, 0usize, 0usize),
        (i1 as f64 - G3, j1 as f64 - G3, k1 as f64 - G3, i1, j1, k1),
        (
            i2 as f64 - 2.0 * G3,
            j2 as f64 - 2.0 * G3,
            k2 as f64 - 2.0 * G3,
            i2,
            j2,
            k2,
        ),
        (1.0 - 3.0 * G3, 1.0 - 3.0 * G3, 1.0 - 3.0 * G3, 1, 1, 1),
    ];
    let (ii, jj, kk) = ((i & 255) as usize, (j & 255) as usize, (k & 255) as usize);
    let mut n = 0.0;
    for (ox, oy, oz, di, dj, dk) in offs {
        let (cx, cy, cz) = (x0 - ox, y0 - oy, z0 - oz);
        let t = 0.6 - cx * cx - cy * cy - cz * cz;
        if t > 0.0 {
            let g = p[ii + di + p[jj + dj + p[kk + dk] as usize] as usize] as usize % 12;
            let t2 = t * t;
            n += t2 * t2 * (GRAD3[g][0] * cx + GRAD3[g][1] * cy + GRAD3[g][2] * cz);
        }
    }
    32.0 * n
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bounded_and_deterministic() {
        let mut max: f64 = 0.0;
        for i in 0..2000 {
            let x = i as f64 * 0.137;
            let a = simplex2(x, x * 0.71 + 3.0);
            let b = simplex3(x, -x * 0.3, x * 1.7);
            assert!(a.abs() <= 1.0 + 1e-9 && b.abs() <= 1.0 + 1e-9, "{a} {b}");
            max = max.max(a.abs()).max(b.abs());
        }
        assert!(max > 0.5, "noise should use its range, max {max}");
        assert_eq!(simplex2(1.25, -3.5), simplex2(1.25, -3.5));
    }

    #[test]
    fn zero_at_lattice_origin() {
        assert_eq!(simplex2(0.0, 0.0), 0.0);
        assert_eq!(simplex3(0.0, 0.0, 0.0), 0.0);
    }

    #[test]
    fn continuous() {
        let a = simplex3(0.5, 0.25, 0.75);
        let b = simplex3(0.5 + 1e-6, 0.25, 0.75);
        assert!((a - b).abs() < 1e-4);
    }
}
