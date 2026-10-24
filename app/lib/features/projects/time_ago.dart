import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';

/// "Just now", "5 min ago", "2h ago", "Yesterday", "3 days ago", then the date.
String timeAgo(AppLocalizations l, int epochMs, {DateTime? now}) {
  if (epochMs <= 0) return '';
  final t = DateTime.fromMillisecondsSinceEpoch(epochMs);
  final n = now ?? DateTime.now();
  final d = n.difference(t);
  if (d.inMinutes < 1) return l.justNow;
  if (d.inHours < 1) return l.minutesAgo(d.inMinutes);
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final days = today.difference(day).inDays;
  if (days == 0) return l.hoursAgo(d.inHours);
  if (days == 1) return l.yesterday;
  if (days < 7) return l.daysAgo(days);
  return DateFormat.MMMd(l.localeName).format(t);
}
