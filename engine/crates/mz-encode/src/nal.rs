//! H.264/HEVC bitstream helpers for containers: Annex-B (start codes, MediaCodec's output) to
//! length-prefixed NAL units, and the `avcC` / `hvcC` decoder configuration records.

/// The NAL units of an Annex-B buffer (start codes removed).
pub fn split_annexb(data: &[u8]) -> Vec<&[u8]> {
    let mut starts = Vec::new();
    let mut i = 0;
    while i + 3 <= data.len() {
        if data[i] == 0 && data[i + 1] == 0 && data[i + 2] == 1 {
            starts.push(i + 3);
            i += 3;
        } else {
            i += 1;
        }
    }
    let mut out = Vec::with_capacity(starts.len());
    for (k, &s) in starts.iter().enumerate() {
        let mut e = starts.get(k + 1).map_or(data.len(), |&n| n - 3);
        // Trailing zeros belong to the next (4-byte) start code.
        while e > s && data[e - 1] == 0 {
            e -= 1;
        }
        if e > s {
            out.push(&data[s..e]);
        }
    }
    if out.is_empty() && !data.is_empty() {
        // Already length-prefixed or a bare NAL.
        out.push(data);
    }
    out
}

/// Annex-B access unit → 4-byte length-prefixed NAL units, dropping parameter sets and access
/// unit delimiters (they live in the configuration record).
pub fn to_length_prefixed(data: &[u8], hevc: bool) -> Vec<u8> {
    let mut out = Vec::with_capacity(data.len() + 16);
    for nal in split_annexb(data) {
        let t = nal_type(nal, hevc);
        let skip = if hevc {
            matches!(t, 32..=35)
        } else {
            matches!(t, 7..=9)
        };
        if !skip {
            out.extend_from_slice(&(nal.len() as u32).to_be_bytes());
            out.extend_from_slice(nal);
        }
    }
    out
}

pub fn nal_type(nal: &[u8], hevc: bool) -> u8 {
    match nal.first() {
        Some(b) if hevc => (b >> 1) & 0x3F,
        Some(b) => b & 0x1F,
        None => 0,
    }
}

/// Whether an Annex-B access unit starts a closed group (IDR / IRAP).
pub fn is_keyframe(data: &[u8], hevc: bool) -> bool {
    split_annexb(data).iter().any(|n| {
        let t = nal_type(n, hevc);
        if hevc {
            (16..=23).contains(&t)
        } else {
            t == 5
        }
    })
}

/// The parameter sets (SPS, PPS; plus VPS for HEVC) found in Annex-B data such as MediaCodec's
/// `csd-0` / `csd-1`.
pub fn parameter_sets<'a>(data: &[&'a [u8]], hevc: bool) -> Vec<(u8, &'a [u8])> {
    data.iter()
        .flat_map(|d| split_annexb(d))
        .map(|n| (nal_type(n, hevc), n))
        .filter(|(t, _)| {
            if hevc {
                matches!(t, 32..=34)
            } else {
                matches!(t, 7 | 8)
            }
        })
        .collect()
}

/// `AVCDecoderConfigurationRecord` from SPS and PPS NAL units.
pub fn avcc(sets: &[(u8, &[u8])]) -> Option<Vec<u8>> {
    let sps: Vec<&[u8]> = sets.iter().filter(|s| s.0 == 7).map(|s| s.1).collect();
    let pps: Vec<&[u8]> = sets.iter().filter(|s| s.0 == 8).map(|s| s.1).collect();
    let first = sps.first().filter(|s| s.len() >= 4)?;
    let mut v = vec![
        1,
        first[1],
        first[2],
        first[3],
        0xFF,
        0xE0 | sps.len() as u8,
    ];
    for s in &sps {
        v.extend_from_slice(&(s.len() as u16).to_be_bytes());
        v.extend_from_slice(s);
    }
    v.push(pps.len() as u8);
    for p in &pps {
        v.extend_from_slice(&(p.len() as u16).to_be_bytes());
        v.extend_from_slice(p);
    }
    Some(v)
}

/// Removes emulation-prevention bytes (`00 00 03` → `00 00`).
fn rbsp(nal: &[u8]) -> Vec<u8> {
    let mut out = Vec::with_capacity(nal.len());
    let mut zeros = 0;
    for &b in nal {
        if zeros >= 2 && b == 3 {
            zeros = 0;
            continue;
        }
        zeros = if b == 0 { zeros + 1 } else { 0 };
        out.push(b);
    }
    out
}

/// `HEVCDecoderConfigurationRecord` from VPS, SPS and PPS NAL units. The profile, tier and
/// level come from the SPS; chroma is 4:2:0 and the bit depth follows the profile (Main10 → 10).
pub fn hvcc(sets: &[(u8, &[u8])]) -> Option<Vec<u8>> {
    let sps = sets.iter().find(|s| s.0 == 33)?.1;
    let r = rbsp(sps);
    // 2-byte NAL header, then vps id (4) | max sub layers (3) | nesting (1), then the 12-byte
    // general profile_tier_level.
    let ptl = r.get(3..15)?;
    let profile_idc = ptl[0] & 0x1F;
    let depth = if profile_idc == 2 { 2 } else { 0 };
    let mut v = vec![1];
    v.extend_from_slice(ptl);
    v.extend_from_slice(&[0xF0, 0x00, 0xFC, 0xFD, 0xF8 | depth, 0xF8 | depth, 0, 0]);
    // constantFrameRate 0, one temporal layer, nested, 4-byte lengths.
    v.push(0b0000_1111);
    let arrays: Vec<u8> = [32u8, 33, 34]
        .into_iter()
        .filter(|t| sets.iter().any(|s| s.0 == *t))
        .collect();
    v.push(arrays.len() as u8);
    for t in arrays {
        let nals: Vec<&[u8]> = sets.iter().filter(|s| s.0 == t).map(|s| s.1).collect();
        v.push(0x80 | t);
        v.extend_from_slice(&(nals.len() as u16).to_be_bytes());
        for n in nals {
            v.extend_from_slice(&(n.len() as u16).to_be_bytes());
            v.extend_from_slice(n);
        }
    }
    Some(v)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn splits_start_codes_and_builds_avcc() {
        let data = [
            0, 0, 0, 1, 0x67, 0x64, 0x00, 0x1F, 0xAC, 0, 0, 1, 0x68, 0xEE, 0x3C, 0x80, 0, 0, 0, 1,
            0x65, 0x88, 0x84,
        ];
        let nals = split_annexb(&data);
        assert_eq!(nals.len(), 3);
        assert!(is_keyframe(&data, false));
        let sets = parameter_sets(&[&data], false);
        let c = avcc(&sets).unwrap();
        assert_eq!(&c[..6], &[1, 0x64, 0x00, 0x1F, 0xFF, 0xE1]);
        let lp = to_length_prefixed(&data, false);
        assert_eq!(lp, [0, 0, 0, 3, 0x65, 0x88, 0x84]);
    }

    #[test]
    fn rbsp_drops_emulation_prevention() {
        assert_eq!(rbsp(&[0, 0, 3, 1, 0, 0, 3]), [0, 0, 1, 0, 0]);
    }
}
