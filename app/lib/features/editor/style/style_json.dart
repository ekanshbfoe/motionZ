import 'dart:ui' show Color;

/// Builders and readers for style values in the document's own JSON format (the engine's
/// `mz-model` serde output): tracks are `{"value": v, "keys": [...]}`, colours `{r, g, b, a}`,
/// vectors `{x, y}`.
typedef Json = Map<String, Object?>;

Json fixed(Object v) => {'value': v};

Json rgba(Color c) => {'r': c.r, 'g': c.g, 'b': c.b, 'a': c.a};

Json vec2(double x, double y) => {'x': x, 'y': y};

/// The static value of a track (the base value when it is keyframed).
Object? trackValue(Object? track) =>
    track is Map<String, Object?> ? track['value'] : null;

double? trackDouble(Object? track) => (trackValue(track) as num?)?.toDouble();

Color? trackColor(Object? track) {
  final v = trackValue(track);
  if (v is! Map<String, Object?>) return null;
  double c(String k) => (v[k] as num? ?? 0).toDouble();
  return Color.from(alpha: c('a'), red: c('r'), green: c('g'), blue: c('b'));
}

Json solidFill(Color c) => {'type': 'solid', 'color': fixed(rgba(c))};

/// A two-stop gradient; `kind` is `linear`, `radial` or `sweep`.
Json gradientFill(String kind, Color from, Color to) => {
  'type': 'gradient',
  'kind': kind,
  'stops': [
    {'at': 0.0, 'color': fixed(rgba(from))},
    {'at': 1.0, 'color': fixed(rgba(to))},
  ],
  'start': fixed(kind == 'linear' ? vec2(0, 0.5) : vec2(0.5, 0.5)),
  'end': fixed(vec2(1, 0.5)),
};

/// The colours of a gradient fill's first and last stops.
(Color, Color)? gradientColors(Json fill) {
  final stops = fill['stops'];
  if (stops is! List || stops.isEmpty) return null;
  Color? at(Object? s) =>
      s is Map<String, Object?> ? trackColor(s['color']) : null;
  final a = at(stops.first), b = at(stops.last);
  return a == null || b == null ? null : (a, b);
}

Json stroke({Color color = const Color(0xFFFFFFFF), double width = 4}) => {
  'color': fixed(rgba(color)),
  'width': fixed(width),
  'align': 'center',
  'cap': 'round',
  'join': 'round',
  'dashes': <double>[],
  'dash_offset': fixed(0.0),
  'start': 'none',
  'end': 'none',
  'end_scale': 1.5,
};

Json shadow() => {
  'color': fixed(rgba(const Color(0x80000000))),
  'offset': fixed(vec2(0, 8)),
  'blur': fixed(16.0),
  'spread': fixed(0.0),
};

Json glow({Color color = const Color(0xFFFFFFFF)}) => {
  'color': fixed(rgba(color)),
  'radius': fixed(12.0),
  'intensity': fixed(1.0),
};

Json border({
  Color color = const Color(0xFFFFFFFF),
  double width = 4,
  String align = 'outside',
  double softness = 0,
}) => {
  'color': fixed(rgba(color)),
  'width': fixed(width),
  'align': align,
  'softness': fixed(softness),
};

Json font(
  String family, {
  int weight = 400,
  bool italic = false,
  String source = 'google',
}) => {'family': family, 'weight': weight, 'italic': italic, 'source': source};

/// A copy of `m` with `key` set (for editing nested style objects).
Json withKey(Json m, String key, Object? value) => {...m, key: value};
