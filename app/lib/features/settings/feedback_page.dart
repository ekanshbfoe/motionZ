import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_config.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';

/// Opens a web link outside the app.
Future<bool> openLink(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// The feedback email for `kind` and `message`, with device details when given.
Uri feedbackMail({
  required String to,
  required String kind,
  required String message,
  String? device,
}) => Uri(
  scheme: 'mailto',
  path: to,
  query: [
    'subject=${Uri.encodeComponent('motionZ $appVersion · $kind')}',
    'body=${Uri.encodeComponent([message, if (device != null) '\n---\n$device'].join())}',
  ].join('&'),
);

/// Feedback (P15): pick a kind, write, optionally attach device details, and send through
/// the phone's email app. Shown only once [feedbackEmail] is set.
class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key, this.device, this.send});

  /// Device details to attach (Android version, GPU, memory); null hides the option.
  final String? device;

  /// Sends the email (tests pass their own); returns false when no app took it.
  final Future<bool> Function(Uri mail)? send;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  var _kind = 'idea';
  var _withDevice = true;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l = context.l10n;
    final kinds = {
      'idea': l.feedbackIdea,
      'bug': l.feedbackBug,
      'other': l.feedbackOther,
    };
    final mail = feedbackMail(
      to: feedbackEmail,
      kind: kinds[_kind]!,
      message: _text.text.trim(),
      device: _withDevice ? widget.device : null,
    );
    final ok = await (widget.send ?? launchUrl)(mail);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).maybePop();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.noEmailApp)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.feedbackTitle)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                MzSectionLabel(
                  l.feedbackKind,
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
                ),
                MzSegmented<String>(
                  segments: [
                    MzSegment(
                      'idea',
                      l.feedbackIdea,
                      key: const Key('fb-idea'),
                    ),
                    MzSegment('bug', l.feedbackBug, key: const Key('fb-bug')),
                    MzSegment(
                      'other',
                      l.feedbackOther,
                      key: const Key('fb-other'),
                    ),
                  ],
                  selected: _kind,
                  onChanged: (k) => setState(() => _kind = k),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('feedbackText'),
                  controller: _text,
                  minLines: 6,
                  maxLines: 12,
                  onChanged: (_) => setState(() {}),
                  style: MzType.body(size: 15, color: p.text),
                  decoration: InputDecoration(hintText: l.feedbackHint),
                ),
                if (widget.device != null) ...[
                  const SizedBox(height: 12),
                  MzGroup(
                    children: [
                      MzRow(
                        key: const Key('fbDevice'),
                        icon: Icons.phone_android,
                        title: l.includeDiagnostics,
                        subtitle: l.includeDiagnosticsHint,
                        toggle: _withDevice,
                        onToggle: (v) => setState(() => _withDevice = v),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: MzSlabButton(
                key: const Key('sendFeedback'),
                label: l.send,
                icon: Icons.send,
                onTap: _text.text.trim().isEmpty ? null : _send,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
