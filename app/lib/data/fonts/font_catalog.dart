import 'dart:convert';

import 'package:flutter/services.dart';

/// A Google Fonts family from the bundled catalog (`tools/fonts/build_catalog.py`).
class CatalogFont {
  const CatalogFont({
    required this.family,
    required this.category,
    required this.weights,
    required this.italic,
    required this.popularity,
    this.weightAxis,
  });

  final String family;
  final String category;

  /// Static weights Google serves.
  final List<int> weights;
  final bool italic;
  final int popularity;

  /// Min and max of the weight axis for variable families.
  final (int, int)? weightAxis;

  factory CatalogFont.fromJson(Map<String, Object?> j) {
    final v = j['v'] as List?;
    return CatalogFont(
      family: j['f']! as String,
      category: j['c'] as String? ?? '',
      weights: [for (final w in j['w']! as List) (w as num).toInt()],
      italic: j['i'] == true,
      popularity: (j['p'] as num? ?? 9999).toInt(),
      weightAxis: v == null
          ? null
          : ((v[0] as num).toInt(), (v[1] as num).toInt()),
    );
  }

  /// The served weight closest to `want`.
  int nearestWeight(int want) =>
      weights.reduce((a, b) => (a - want).abs() <= (b - want).abs() ? a : b);
}

/// The open-source Google Fonts families the font browser offers, most popular first.
class FontCatalog {
  FontCatalog(this.fonts);

  final List<CatalogFont> fonts;

  static const asset = 'assets/fonts/google-fonts.json';

  static Future<FontCatalog> load([AssetBundle? bundle]) async {
    final text = await (bundle ?? rootBundle).loadString(asset);
    return FontCatalog([
      for (final j in jsonDecode(text) as List)
        CatalogFont.fromJson(j as Map<String, Object?>),
    ]);
  }

  List<String> get categories {
    final s = {for (final f in fonts) f.category}..remove('');
    return s.toList()..sort();
  }

  CatalogFont? byFamily(String family) {
    for (final f in fonts) {
      if (f.family.toLowerCase() == family.toLowerCase()) return f;
    }
    return null;
  }

  /// Families whose name contains `query` (case-insensitive), optionally in one category.
  List<CatalogFont> search(String query, {String? category}) {
    final q = query.trim().toLowerCase();
    return [
      for (final f in fonts)
        if ((category == null || f.category == category) &&
            (q.isEmpty || f.family.toLowerCase().contains(q)))
          f,
    ];
  }
}
