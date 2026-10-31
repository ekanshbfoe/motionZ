import '../../../l10n/l10n.dart';

/// One effect in the browser, read from the engine's library entry (ADR-0024 adds Gold's
/// effects: their raw category, tags and description).
class FxEntry {
  FxEntry(Map<String, Object?> e)
    : id = e['id'] as String,
      name = displayName(e['name'] as String? ?? ''),
      english = (e['english'] as String?) ?? '',
      raw = (e['category'] as String?) ?? '',
      description = (e['description'] as String?) ?? '',
      tags = [
        for (final t in (e['tags'] as List?) ?? const []) '$t'.toLowerCase(),
      ],
      // Measured by the engine; the pass count stands in where it was not timed.
      heavy = e['cost'] == null
          ? (e['passes'] as num? ?? 1) >= 4
          : e['cost'] == 'heavy',
      text = e['text'] == true;

  final String id;

  /// In the app's language.
  final String name;

  /// The English name when [name] is a translation.
  final String english;

  /// The category the effect file names (`glowUp`, `distortion`, `Blur`…).
  final String raw;
  final String description;
  final List<String> tags;

  /// Slow on low-end phones (the browser marks it).
  final bool heavy;

  /// Works on text only.
  final bool text;

  /// The Look (themed family) it belongs to, or null.
  String? get look => looks.contains(raw) ? raw : null;

  /// The category it is listed under.
  String get group => look == null ? groupOf(raw) : 'looks';

  /// Name, tags and description, lower-cased, for search.
  late final String haystack =
      '${name.toLowerCase()} ${english.toLowerCase()} ${tags.join(' ')} '
      '${description.toLowerCase()} '
      '${id.toLowerCase()}';
}

/// Brand prefixes on effect names that mean nothing to our users.
String displayName(String name) =>
    name.replaceFirst(RegExp(r'^(GM |un\.|BCC )'), '').trim();

/// Gold's themed families, shown on the Looks tab (35 or so effects each).
const looks = [
  'glowUp',
  'glitchWorld',
  'retroWave',
  'movieLooks',
  'fireSmoke',
  'galaxyStars',
  'lensFlares',
  'kaleidoscope',
  'northernLights',
  'waterRipples',
  'liquidFlow',
  'heatVision',
  'mirrorSplit',
  'pixelKingdom',
  'comicDots',
  'stainedGlass',
  'godRays',
  'speedBlur',
  'prismLight',
  'glitterShine',
];

/// The categories of the Categories tab, in order.
const groups = [
  'blur',
  'color',
  'distort',
  'generate',
  '3d',
  'drawing',
  'stylize',
  'transform',
  'matte',
  'text',
  'repeat',
  'time',
  'transition',
  'other',
];

/// Folds the many spellings in effect files into [groups].
String groupOf(String raw) => switch (raw.toLowerCase()) {
  'blur' => 'blur',
  'color' || 'colour' => 'color',
  'distort' || 'distortion' || 'warp' => 'distort',
  'procedural' || 'generate' || 'generative' => 'generate',
  '3d' => '3d',
  'drawing' || 'drawing/edge' || 'edge' => 'drawing',
  'stylize' || 'glow' || 'glitch' || 'lighting' || 'light' => 'stylize',
  'transform' || 'move' || 'move/transform' => 'transform',
  'matte' || 'mask' || 'opacity' => 'matte',
  'text' => 'text',
  'repeat' => 'repeat',
  'time' => 'time',
  'transition' => 'transition',
  _ => 'other',
};

/// Effects on the Popular row, by id; ids missing from the library are skipped.
const popular = [
  'com.rilu.effects.deepglowpro',
  'com.alightcreative.effects.motion_wiggle',
  'com.alightcreative.effects.electricedges_saber',
  'com.alightcreative.effects.moblurae',
  'com.alightcreative.effects.pro_lens_flare',
  'com.alightcreative.effects.vhs_suite',
  'com.alightcreative.effects.chromabbr',
  'com.gmfx.effects.godrays',
  'blur.gaussian',
];

/// Everyday words and the words effects use for them: searching one also finds the others.
const synonyms = {
  'shake': ['wiggle', 'jitter', 'earthquake', 'camera shake', 'vibrate'],
  'old': ['film', 'vhs', 'retro', 'vintage', 'grain', 'sepia'],
  'film': ['old', 'vintage', 'grain', 'movie'],
  'vintage': ['old', 'film', 'retro', 'vhs', 'sepia'],
  'neon': ['glow', 'light', 'saber', 'edge'],
  'glow': ['bloom', 'neon', 'shine', 'light'],
  'rain': ['water', 'drop', 'drops', 'storm'],
  'snow': ['winter', 'flake', 'cold'],
  'fire': ['flame', 'burn', 'smoke', 'heat'],
  'blur': ['soft', 'defocus', 'bokeh'],
  'glitch': ['error', 'vhs', 'distort', 'rgb', 'datamosh'],
  'zoom': ['punch', 'scale', 'impact'],
  'sparkle': ['glitter', 'shine', 'star', 'twinkle'],
  'light': ['flare', 'rays', 'leak', 'glow'],
  'color': ['colour', 'tint', 'grade', 'hue'],
  'colour': ['color', 'tint', 'grade', 'hue'],
  'cartoon': ['comic', 'toon', 'halftone', 'outline'],
  'mirror': ['kaleidoscope', 'reflect', 'symmetry'],
  'wave': ['ripple', 'water', 'wavy'],
  'transition': ['wipe', 'reveal', 'dissolve'],
};

/// The words a query `q` stands for (the query itself first).
List<String> expand(String q) {
  final w = q.trim().toLowerCase();
  if (w.isEmpty) return const [];
  return [w, ...?synonyms[w]];
}

/// Effects matching `q` (or its synonyms): name matches first.
List<FxEntry> search(List<FxEntry> all, String q) {
  final words = expand(q);
  if (words.isEmpty) return const [];
  final byName = <FxEntry>[], other = <FxEntry>[];
  for (final e in all) {
    final n = e.name.toLowerCase();
    if (n.contains(words.first)) {
      byName.add(e);
    } else if (words.any(e.haystack.contains)) {
      other.add(e);
    }
  }
  return [...byName, ...other];
}

/// The user-facing name of a Look.
String lookLabel(AppLocalizations l, String key) => switch (key) {
  'glowUp' => l.fxLookGlowUp,
  'glitchWorld' => l.fxLookGlitchWorld,
  'retroWave' => l.fxLookRetroWave,
  'movieLooks' => l.fxLookMovieLooks,
  'fireSmoke' => l.fxLookFireSmoke,
  'galaxyStars' => l.fxLookGalaxyStars,
  'lensFlares' => l.fxLookLensFlares,
  'kaleidoscope' => l.fxLookKaleidoscope,
  'northernLights' => l.fxLookNorthernLights,
  'waterRipples' => l.fxLookWaterRipples,
  'liquidFlow' => l.fxLookLiquidFlow,
  'heatVision' => l.fxLookHeatVision,
  'mirrorSplit' => l.fxLookMirrorSplit,
  'pixelKingdom' => l.fxLookPixelKingdom,
  'comicDots' => l.fxLookComicDots,
  'stainedGlass' => l.fxLookStainedGlass,
  'godRays' => l.fxLookGodRays,
  'speedBlur' => l.fxLookSpeedBlur,
  'prismLight' => l.fxLookPrismLight,
  'glitterShine' => l.fxLookGlitterShine,
  _ => key,
};

/// The user-facing name of a category.
String groupLabel(AppLocalizations l, String key) => switch (key) {
  'blur' => l.fxGroupBlur,
  'color' => l.fxGroupColor,
  'distort' => l.fxGroupDistort,
  'generate' => l.fxGroupGenerate,
  '3d' => l.fxGroup3d,
  'drawing' => l.fxGroupDrawing,
  'stylize' => l.fxGroupStylize,
  'transform' => l.fxGroupTransform,
  'matte' => l.fxGroupMatte,
  'text' => l.fxGroupText,
  'repeat' => l.fxGroupRepeat,
  'time' => l.fxGroupTime,
  'transition' => l.fxGroupTransition,
  _ => l.fxGroupOther,
};
