import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';

/// Ready-made expressions, by their English name (also their widget key).
const expressionPresets = {
  'Wiggle': 'wiggle(2, 20)',
  'Shake': 'shake(30, 12, 0.6)',
  'Loop': 'loop()',
  'Ping-pong': "loop('pingpong')",
  'Spin': 'value + time * 90',
  'Pulse': 'value * (1 + 0.1 * Math.sin(time * 2 * Math.PI))',
  'Clamp': 'clamp(value, 0, 100)',
};

/// A preset's chip label in the current language.
String _presetLabel(AppLocalizations l, String name) => switch (name) {
  'Wiggle' => l.exprWiggle,
  'Shake' => l.exprShake,
  'Loop' => l.exprLoop,
  'Ping-pong' => l.exprPingPong,
  'Spin' => l.exprSpin,
  'Pulse' => l.exprPulse,
  'Clamp' => l.exprClamp,
  _ => name,
};

/// Edits an expression: typing is checked live against a sample `value`; Apply keeps it,
/// Remove takes it away. Returns the new source ('' to remove) or null when dismissed.
class ExpressionSheet extends StatefulWidget {
  const ExpressionSheet({
    super.key,
    required this.label,
    required this.initial,
    required this.sample,
    required this.check,
  });

  final String label;
  final String? initial;
  final List<double> sample;
  final (List<double>?, String?) Function(String source, List<double> value)
  check;

  static Future<String?> show(
    BuildContext context, {
    required String label,
    required String? initial,
    required List<double> sample,
    required (List<double>?, String?) Function(String, List<double>) check,
  }) => showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ExpressionSheet(
      label: label,
      initial: initial,
      sample: sample,
      check: check,
    ),
  );

  @override
  State<ExpressionSheet> createState() => _ExpressionSheetState();
}

class _ExpressionSheetState extends State<ExpressionSheet> {
  late final _text = TextEditingController(text: widget.initial ?? '');
  String? _error;
  List<double>? _result;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _run();
    _text.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), _run);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _run() {
    if (!mounted) return;
    final src = _text.text;
    if (src.trim().isEmpty) {
      setState(() {
        _error = null;
        _result = null;
      });
      return;
    }
    final (r, e) = widget.check(src, widget.sample);
    setState(() {
      _result = r;
      _error = e;
    });
  }

  String _fmt(List<double> v) =>
      v.map((x) => x.toStringAsFixed(x.abs() < 10 ? 2 : 0)).join(', ');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(MzSpace.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.exprTitle(widget.label),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: MzSpace.s),
              Wrap(
                spacing: MzSpace.s,
                runSpacing: MzSpace.xs,
                children: [
                  for (final MapEntry(:key, :value)
                      in expressionPresets.entries)
                    ActionChip(
                      key: Key('exprPreset-$key'),
                      label: Text(_presetLabel(l, key)),
                      onPressed: () => _text.text = value,
                    ),
                ],
              ),
              const SizedBox(height: MzSpace.s),
              TextField(
                key: const Key('exprSource'),
                controller: _text,
                autofocus: true,
                minLines: 2,
                maxLines: 6,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'value + time * 90',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: MzSpace.xs),
              Text(
                _error ??
                    (_result == null
                        ? 'time, value, index, duration · wiggle, shake, loop, clamp, lerp, ease'
                        : '→ ${_fmt(_result!)}'),
                key: const Key('exprStatus'),
                style: TextStyle(
                  fontSize: 12,
                  color: _error != null
                      ? MzPalette.of(context).danger
                      : MzPalette.of(context).textMuted,
                ),
              ),
              const SizedBox(height: MzSpace.m),
              Row(
                children: [
                  if (widget.initial != null)
                    TextButton(
                      key: const Key('exprRemove'),
                      onPressed: () => Navigator.pop(context, ''),
                      child: Text(l.remove),
                    ),
                  const Spacer(),
                  FilledButton(
                    key: const Key('exprApply'),
                    onPressed: _error != null || _text.text.trim().isEmpty
                        ? null
                        : () => Navigator.pop(context, _text.text),
                    child: Text(l.exprApply),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
