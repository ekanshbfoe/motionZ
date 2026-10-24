// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'Neues Projekt';

  @override
  String get importPackage => 'Projektpaket importieren';

  @override
  String get startFromTemplate => 'Mit einer Vorlage beginnen';

  @override
  String get noProjects => 'Noch keine Projekte';

  @override
  String get noProjectsHint => 'Tippe auf „Neues Projekt“, um zu beginnen.';

  @override
  String get duplicate => 'Duplizieren';

  @override
  String get sharePackage => 'Als Paket teilen';

  @override
  String get delete => 'Löschen';

  @override
  String deleteTitle(String title) {
    return '„$title“ löschen?';
  }

  @override
  String get cannotUndo => 'Das lässt sich nicht rückgängig machen.';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get notAPackage => 'Diese Datei ist kein motionZ-Paket';

  @override
  String packageFailed(String error) {
    return 'Das Projekt konnte nicht verpackt werden: $error';
  }

  @override
  String get settings => 'Einstellungen';

  @override
  String get export => 'Exportieren';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'Bild';

  @override
  String get kindFrames => 'PNG-Einzelbilder';

  @override
  String get kindAudio => 'Audio';

  @override
  String get format => 'Format';

  @override
  String get codec => 'Codec';

  @override
  String get quality => 'Qualität';

  @override
  String get qualityStandard => 'Standard';

  @override
  String get qualityHigh => 'Hoch';

  @override
  String get qualityMaster => 'Master';

  @override
  String get tenBit => '10 Bit (weichere Verläufe)';

  @override
  String get colours => 'Farben';

  @override
  String get gifGlobal => 'Eine Palette für alle Bilder (kleiner)';

  @override
  String get gifDither => 'Dithering (weichere Verläufe)';

  @override
  String get loopForever => 'Endlos wiederholen';

  @override
  String get imageAtPlayhead => 'Bild an der Abspielposition';

  @override
  String get audioFormat => 'Audioformat';

  @override
  String get audioAac => 'AAC (klein)';

  @override
  String get audioFlac => 'FLAC (verlustfrei)';

  @override
  String get size => 'Größe';

  @override
  String projectSize(int width, int height) {
    return 'Projekt ($width×$height)';
  }

  @override
  String get frameRate => 'Bildrate';

  @override
  String projectRate(String fps) {
    return 'Projekt ($fps)';
  }

  @override
  String get transparentBackground => 'Transparenter Hintergrund';

  @override
  String get cannotExport => 'Diese Kombination lässt sich nicht exportieren.';

  @override
  String estimate(String size, String time) {
    return 'Etwa $size · etwa $time';
  }

  @override
  String get starting => 'Wird gestartet…';

  @override
  String frameOf(int done, int total) {
    return 'Bild $done von $total';
  }

  @override
  String get exported => 'Exportiert';

  @override
  String exportedSummary(String size, String time) {
    return 'Exportiert · $size in $time';
  }

  @override
  String alreadyExported(String size) {
    return 'Bereits exportiert · $size';
  }

  @override
  String get saveToDevice => 'Auf dem Gerät speichern';

  @override
  String get saved => 'Gespeichert';

  @override
  String get savedToDevice => 'Auf deinem Gerät gespeichert';

  @override
  String couldNotSave(String error) {
    return 'Speichern fehlgeschlagen: $error';
  }

  @override
  String get share => 'Teilen';

  @override
  String get exportAnother => 'Noch einmal exportieren';

  @override
  String get exportFailed => 'Der Export ist fehlgeschlagen';

  @override
  String get backToOptions => 'Zurück zu den Optionen';

  @override
  String get interrupted => 'Ein Export wurde unterbrochen';

  @override
  String get interruptedHint => 'Dort weitermachen, wo er aufgehört hat';

  @override
  String get resume => 'Fortsetzen';

  @override
  String exportingTitle(String title) {
    return '$title wird exportiert';
  }

  @override
  String exportedNotice(String title) {
    return '$title exportiert';
  }

  @override
  String get previewQuality => 'Vorschauqualität';

  @override
  String get previewAuto => 'Automatisch';

  @override
  String get previewAutoHint => 'Für dieses Telefon gewählt';

  @override
  String get previewSmooth => 'Flüssig';

  @override
  String get previewSmoothHint => 'Leichtere Vorschau, gleichmäßige Wiedergabe';

  @override
  String get previewBalanced => 'Ausgewogen';

  @override
  String get previewBalancedHint => 'Ein Mittelweg';

  @override
  String get previewSharp => 'Scharf';

  @override
  String get previewSharpHint => 'Volle Details, kann ruckeln';

  @override
  String get previewNote => 'Exporte nutzen immer die volle Qualität.';

  @override
  String get language => 'Sprache';

  @override
  String get systemLanguage => 'Sprache des Telefons';

  @override
  String get storage => 'Speicher';

  @override
  String get storageProxies => 'Videovorschauen';

  @override
  String get storageThumbnails => 'Miniaturen';

  @override
  String get storageAudio => 'Dekodiertes Audio';

  @override
  String get storageExports => 'Fertige Exporte';

  @override
  String get storageIncoming => 'Empfangene Dateien';

  @override
  String get storageNote => 'All das wird bei Bedarf neu erstellt.';

  @override
  String get clear => 'Leeren';

  @override
  String get diagnostics => 'Diagnose';

  @override
  String get shareDiagnostics => 'Diagnose teilen';

  @override
  String get diagnosticsNote =>
      'Nichts verlässt dein Telefon, außer du teilst es.';

  @override
  String get about => 'Info';

  @override
  String get licenses => 'Open-Source-Lizenzen';

  @override
  String get navHome => 'Home';

  @override
  String get navProjects => 'Projects';

  @override
  String get navTemplates => 'Templates';

  @override
  String get comingSoon => 'Coming in this update';

  @override
  String get quickStart => 'Quick start';

  @override
  String get recent => 'Recent';

  @override
  String get viewAll => 'View all';

  @override
  String get recentEmpty => 'Your projects show up here';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int n) {
    return '$n min ago';
  }

  @override
  String hoursAgo(int n) {
    return '${n}h ago';
  }

  @override
  String get yesterday => 'Yesterday';

  @override
  String daysAgo(int n) {
    return '$n days ago';
  }

  @override
  String fps(int n) {
    return '$n fps';
  }

  @override
  String get search => 'Search';

  @override
  String get importProject => 'Import a project file';

  @override
  String get rename => 'Rename';

  @override
  String get open => 'Open';

  @override
  String get renameTitle => 'Rename project';

  @override
  String get name => 'Name';

  @override
  String get save => 'Save';

  @override
  String get today => 'Today';

  @override
  String get thisWeek => 'This week';

  @override
  String get earlier => 'Earlier';

  @override
  String get groups => 'Groups';

  @override
  String get elements => 'Elements';

  @override
  String get sortRecent => 'Recent';

  @override
  String get sortName => 'Name';

  @override
  String get sortLength => 'Length';

  @override
  String sortBy(String order) {
    return 'Sort: $order';
  }

  @override
  String get importShort => 'Import';

  @override
  String get searchProjects => 'Search projects and groups';

  @override
  String get noGroups => 'No groups yet';

  @override
  String get noGroupsHint =>
      'Group projects to keep clients, series or school work together.';

  @override
  String get noElements => 'No elements yet';

  @override
  String get noElementsHint =>
      'Elements are reusable pieces — a logo sting, a lower third — you insert into projects.';

  @override
  String get newGroup => 'New group';

  @override
  String projectsInGroup(int n) {
    return '$n projects';
  }

  @override
  String get newInGroup => 'New in group';

  @override
  String get moveToGroup => 'Move to group';

  @override
  String get noGroup => 'No group';

  @override
  String get renameGroup => 'Rename group';

  @override
  String get deleteGroup => 'Delete group';

  @override
  String deleteGroupTitle(String name) {
    return 'Delete the group “$name”?';
  }

  @override
  String get deleteGroupBody => 'Its projects stay; they just leave the group.';

  @override
  String get groupName => 'Group name';

  @override
  String get all => 'All';

  @override
  String get searchHint => 'Matches titles, group names and formats like 9:16.';

  @override
  String noMatches(String query) {
    return 'Nothing matches “$query”';
  }

  @override
  String get newElement => 'New element';

  @override
  String get templatesHint =>
      'Start from a ready-made project and make it yours.';

  @override
  String get modeProject => 'Project';

  @override
  String get modeElement => 'Element';

  @override
  String get frame => 'Frame';

  @override
  String get resolution => 'Resolution';

  @override
  String get background => 'Background';

  @override
  String get saveToGroup => 'Save to group';

  @override
  String get createProjectButton => 'Create project';

  @override
  String get createElementButton => 'Create element';

  @override
  String get frameStory => 'Story';

  @override
  String get frameVideo => 'Video';

  @override
  String get frameFeed => 'Feed';

  @override
  String get frameSquare => 'Square';

  @override
  String get frameClassic => 'Classic';

  @override
  String get frameCinema => 'Cinema';

  @override
  String get frameCustom => 'Custom';

  @override
  String untitledOn(String date) {
    return 'Untitled · $date';
  }

  @override
  String elementN(int n) {
    return 'Element $n';
  }

  @override
  String get elementWhere =>
      'Saved to Projects → Elements and the editor’s Add → My elements. Starts at 5 s.';

  @override
  String ratioLocked(String ratio) {
    return 'Ratio locked · $ratio';
  }

  @override
  String get ratioFree => 'Free ratio';

  @override
  String evenMax(int max) {
    return 'Even numbers · max $max';
  }

  @override
  String get colorBlack => 'Black';

  @override
  String get colorWhite => 'White';

  @override
  String get colorGrey => 'Grey';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorTransparent => 'Transparent';

  @override
  String get colorCustom => 'Custom colour';

  @override
  String customSize(int width, int height) {
    return 'Custom · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'Lock the ratio';

  @override
  String get swapOrientation => 'Swap portrait and landscape';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (new)';
  }

  @override
  String get width => 'Width';

  @override
  String get height => 'Height';

  @override
  String get add => 'Add';

  @override
  String get swipeForMore => 'swipe for more →';

  @override
  String get addMedia => 'Media';

  @override
  String get addText => 'Text';

  @override
  String get addShape => 'Shape';

  @override
  String get addAudio => 'Audio';

  @override
  String get addDraw => 'Draw';

  @override
  String get addPen => 'Pen';

  @override
  String get addElements => 'Elements';

  @override
  String get addCamera => 'Camera';

  @override
  String get addNull => 'Null';

  @override
  String get addAdjustment => 'Adjustment';

  @override
  String get split => 'Split';

  @override
  String get group => 'Group';

  @override
  String get ungroup => 'Ungroup';

  @override
  String get points => 'Points';

  @override
  String get deselect => 'Deselect';

  @override
  String layersSelected(int n) {
    return '$n layers';
  }

  @override
  String get propTransform => 'Transform & 3D';

  @override
  String get propFill => 'Fill & Colour';

  @override
  String get propOutline => 'Outline & Shadow';

  @override
  String get propText => 'Text';

  @override
  String get propSpeed => 'Speed & Volume';

  @override
  String get propVolume => 'Volume';

  @override
  String get propCamera => 'Camera';

  @override
  String get propBlend => 'Blend & Clip';

  @override
  String get propMotion => 'Motion';

  @override
  String get propEffects => 'Effects';

  @override
  String get autoKey => 'Auto-key';

  @override
  String get noElementsToInsert =>
      'No elements yet. Make one from New project → Element.';

  @override
  String get done => 'Done';

  @override
  String get penMode => 'Pen';

  @override
  String get penEditMode => 'Pen · edit points';

  @override
  String get drawMode => 'Draw';

  @override
  String get penHint =>
      'Tap to add points, drag to curve, tap the first point to close.';

  @override
  String get penEditHint => 'Drag points and handles.';

  @override
  String get undoPoint => 'Remove last point';

  @override
  String get precisionPad => 'Slide here to nudge the last point';

  @override
  String get brushSize => 'Size';

  @override
  String get brushPen => 'Pen';

  @override
  String get brushBrush => 'Brush';

  @override
  String get brushMarker => 'Marker';

  @override
  String get brushEraser => 'Eraser';

  @override
  String get textMode => 'Text';

  @override
  String get defaultFont => 'Default';

  @override
  String get textSize => 'Size';

  @override
  String get textColour => 'Text colour';

  @override
  String get alignment => 'Alignment';

  @override
  String get photosVideos => 'Photos & videos';

  @override
  String get photosVideosHint => 'Your gallery, no extra permission';

  @override
  String get filesSource => 'Files';

  @override
  String get filesHint => 'ProRes, GIF, PNG sequences and other apps’ folders';

  @override
  String get mediaNote => 'New media lands on its own track at the playhead.';

  @override
  String get myElements => 'My elements';

  @override
  String get newElementHint => 'Make one from New project → Element.';

  @override
  String get kindFrame => 'Frame';

  @override
  String get kindPackage => 'Package';

  @override
  String get advanced => 'Advanced';

  @override
  String get container => 'Container';

  @override
  String get encoder => 'Encoder';

  @override
  String get encoderAuto => 'Automatic';

  @override
  String get encoderHardware => 'Hardware';

  @override
  String get encoderSoftware => 'Software';

  @override
  String get needsWebm => 'Needs WebM · VP9';

  @override
  String get notOnThisPhone => 'Not on this phone';

  @override
  String aboutSize(String size) {
    return '≈ $size';
  }

  @override
  String aboutTime(String time) {
    return '≈ $time to export';
  }

  @override
  String freeSpace(String size) {
    return '$size free';
  }

  @override
  String get presets => 'Presets';

  @override
  String get lastUsed => 'Last used';

  @override
  String get saveCurrent => 'Save current';

  @override
  String get presetName => 'Preset name';

  @override
  String exportKind(String kind) {
    return 'Export $kind';
  }

  @override
  String get exporting => 'Exporting';

  @override
  String get frames => 'frames';

  @override
  String get speed => 'speed';

  @override
  String get timeLeft => 'left';

  @override
  String get soFar => 'so far';

  @override
  String get stageRender => 'Render';

  @override
  String get stageEncode => 'Encode';

  @override
  String get stageAudio => 'Audio';

  @override
  String get stagePackage => 'Package';

  @override
  String get stageVerify => 'Verify';

  @override
  String get leaveHint =>
      'You can leave motionZ — it keeps going and tells you when it’s done.';

  @override
  String get holdToCancel => 'Hold to cancel';

  @override
  String get turbo => 'Turbo';

  @override
  String get turboHint => 'Hides the live preview for the fastest export';

  @override
  String get doneTitle => 'Done';

  @override
  String exportedIn(String time) {
    return 'Exported in $time';
  }

  @override
  String get exportAgainAs => 'Export again as';

  @override
  String get backToEditor => 'Back to editor';

  @override
  String failedAt(int percent) {
    return 'Stopped at $percent%';
  }

  @override
  String get projectSafe => 'Your project is safe — nothing was changed.';

  @override
  String get fixSoftware => 'Try the software encoder';

  @override
  String get fixSoftwareHint => 'Slower, but works on every phone';

  @override
  String get fixLower => 'Lower to 1080p';

  @override
  String get fixLowerHint => 'The same codec, fewer pixels';

  @override
  String get fixH264 => 'Switch to H.264';

  @override
  String get fixH264Hint => 'The most compatible codec';

  @override
  String get fixFreeSpace => 'Free up space';

  @override
  String get fixFreeSpaceHint => 'Clear caches in Settings, then try again';

  @override
  String get fixTryAgain => 'Try again';

  @override
  String get fixTryAgainHint => 'Same settings';

  @override
  String get whyFailed => 'Why it stopped';

  @override
  String get tryThese => 'Try one of these';

  @override
  String get defaultFormat => 'Default format';

  @override
  String get saveDefault => 'Save as default';

  @override
  String get yourStudio => 'Your studio';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects projects · $elements elements';
  }

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get keepEditorDark => 'Keep the editor dark';

  @override
  String get keepEditorDarkHint => 'Colours on the canvas read truest on dark';

  @override
  String get reduceMotion => 'Reduce motion';

  @override
  String get reduceMotionHint => 'Fewer springs, no parallax';

  @override
  String get editorSection => 'Editor';

  @override
  String get newProjects => 'New projects';

  @override
  String get rememberLastUsed => 'Start from the last format used';

  @override
  String get rememberLastUsedHint => 'Otherwise the default format below';

  @override
  String get clearAll => 'Clear all';

  @override
  String storageUsed(String size) {
    return '$size of caches';
  }

  @override
  String get help => 'Help';

  @override
  String get sendFeedback => 'Send feedback';

  @override
  String get sendFeedbackHint => 'Ideas, bugs, anything';

  @override
  String get privacyTerms => 'Privacy & terms';

  @override
  String get privacyTermsHint =>
      'Short version: your projects never leave your phone';

  @override
  String get privacy => 'Privacy';

  @override
  String get terms => 'Terms';

  @override
  String get draft => 'DRAFT';

  @override
  String get followUs => 'Follow us';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get replayIntro => 'Replay the intro';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackKind => 'What is it about?';

  @override
  String get feedbackIdea => 'Idea';

  @override
  String get feedbackBug => 'Bug';

  @override
  String get feedbackOther => 'Other';

  @override
  String get feedbackHint => 'Tell us what happened or what you would like…';

  @override
  String get includeDiagnostics => 'Include device details';

  @override
  String get includeDiagnosticsHint =>
      'Android version, GPU and memory — no projects or media';

  @override
  String get send => 'Send';

  @override
  String get noEmailApp => 'No email app found';

  @override
  String get privacySummary =>
      'motionZ works offline. No account, no ads, no tracking. Your projects, media and exports stay on this device unless you share them.';

  @override
  String get introTitle => 'Motion, made on your phone';

  @override
  String get introBody =>
      'Keyframes, effects, text and 4K export — a whole motion studio in your pocket. Flick the tools around.';

  @override
  String get introStart => 'Start creating';

  @override
  String get introSkip => 'Skip';

  @override
  String get toolKeyframes => 'Keyframes';

  @override
  String get toolEffects => 'Effects';

  @override
  String get toolMasks => 'Masks';

  @override
  String get toolExport4k => '4K export';

  @override
  String get toolCurves => 'Curves';

  @override
  String get toolScripting => 'Scripting';
}
