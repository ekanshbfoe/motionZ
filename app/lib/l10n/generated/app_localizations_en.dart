// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'New project';

  @override
  String get importPackage => 'Import a project package';

  @override
  String get startFromTemplate => 'Start from a template';

  @override
  String get noProjects => 'No projects yet';

  @override
  String get noProjectsHint => 'Tap “New project” to start.';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get sharePackage => 'Share as package';

  @override
  String get delete => 'Delete';

  @override
  String deleteTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get cannotUndo => 'This cannot be undone.';

  @override
  String get cancel => 'Cancel';

  @override
  String get notAPackage => 'That file is not a motionZ package';

  @override
  String packageFailed(String error) {
    return 'Could not package the project: $error';
  }

  @override
  String get settings => 'Settings';

  @override
  String get export => 'Export';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'Image';

  @override
  String get kindFrames => 'PNG frames';

  @override
  String get kindAudio => 'Audio';

  @override
  String get format => 'Format';

  @override
  String get codec => 'Codec';

  @override
  String get quality => 'Quality';

  @override
  String get qualityStandard => 'Standard';

  @override
  String get qualityHigh => 'High';

  @override
  String get qualityMaster => 'Master';

  @override
  String get tenBit => '10-bit (smoother gradients)';

  @override
  String get colours => 'Colours';

  @override
  String get gifGlobal => 'One palette for all frames (smaller)';

  @override
  String get gifDither => 'Dither (smoother gradients)';

  @override
  String get loopForever => 'Loop forever';

  @override
  String get imageAtPlayhead => 'Image at the playhead';

  @override
  String get audioFormat => 'Audio format';

  @override
  String get audioAac => 'AAC (small)';

  @override
  String get audioFlac => 'FLAC (lossless)';

  @override
  String get size => 'Size';

  @override
  String projectSize(int width, int height) {
    return 'Project ($width×$height)';
  }

  @override
  String get frameRate => 'Frame rate';

  @override
  String projectRate(String fps) {
    return 'Project ($fps)';
  }

  @override
  String get transparentBackground => 'Transparent background';

  @override
  String get cannotExport => 'This combination cannot be exported.';

  @override
  String estimate(String size, String time) {
    return 'About $size · about $time';
  }

  @override
  String get starting => 'Starting…';

  @override
  String frameOf(int done, int total) {
    return 'Frame $done of $total';
  }

  @override
  String get exported => 'Exported';

  @override
  String exportedSummary(String size, String time) {
    return 'Exported · $size in $time';
  }

  @override
  String alreadyExported(String size) {
    return 'Already exported · $size';
  }

  @override
  String get saveToDevice => 'Save to device';

  @override
  String get saved => 'Saved';

  @override
  String get savedToDevice => 'Saved to your device';

  @override
  String couldNotSave(String error) {
    return 'Could not save: $error';
  }

  @override
  String get share => 'Share';

  @override
  String get exportAnother => 'Export another';

  @override
  String get exportFailed => 'The export failed';

  @override
  String get backToOptions => 'Back to options';

  @override
  String get interrupted => 'An export was interrupted';

  @override
  String get interruptedHint => 'Pick up where it stopped';

  @override
  String get resume => 'Resume';

  @override
  String exportingTitle(String title) {
    return 'Exporting $title';
  }

  @override
  String exportedNotice(String title) {
    return '$title exported';
  }

  @override
  String get previewQuality => 'Preview quality';

  @override
  String get previewAuto => 'Automatic';

  @override
  String get previewAutoHint => 'Chosen for this phone';

  @override
  String get previewSmooth => 'Smooth';

  @override
  String get previewSmoothHint => 'Lighter preview, steady playback';

  @override
  String get previewBalanced => 'Balanced';

  @override
  String get previewBalancedHint => 'A middle ground';

  @override
  String get previewSharp => 'Sharp';

  @override
  String get previewSharpHint => 'Full detail, may stutter';

  @override
  String get previewNote => 'Exports always use full quality.';

  @override
  String get language => 'Language';

  @override
  String get systemLanguage => 'Phone\'s language';

  @override
  String get storage => 'Storage';

  @override
  String get storageProxies => 'Video previews';

  @override
  String get storageThumbnails => 'Thumbnails';

  @override
  String get storageAudio => 'Decoded audio';

  @override
  String get storageExports => 'Finished exports';

  @override
  String get storageIncoming => 'Received files';

  @override
  String get storageNote => 'All of these are rebuilt when needed.';

  @override
  String get clear => 'Clear';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get shareDiagnostics => 'Share diagnostics';

  @override
  String get diagnosticsNote =>
      'Nothing leaves your phone unless you share it.';

  @override
  String get about => 'About';

  @override
  String get licenses => 'Open-source licences';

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

  @override
  String get interfaceScale => 'Interface scale';

  @override
  String get interfaceScaleHint =>
      'Make everything bigger or smaller. Let go to apply.';

  @override
  String get interfaceScaleReset => 'Reset';

  @override
  String get yourTemplates => 'Your templates';

  @override
  String get yourTemplatesHint =>
      'Projects you imported or saved. Tap one to start a new project from it.';

  @override
  String get noTemplates => 'No templates yet';

  @override
  String get noTemplatesHint =>
      'Import a .mzp file someone shared with you, or save one of your projects as a template from its ••• menu.';

  @override
  String get importMzp => 'Import .mzp';

  @override
  String get importMzpHint => 'motionZ files only';

  @override
  String get uploadXml => 'Upload XML file';

  @override
  String get uploadXmlHint => 'Converts to .mzp';

  @override
  String get comingSoonBadge => 'SOON';

  @override
  String get xmlComingSoon => 'XML import is coming soon';

  @override
  String get templatesAll => 'All';

  @override
  String get templatesImported => 'Imported';

  @override
  String get templatesSaved => 'Saved';

  @override
  String get recentlyAdded => 'Recently added';

  @override
  String templateImportedWhen(String when) {
    return 'Imported · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'Saved · from $title';
  }

  @override
  String templateSavedWhen(String when) {
    return 'Saved · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name added to your templates';
  }

  @override
  String get useTemplate => 'Use';

  @override
  String get notMzpTitle => 'Not a motionZ file';

  @override
  String notMzpBody(String name) {
    return '“$name” isn’t a .mzp package, so it can’t be imported. Only .mzp files exported from motionZ work here.';
  }

  @override
  String get chooseAnother => 'Choose another';

  @override
  String get newProjectFromTemplate => 'Start new project from it';

  @override
  String get shareMzp => 'Share .mzp file';

  @override
  String get removeFromLibrary => 'Remove from library';

  @override
  String get removeFromLibraryHint =>
      'Projects you made from it stay as they are';

  @override
  String removeTemplateTitle(String name) {
    return 'Remove “$name” from your templates?';
  }

  @override
  String get remove => 'Remove';

  @override
  String get saveAsTemplate => 'Save as template';

  @override
  String savedAsTemplate(String name) {
    return '$name saved to your templates';
  }

  @override
  String get starters => 'Starters';

  @override
  String get searchTemplates => 'Search templates';

  @override
  String get viewTemplates => 'View';

  @override
  String get templatesTabEmptyHint =>
      'Or save one of your projects as a template';

  @override
  String get templateTag => 'Template';

  @override
  String editFailed(String reason) {
    return 'Couldn\'t do that: $reason';
  }

  @override
  String get libraryLoadFailed => 'Couldn\'t load your projects';

  @override
  String get retry => 'Retry';

  @override
  String studioTemplates(int count) {
    return '$count templates';
  }

  @override
  String get templatesFilterEmpty => 'None here yet';

  @override
  String get starterTitleCard => 'Title card';

  @override
  String get starterStory => 'Story';

  @override
  String get starterCards => '3D cards';

  @override
  String get starterLowerThird => 'Lower third';

  @override
  String copyOf(String title) {
    return '$title copy';
  }

  @override
  String get undo => 'Undo';

  @override
  String undoNamed(String action) {
    return 'Undo $action';
  }

  @override
  String get redo => 'Redo';

  @override
  String get previousFrame => 'Previous frame';

  @override
  String get nextFrame => 'Next frame';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get timelineAddMedia => 'Add media';

  @override
  String get timelineAddMusic => 'Add music';

  @override
  String get timelineLabel => 'Timeline';

  @override
  String get timelineHint => 'Tap a clip to select it, drag to scrub';

  @override
  String get canvasLabel => 'Canvas';

  @override
  String get canvasHint => 'Tap a layer to select it, drag to move it';

  @override
  String get edit => 'Edit';

  @override
  String get rotateAndScale => 'Rotate and scale';

  @override
  String get showThisPage => 'Show this page';

  @override
  String get showEverySection => 'Show every section';

  @override
  String get selectALayer => 'Select a layer';

  @override
  String get scale => 'Scale';

  @override
  String get rotation => 'Rotation';

  @override
  String get opacity => 'Opacity';

  @override
  String get colour => 'Colour';

  @override
  String get styleCorners => 'Corners';

  @override
  String get styleFont => 'Font';

  @override
  String get styleRegular => 'Regular';

  @override
  String get styleBold => 'Bold';

  @override
  String get alignLeft => 'Left';

  @override
  String get alignCentre => 'Centre';

  @override
  String get alignRight => 'Right';

  @override
  String get alignJustify => 'Justify';

  @override
  String get styleSpacing => 'Spacing';

  @override
  String get styleLines => 'Lines';

  @override
  String get styleFill => 'Fill';

  @override
  String get fillNone => 'None';

  @override
  String get fillSolid => 'Solid';

  @override
  String get fillLinear => 'Linear';

  @override
  String get fillRadial => 'Radial';

  @override
  String get fillSweep => 'Sweep';

  @override
  String get gradientFrom => 'From';

  @override
  String get gradientTo => 'To';

  @override
  String get styleOutline => 'Outline';

  @override
  String get strokeInside => 'Inside';

  @override
  String get strokeCentre => 'Centre';

  @override
  String get strokeOutside => 'Outside';

  @override
  String get styleDashed => 'Dashed';

  @override
  String get trimFrom => 'Trim from';

  @override
  String get trimTo => 'Trim to';

  @override
  String get styleShadow => 'Shadow';

  @override
  String get styleBlur => 'Blur';

  @override
  String get styleDistance => 'Distance';

  @override
  String get styleGlow => 'Glow';

  @override
  String get styleRadius => 'Radius';

  @override
  String get styleStrength => 'Strength';

  @override
  String get styleBorder => 'Border';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'Depth';

  @override
  String get composeTiltX => 'Tilt X';

  @override
  String get composeTiltY => 'Tilt Y';

  @override
  String get cameraPerspective => 'Perspective';

  @override
  String get cameraFlat => 'Flat';

  @override
  String get cameraLens => 'Lens';

  @override
  String get cameraFog => 'Fog';

  @override
  String get cameraFogFar => 'Fog far';

  @override
  String get cameraDepthOfField => 'Depth of field';

  @override
  String get cameraFocus => 'Focus';

  @override
  String get retimeOff => 'Off';

  @override
  String get retimeStretch => 'Stretch';

  @override
  String get retimeFreezeEnd => 'Freeze end';

  @override
  String get retimeLoop => 'Loop';

  @override
  String get retimeLoopToFit => 'Loop to fit';

  @override
  String get retimePlayOnce => 'Play once';

  @override
  String get groupPassThrough => 'Pass-through';

  @override
  String get groupIsolated => 'Isolated';

  @override
  String get groupFixedSize => 'Fixed size';

  @override
  String get groupFillClip => 'Fill clip';

  @override
  String get groupShowBackground => 'Show background';

  @override
  String get composeTiming => 'Timing';

  @override
  String get composeSpeed => 'Speed';

  @override
  String get clipReverse => 'Reverse';

  @override
  String get clipLoop => 'Loop';

  @override
  String get clipFreezeFrame => 'Freeze frame';

  @override
  String get clipTimeRemap => 'Time remap';

  @override
  String get clipShows => 'Shows';

  @override
  String get textAnimation => 'Text animation';

  @override
  String get addTextAnimation => 'Add text animation';

  @override
  String get textAnimator => 'Animator';

  @override
  String get animatorAmount => 'Amount';

  @override
  String get animatorTypewriter => 'Typewriter';

  @override
  String get animatorFadeUp => 'Fade up';

  @override
  String get animatorPopWords => 'Pop words';

  @override
  String get animatorWave => 'Wave';

  @override
  String get animatorScramble => 'Scramble';

  @override
  String get followLayer => 'Follow layer';

  @override
  String get none => 'None';

  @override
  String get motionShake => 'Shake';

  @override
  String get shakeTwist => 'Twist';

  @override
  String get shakeSettle => 'Settle (s)';

  @override
  String get followPath => 'Follow path';

  @override
  String get followOrient => 'Turn with the path';

  @override
  String get followAlong => 'Along';

  @override
  String get morphInto => 'Morph into';

  @override
  String get morph => 'Morph';

  @override
  String get blendNormal => 'Normal';

  @override
  String get blendDarken => 'Darken';

  @override
  String get blendMultiply => 'Multiply';

  @override
  String get blendColorBurn => 'Color burn';

  @override
  String get blendLinearBurn => 'Linear burn';

  @override
  String get blendDarkerColor => 'Darker color';

  @override
  String get blendLighten => 'Lighten';

  @override
  String get blendScreen => 'Screen';

  @override
  String get blendColorDodge => 'Color dodge';

  @override
  String get blendLinearDodge => 'Linear dodge';

  @override
  String get blendLighterColor => 'Lighter color';

  @override
  String get blendOverlay => 'Overlay';

  @override
  String get blendSoftLight => 'Soft light';

  @override
  String get blendHardLight => 'Hard light';

  @override
  String get blendVividLight => 'Vivid light';

  @override
  String get blendLinearLight => 'Linear light';

  @override
  String get blendPinLight => 'Pin light';

  @override
  String get blendHardMix => 'Hard mix';

  @override
  String get blendDifference => 'Difference';

  @override
  String get blendExclusion => 'Exclusion';

  @override
  String get blendSubtract => 'Subtract';

  @override
  String get blendDivide => 'Divide';

  @override
  String get blendHue => 'Hue';

  @override
  String get blendSaturation => 'Saturation';

  @override
  String get blendColor => 'Color';

  @override
  String get blendLuminosity => 'Luminosity';

  @override
  String get blendMask => 'Mask';

  @override
  String get blendCutout => 'Cutout';

  @override
  String get blendIntersect => 'Intersect';

  @override
  String get fxBlend => 'Blend';

  @override
  String get fxClipToBelow => 'Clip to layer below';

  @override
  String fxEffectsCount(int n) {
    return 'EFFECTS · $n';
  }

  @override
  String get fxAddEffect => 'Add effect';

  @override
  String get fxTurnOff => 'Turn off';

  @override
  String get fxTurnOn => 'Turn on';

  @override
  String get fxMoveUp => 'Move up';

  @override
  String get fxMoveDown => 'Move down';

  @override
  String get fxFold => 'Fold';

  @override
  String get fxShowSettings => 'Show settings';

  @override
  String get addExpression => 'Add expression';

  @override
  String get editExpression => 'Edit expression';

  @override
  String get addKeyframe => 'Add keyframe';

  @override
  String get removeKeyframe => 'Remove keyframe';

  @override
  String get fxChooseCube => 'Choose .cube file';

  @override
  String get fxReplaceCube => 'Replace .cube file';

  @override
  String fxSearchEffects(int n) {
    return 'Search $n effects';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\npreviewing live';
  }

  @override
  String exprTitle(String label) {
    return 'Expression · $label';
  }

  @override
  String get exprWiggle => 'Wiggle';

  @override
  String get exprShake => 'Shake';

  @override
  String get exprLoop => 'Loop';

  @override
  String get exprPingPong => 'Ping-pong';

  @override
  String get exprSpin => 'Spin';

  @override
  String get exprPulse => 'Pulse';

  @override
  String get exprClamp => 'Clamp';

  @override
  String get exprApply => 'Apply';

  @override
  String get fontsTitle => 'Fonts';

  @override
  String get importFontFile => 'Import a font file';

  @override
  String get searchFonts => 'Search fonts';

  @override
  String get fontsOnDevice => 'On this device';

  @override
  String get fontBuiltIn => 'Built in';

  @override
  String get fontImported => 'Imported';

  @override
  String fontDownloadFailed(String family, String error) {
    return 'Could not download $family: $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return 'Could not import $name: $error';
  }

  @override
  String get shapesTitle => 'Shapes';

  @override
  String get shapeFilled => 'Filled';

  @override
  String get shapeRectangle => 'Rectangle';

  @override
  String get shapeRounded => 'Rounded';

  @override
  String get shapeEllipse => 'Ellipse';

  @override
  String get pickFromCanvas => 'Pick from the canvas';

  @override
  String get coloursInProject => 'In this project';

  @override
  String get coloursSaved => 'Saved';

  @override
  String get saveColour => 'Save colour';

  @override
  String get resetValue => 'Reset';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n s';
  }

  @override
  String get widthByHeight => 'W × H';

  @override
  String get widthShort => 'W';

  @override
  String get heightShort => 'H';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'fps';

  @override
  String get gifAsStill => 'GIFs come in as a still image: the first frame';

  @override
  String get renameLayer => 'Rename layer';

  @override
  String get layerShow => 'Show layer';

  @override
  String get layerHide => 'Hide layer';

  @override
  String get layerReorder => 'Drag to reorder';

  @override
  String get layersNewOnTop => 'New layers appear on top';

  @override
  String get previousKeyframe => 'Previous keyframe';

  @override
  String get nextKeyframe => 'Next keyframe';

  @override
  String get loopOn => 'Loop on';

  @override
  String get loopOff => 'Loop off';

  @override
  String get more => 'More';

  @override
  String get toolTransform => 'Transform';

  @override
  String get toolFill => 'Colour';

  @override
  String get toolOutline => 'Outline';

  @override
  String get toolBlend => 'Blend';

  @override
  String get toolLayer => 'Layer';

  @override
  String get bringForward => 'Bring forward';

  @override
  String get sendBackward => 'Send backward';

  @override
  String get bringToFront => 'Bring to front';

  @override
  String get sendToBack => 'Send to back';

  @override
  String get layerVisible => 'Show';

  @override
  String get fullScreen => 'Full screen';

  @override
  String get exitFullScreen => 'Exit full screen';

  @override
  String get trMove => 'Move';

  @override
  String get trRotate => 'Rotate';

  @override
  String get trSkew => 'Skew';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'Sliders';

  @override
  String get trMovePad => 'Move pad: drag to move the layer';

  @override
  String get trMoveHint => 'Drag to move · 2 fingers = fine';

  @override
  String get trSnap => 'Snap';

  @override
  String get trSnap15 => 'Snap 15°';

  @override
  String get trReset => 'Reset';

  @override
  String get trFlat => 'Flat';

  @override
  String get trFit => 'Fit';

  @override
  String get trFill => 'Fill';

  @override
  String get trFlip => 'Flip';

  @override
  String get trLink => 'Keep width and height linked';

  @override
  String get trSkewX => 'Skew X';

  @override
  String get trSkewY => 'Skew Y';

  @override
  String get trTiltPad => 'Tilt pad: drag to tilt the layer in 3D';

  @override
  String get trTiltHint => '↔ Tilt Y · ↕ Tilt X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns turns',
      one: '1 turn',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'Ease';

  @override
  String easeInto(int index, int count) {
    return 'Into keyframe $index of $count';
  }

  @override
  String get easeNeedsTwo =>
      'Add a second keyframe to shape how the value travels between them.';

  @override
  String get easePlaySegment => 'Play this segment';

  @override
  String get easeApplyAll => 'Apply to all keyframes';

  @override
  String get easeCopy => 'Copy easing';

  @override
  String get easePaste => 'Paste easing';

  @override
  String get easeMirror => 'Mirror';

  @override
  String get easeCurve => 'Curve';

  @override
  String get easeSpring => 'Spring';

  @override
  String get easeSteps => 'Steps';

  @override
  String get easeHold => 'Hold';

  @override
  String get easeBounce => 'Bounce';

  @override
  String get easeElastic => 'Elastic';

  @override
  String get easeSwing => 'Swing';

  @override
  String get easeWiggle => 'Wiggle';

  @override
  String get easeLinear => 'Linear';

  @override
  String get easeIn => 'Ease in';

  @override
  String get easeOut => 'Ease out';

  @override
  String get easeInOut => 'Ease in-out';

  @override
  String get easeGraph => 'Easing curve: drag the handles to reshape it';

  @override
  String get easeBounces => 'Bounces';

  @override
  String get easeBounciness => 'Bounciness';

  @override
  String get easeOscillations => 'Oscillations';

  @override
  String get easeDecay => 'Decay';

  @override
  String get easeAmplitude => 'Amplitude';

  @override
  String get easeCycles => 'Cycles';

  @override
  String get easeSharpness => 'Sharpness';

  @override
  String get easeFrequency => 'Frequency';

  @override
  String get easeMagnitude => 'Strength';

  @override
  String get easeSeed => 'Seed';

  @override
  String get easeStepCount => 'Steps';

  @override
  String get easeSmoothing => 'Smoothing';

  @override
  String get psTitle => 'Project settings';

  @override
  String get psApply => 'Apply';

  @override
  String get psReframe => 'When the frame changes, layers';

  @override
  String get psKeep => 'Keep size';

  @override
  String get psSwap => 'Swap width and height';

  @override
  String psSummary(String length, int layers, String time) {
    return 'Length $length · $layers layers · edited for $time';
  }

  @override
  String psHours(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String psMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get timelineFit => 'Fit';

  @override
  String get splitHere => 'Split here';

  @override
  String get alignTop => 'Top';

  @override
  String get alignMiddle => 'Middle';

  @override
  String get alignBottom => 'Bottom';

  @override
  String get alignToCanvas => 'To canvas';

  @override
  String get alignToSelection => 'To selection';

  @override
  String get distribute => 'Distribute';

  @override
  String get distributeVertically => 'Distribute vertically';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get copyLayers => 'Copy layers';

  @override
  String get lineUp => 'Line up in time';

  @override
  String get selectLayers => 'Select layers…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count layers',
      one: '1 layer',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'with keyframes';

  @override
  String get pasteLayers => 'Paste layers';

  @override
  String get atThePlayhead => 'at the playhead';

  @override
  String get copyStyle => 'Copy style';

  @override
  String get pasteStyle => 'Paste style';

  @override
  String get pasteStyleHint => 'fill, outline, shadow';

  @override
  String get saveAsElement => 'Save as element';

  @override
  String get saveAsElementHint => 'reuse in any project';

  @override
  String savedAsElement(String name) {
    return 'Saved “$name” to your elements';
  }

  @override
  String get layersMenu => 'Layers menu';

  @override
  String get canvasTools => 'Canvas zoom and guides';

  @override
  String get canvasGrid => 'Grid';

  @override
  String get canvasSafeAreas => 'Safe areas';

  @override
  String get timelineShowNames => 'Show layer names';

  @override
  String get timelineHideNames => 'Hide layer names';

  @override
  String get cutBefore => 'Cut before';

  @override
  String get cutAfter => 'Cut after';

  @override
  String get cutBeforeHint => 'Delete the part before the playhead';

  @override
  String get cutAfterHint => 'Delete the part after the playhead';

  @override
  String get splitThis => 'Split this clip';

  @override
  String get splitEveryLayer => 'Split every layer here';

  @override
  String get splitDone => 'Split in 2';

  @override
  String splitDoneMany(int count) {
    return 'Split $count clips';
  }

  @override
  String get splitOffClip => 'The playhead isn\'t on this clip.';

  @override
  String get goToClip => 'Go to clip';

  @override
  String get inTime => 'In time';

  @override
  String get alignStarts => 'Line up starts';

  @override
  String get alignEnds => 'Line up ends';

  @override
  String get splitAllHere => 'Split all here';

  @override
  String get tipsTitle => 'How the timeline moves';

  @override
  String get tipsCard => 'New: an easier timeline';

  @override
  String get tipsShow => 'See how';

  @override
  String get gotIt => 'Got it';

  @override
  String get timelineTips => 'Timeline tips';

  @override
  String get tipTap => 'Tap a clip';

  @override
  String get tipTapBody =>
      'Pick it: orange handles, scissors and the quick bar appear.';

  @override
  String get tipSlide => 'Slide a picked clip';

  @override
  String get tipSlideBody =>
      'Move it in time; slide up or down to put it on another row.';

  @override
  String get tipScroll => 'Slide anywhere else';

  @override
  String get tipScrollBody =>
      'Scroll the timeline. A clip that is not picked never moves by accident.';

  @override
  String get tipHold => 'Long-press and slide';

  @override
  String get tipHoldBody => 'Pick any clip and move it in one go.';

  @override
  String get tipSelect => 'Long-press and let go';

  @override
  String get tipSelectBody =>
      'Select mode: tick more clips, then move, cut or line them up together.';

  @override
  String get tipTrim => 'Drag an orange handle';

  @override
  String get tipTrimBody =>
      'Trim the clip; it shows the time and snaps to the playhead and other clips.';

  @override
  String get tipPinch => 'Pinch';

  @override
  String get tipPinchBody =>
      'Zoom the timeline in or out. Fit shows the whole project.';

  @override
  String get tipRow => 'Hold a row and slide';

  @override
  String get tipRowBody =>
      'Hold an empty part of a row, its icon or the ≡ grip, then slide the whole layer up or down.';

  @override
  String get tipSplit => 'Tap the scissors';

  @override
  String get tipSplitBody =>
      'Split the picked clip at the playhead. Both halves stay on the row.';

  @override
  String get layerMoved => 'Layer moved';

  @override
  String get shapeGroupRecent => 'Recent';

  @override
  String get shapeGroupBasic => 'Basic';

  @override
  String get shapeGroupArrows => 'Lines & arrows';

  @override
  String get shapeGroupCallouts => 'Callouts';

  @override
  String get shapeGroupSymbols => 'Symbols';

  @override
  String get shapeGroupNature => 'Nature';

  @override
  String get shapeGroupObjects => 'Objects';

  @override
  String get shapeGroupPeople => 'People & hands';

  @override
  String get shapeGroupDecor => 'Badges & decor';

  @override
  String get shapeSearchHint => 'Search shapes: heart, arrow, badge…';

  @override
  String get shapeNoResults => 'No shapes match. Try another word.';

  @override
  String shapeHandle(String param) {
    return 'Reshape: drag to change $param';
  }

  @override
  String get changeShape => 'Change shape';

  @override
  String get toolShape => 'Shape';

  @override
  String get fxLookGlowUp => 'Glow Up';

  @override
  String get fxLookGlitchWorld => 'Glitch World';

  @override
  String get fxLookRetroWave => 'Retro Wave';

  @override
  String get fxLookMovieLooks => 'Movie Looks';

  @override
  String get fxLookFireSmoke => 'Fire & Smoke';

  @override
  String get fxLookGalaxyStars => 'Galaxy & Stars';

  @override
  String get fxLookLensFlares => 'Lens Flares';

  @override
  String get fxLookKaleidoscope => 'Kaleidoscope';

  @override
  String get fxLookNorthernLights => 'Northern Lights';

  @override
  String get fxLookWaterRipples => 'Water Ripples';

  @override
  String get fxLookLiquidFlow => 'Liquid Flow';

  @override
  String get fxLookHeatVision => 'Heat Vision';

  @override
  String get fxLookMirrorSplit => 'Mirror Split';

  @override
  String get fxLookPixelKingdom => 'Pixel Kingdom';

  @override
  String get fxLookComicDots => 'Comic Dots';

  @override
  String get fxLookStainedGlass => 'Stained Glass';

  @override
  String get fxLookGodRays => 'God Rays';

  @override
  String get fxLookSpeedBlur => 'Speed Blur';

  @override
  String get fxLookPrismLight => 'Prism Light';

  @override
  String get fxLookGlitterShine => 'Glitter Shine';

  @override
  String get fxGroupBlur => 'Blur';

  @override
  String get fxGroupColor => 'Colour';

  @override
  String get fxGroupDistort => 'Distort';

  @override
  String get fxGroupGenerate => 'Generate';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'Drawing & edges';

  @override
  String get fxGroupStylize => 'Stylize & light';

  @override
  String get fxGroupTransform => 'Move & shake';

  @override
  String get fxGroupMatte => 'Matte & opacity';

  @override
  String get fxGroupText => 'Text';

  @override
  String get fxGroupRepeat => 'Repeat';

  @override
  String get fxGroupTime => 'Time';

  @override
  String get fxGroupTransition => 'Transition';

  @override
  String get fxGroupOther => 'More';

  @override
  String get fxTabLooks => 'Looks';

  @override
  String get fxTabCategories => 'Categories';

  @override
  String get fxTabFavourites => 'Favourites';

  @override
  String get fxTabRecent => 'Recent';

  @override
  String get fxPopular => 'Popular';

  @override
  String get fxLooksHint => 'Looks · tap to open';

  @override
  String get fxHeavy => 'Heavy';

  @override
  String get fxFilterText => 'Works on text';

  @override
  String get fxFilterLight => 'Light only';

  @override
  String get fxNoFavourites => 'Tap ★ on an effect to keep it here.';

  @override
  String get fxNoRecent => 'Effects you add show up here.';

  @override
  String get fxFavourite => 'Favourite';

  @override
  String fxResults(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String fxAlsoMatching(String words) {
    return 'also matching $words';
  }

  @override
  String get fxEssentials => 'Essentials';

  @override
  String fxAllSettings(int n) {
    return 'All settings · $n';
  }

  @override
  String get fxSolo => 'Solo (only this)';

  @override
  String get fxCopyEffect => 'Copy effect';

  @override
  String get fxResetSettings => 'Reset settings';

  @override
  String get fxPasteEffects => 'Paste effects';
}
