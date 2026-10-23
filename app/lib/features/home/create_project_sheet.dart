import 'package:flutter/material.dart';

import '../../design/tokens.dart';

/// Canvas presets: name, aspect (w/h).
const aspectPresets = <(String, int, int)>[
  ('9:16', 9, 16),
  ('16:9', 16, 9),
  ('1:1', 1, 1),
  ('4:5', 4, 5),
  ('4:3', 4, 3),
  ('21:9', 21, 9),
];

const resolutions = <(String, int)>[
  ('720p', 720),
  ('1080p', 1080),
  ('1440p', 1440),
  ('4K', 2160),
];
const frameRates = <double>[24, 25, 30, 50, 60];

class NewProjectSpec {
  const NewProjectSpec({
    required this.title,
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.backgroundRgba,
  });
  final String title;
  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final int backgroundRgba;
}

/// Width × height for an aspect at a "short side" resolution, both even.
(int, int) canvasSize(int aw, int ah, int shortSide) {
  int even(double v) => (v.round() ~/ 2) * 2;
  return aw >= ah
      ? (even(shortSide * aw / ah), shortSide)
      : (shortSide, even(shortSide * ah / aw));
}

class CreateProjectSheet extends StatefulWidget {
  const CreateProjectSheet({super.key});

  static Future<NewProjectSpec?> show(BuildContext context) =>
      showModalBottomSheet<NewProjectSpec>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const CreateProjectSheet(),
      );

  @override
  State<CreateProjectSheet> createState() => _CreateProjectSheetState();
}

class _CreateProjectSheetState extends State<CreateProjectSheet> {
  final _title = TextEditingController(text: 'Untitled');
  int _aspect = 0;
  int _resolution = 1;
  double _fps = 30;
  int _seconds = 10;
  Color _background = Colors.black;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final (_, aw, ah) = aspectPresets[_aspect];
    final (w, h) = canvasSize(aw, ah, resolutions[_resolution].$2);
    final c = _background;
    final rgba =
        ((c.r * 255).round() << 24) |
        ((c.g * 255).round() << 16) |
        ((c.b * 255).round() << 8) |
        0xff;
    Navigator.of(context).pop(
      NewProjectSpec(
        title: _title.text.trim().isEmpty ? 'Untitled' : _title.text.trim(),
        width: w,
        height: h,
        fps: _fps,
        durationMs: _seconds * 1000,
        backgroundRgba: rgba,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (_, aw, ah) = aspectPresets[_aspect];
    final (w, h) = canvasSize(aw, ah, resolutions[_resolution].$2);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MzSpace.l,
        0,
        MzSpace.l,
        MediaQuery.viewInsetsOf(context).bottom + MzSpace.l,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('New project', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: MzSpace.m),
          TextField(
            key: const Key('newProjectTitle'),
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: MzSpace.l),
          const _Label('Aspect ratio'),
          Wrap(
            spacing: MzSpace.s,
            children: [
              for (var i = 0; i < aspectPresets.length; i++)
                ChoiceChip(
                  key: Key('aspect-${aspectPresets[i].$1}'),
                  label: Text(aspectPresets[i].$1),
                  selected: _aspect == i,
                  onSelected: (_) => setState(() => _aspect = i),
                ),
            ],
          ),
          const _Label('Resolution'),
          Wrap(
            spacing: MzSpace.s,
            children: [
              for (var i = 0; i < resolutions.length; i++)
                ChoiceChip(
                  label: Text(resolutions[i].$1),
                  selected: _resolution == i,
                  onSelected: (_) => setState(() => _resolution = i),
                ),
            ],
          ),
          const _Label('Frame rate'),
          Wrap(
            spacing: MzSpace.s,
            children: [
              for (final f in frameRates)
                ChoiceChip(
                  label: Text('${f.toInt()} fps'),
                  selected: _fps == f,
                  onSelected: (_) => setState(() => _fps = f),
                ),
            ],
          ),
          const _Label('Length'),
          Slider(
            value: _seconds.toDouble(),
            min: 1,
            max: 120,
            divisions: 119,
            label: '${_seconds}s',
            onChanged: (v) => setState(() => _seconds = v.round()),
          ),
          const _Label('Background'),
          Wrap(
            spacing: MzSpace.s,
            children: [
              for (final c in const [
                Colors.black,
                Colors.white,
                Color(0xFF7C6CF2),
                Color(0xFF1E88E5),
                Color(0xFF00C853),
                Colors.transparent,
              ])
                GestureDetector(
                  onTap: () => setState(() => _background = c),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _background == c
                            ? MzColors.accent
                            : MzColors.outline,
                        width: _background == c ? 3 : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: MzSpace.l),
          Text(
            '$w × $h · ${_fps.toInt()} fps · ${_seconds}s',
            key: const Key('newProjectSummary'),
            style: const TextStyle(color: MzColors.textMuted),
          ),
          const SizedBox(height: MzSpace.m),
          FilledButton(
            key: const Key('createProject'),
            onPressed: _submit,
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: MzSpace.m, bottom: MzSpace.xs),
    child: Text(
      text,
      style: const TextStyle(color: MzColors.textMuted, fontSize: 12),
    ),
  );
}
