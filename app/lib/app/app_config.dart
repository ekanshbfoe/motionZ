/// Product details that the owner still has to supply. Screens that need them stay hidden
/// while they are empty (P15 stop-and-ask items).
library;

/// The version shown in Settings; keep in step with `pubspec.yaml`.
const appVersion = '0.1.0';

/// Where feedback goes. Empty hides the Feedback screen.
const feedbackEmail = '';

/// Follow-us links by network name (e.g. `'Instagram': 'https://…'`). Empty hides the row.
const socialLinks = <String, String>{};

/// Whether the privacy and terms text is still a draft awaiting the owner's approval.
const legalDraft = true;
