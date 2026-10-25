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
  String get navHome => 'Start';

  @override
  String get navProjects => 'Projekte';

  @override
  String get navTemplates => 'Vorlagen';

  @override
  String get comingSoon => 'Kommt mit diesem Update';

  @override
  String get quickStart => 'Schnellstart';

  @override
  String get recent => 'Zuletzt';

  @override
  String get viewAll => 'Alle ansehen';

  @override
  String get recentEmpty => 'Hier erscheinen deine Projekte';

  @override
  String get justNow => 'Gerade eben';

  @override
  String minutesAgo(int n) {
    return 'Vor $n Min.';
  }

  @override
  String hoursAgo(int n) {
    return 'Vor $n Std.';
  }

  @override
  String get yesterday => 'Gestern';

  @override
  String daysAgo(int n) {
    return 'Vor $n Tagen';
  }

  @override
  String fps(int n) {
    return '$n fps';
  }

  @override
  String get search => 'Suchen';

  @override
  String get importProject => 'Projektdatei importieren';

  @override
  String get rename => 'Umbenennen';

  @override
  String get open => 'Öffnen';

  @override
  String get renameTitle => 'Projekt umbenennen';

  @override
  String get name => 'Name';

  @override
  String get save => 'Speichern';

  @override
  String get today => 'Heute';

  @override
  String get thisWeek => 'Diese Woche';

  @override
  String get earlier => 'Früher';

  @override
  String get groups => 'Gruppen';

  @override
  String get elements => 'Elemente';

  @override
  String get sortRecent => 'Zuletzt';

  @override
  String get sortName => 'Name';

  @override
  String get sortLength => 'Länge';

  @override
  String sortBy(String order) {
    return 'Sortierung: $order';
  }

  @override
  String get importShort => 'Importieren';

  @override
  String get searchProjects => 'Projekte und Gruppen suchen';

  @override
  String get noGroups => 'Noch keine Gruppen';

  @override
  String get noGroupsHint =>
      'Gruppiere Projekte, um Kunden, Serien oder Schularbeiten zusammenzuhalten.';

  @override
  String get noElements => 'Noch keine Elemente';

  @override
  String get noElementsHint =>
      'Elemente sind wiederverwendbare Bausteine – ein Logo-Sting, eine Bauchbinde –, die du in Projekte einfügst.';

  @override
  String get newGroup => 'Neue Gruppe';

  @override
  String projectsInGroup(int n) {
    return '$n Projekte';
  }

  @override
  String get newInGroup => 'Neu in Gruppe';

  @override
  String get moveToGroup => 'In Gruppe verschieben';

  @override
  String get noGroup => 'Keine Gruppe';

  @override
  String get renameGroup => 'Gruppe umbenennen';

  @override
  String get deleteGroup => 'Gruppe löschen';

  @override
  String deleteGroupTitle(String name) {
    return 'Gruppe „$name“ löschen?';
  }

  @override
  String get deleteGroupBody =>
      'Die Projekte bleiben erhalten, sie verlassen nur die Gruppe.';

  @override
  String get groupName => 'Gruppenname';

  @override
  String get all => 'Alle';

  @override
  String get searchHint =>
      'Durchsucht Titel, Gruppennamen und Formate wie 9:16.';

  @override
  String noMatches(String query) {
    return 'Keine Treffer für „$query“';
  }

  @override
  String get newElement => 'Neues Element';

  @override
  String get templatesHint =>
      'Starte mit einem fertigen Projekt und mach es zu deinem.';

  @override
  String get modeProject => 'Projekt';

  @override
  String get modeElement => 'Element';

  @override
  String get frame => 'Format';

  @override
  String get resolution => 'Auflösung';

  @override
  String get background => 'Hintergrund';

  @override
  String get saveToGroup => 'In Gruppe speichern';

  @override
  String get createProjectButton => 'Projekt erstellen';

  @override
  String get createElementButton => 'Element erstellen';

  @override
  String get frameStory => 'Story';

  @override
  String get frameVideo => 'Video';

  @override
  String get frameFeed => 'Feed';

  @override
  String get frameSquare => 'Quadrat';

  @override
  String get frameClassic => 'Klassisch';

  @override
  String get frameCinema => 'Kino';

  @override
  String get frameCustom => 'Benutzerdefiniert';

  @override
  String untitledOn(String date) {
    return 'Unbenannt · $date';
  }

  @override
  String elementN(int n) {
    return 'Element $n';
  }

  @override
  String get elementWhere =>
      'Gespeichert unter Projekte → Elemente und im Editor unter Hinzufügen → Meine Elemente. Startet mit 5 s.';

  @override
  String ratioLocked(String ratio) {
    return 'Seitenverhältnis fixiert · $ratio';
  }

  @override
  String get ratioFree => 'Freies Seitenverhältnis';

  @override
  String evenMax(int max) {
    return 'Gerade Zahlen · max. $max';
  }

  @override
  String get colorBlack => 'Schwarz';

  @override
  String get colorWhite => 'Weiß';

  @override
  String get colorGrey => 'Grau';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorTransparent => 'Transparent';

  @override
  String get colorCustom => 'Eigene Farbe';

  @override
  String customSize(int width, int height) {
    return 'Benutzerdefiniert · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'Seitenverhältnis fixieren';

  @override
  String get swapOrientation => 'Hoch- und Querformat tauschen';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (neu)';
  }

  @override
  String get width => 'Breite';

  @override
  String get height => 'Höhe';

  @override
  String get add => 'Hinzufügen';

  @override
  String get swipeForMore => 'wischen für mehr →';

  @override
  String get addMedia => 'Medien';

  @override
  String get addText => 'Text';

  @override
  String get addShape => 'Form';

  @override
  String get addAudio => 'Audio';

  @override
  String get addDraw => 'Zeichnen';

  @override
  String get addPen => 'Zeichenstift';

  @override
  String get addElements => 'Elemente';

  @override
  String get addCamera => 'Kamera';

  @override
  String get addNull => 'Null-Objekt';

  @override
  String get addAdjustment => 'Einstellungsebene';

  @override
  String get split => 'Teilen';

  @override
  String get group => 'Gruppieren';

  @override
  String get ungroup => 'Gruppierung aufheben';

  @override
  String get points => 'Punkte';

  @override
  String get deselect => 'Auswahl aufheben';

  @override
  String layersSelected(int n) {
    return '$n Ebenen';
  }

  @override
  String get propTransform => 'Transformieren & 3D';

  @override
  String get propFill => 'Füllung & Farbe';

  @override
  String get propOutline => 'Kontur & Schatten';

  @override
  String get propText => 'Text';

  @override
  String get propSpeed => 'Tempo & Lautstärke';

  @override
  String get propVolume => 'Lautstärke';

  @override
  String get propCamera => 'Kamera';

  @override
  String get propBlend => 'Mischen & Maske';

  @override
  String get propMotion => 'Bewegung';

  @override
  String get propEffects => 'Effekte';

  @override
  String get autoKey => 'Auto-Key';

  @override
  String get noElementsToInsert =>
      'Noch keine Elemente. Erstelle eines über Neues Projekt → Element.';

  @override
  String get done => 'Fertig';

  @override
  String get penMode => 'Zeichenstift';

  @override
  String get penEditMode => 'Zeichenstift · Punkte bearbeiten';

  @override
  String get drawMode => 'Zeichnen';

  @override
  String get penHint =>
      'Tippe, um Punkte zu setzen, ziehe für Kurven, tippe auf den ersten Punkt zum Schließen.';

  @override
  String get penEditHint => 'Ziehe Punkte und Griffe.';

  @override
  String get undoPoint => 'Letzten Punkt entfernen';

  @override
  String get precisionPad =>
      'Hier wischen, um den letzten Punkt fein zu verschieben';

  @override
  String get brushSize => 'Größe';

  @override
  String get brushPen => 'Stift';

  @override
  String get brushBrush => 'Pinsel';

  @override
  String get brushMarker => 'Marker';

  @override
  String get brushEraser => 'Radierer';

  @override
  String get textMode => 'Text';

  @override
  String get defaultFont => 'Standard';

  @override
  String get textSize => 'Größe';

  @override
  String get textColour => 'Textfarbe';

  @override
  String get alignment => 'Ausrichtung';

  @override
  String get photosVideos => 'Fotos & Videos';

  @override
  String get photosVideosHint => 'Deine Galerie, ohne zusätzliche Berechtigung';

  @override
  String get filesSource => 'Dateien';

  @override
  String get filesHint => 'ProRes, GIF, PNG-Sequenzen und Ordner anderer Apps';

  @override
  String get mediaNote =>
      'Neue Medien landen auf einer eigenen Spur an der Abspielposition.';

  @override
  String get myElements => 'Meine Elemente';

  @override
  String get newElementHint => 'Erstelle eines über Neues Projekt → Element.';

  @override
  String get kindFrame => 'Einzelbild';

  @override
  String get kindPackage => 'Paket';

  @override
  String get advanced => 'Erweitert';

  @override
  String get container => 'Container';

  @override
  String get encoder => 'Encoder';

  @override
  String get encoderAuto => 'Automatisch';

  @override
  String get encoderHardware => 'Hardware';

  @override
  String get encoderSoftware => 'Software';

  @override
  String get needsWebm => 'Erfordert WebM · VP9';

  @override
  String get notOnThisPhone => 'Auf diesem Telefon nicht verfügbar';

  @override
  String aboutSize(String size) {
    return '≈ $size';
  }

  @override
  String aboutTime(String time) {
    return '≈ $time Exportdauer';
  }

  @override
  String freeSpace(String size) {
    return '$size frei';
  }

  @override
  String get presets => 'Voreinstellungen';

  @override
  String get lastUsed => 'Zuletzt verwendet';

  @override
  String get saveCurrent => 'Aktuelle speichern';

  @override
  String get presetName => 'Name der Voreinstellung';

  @override
  String exportKind(String kind) {
    return '$kind exportieren';
  }

  @override
  String get exporting => 'Export läuft';

  @override
  String get frames => 'Bilder';

  @override
  String get speed => 'Tempo';

  @override
  String get timeLeft => 'übrig';

  @override
  String get soFar => 'bisher';

  @override
  String get stageRender => 'Rendern';

  @override
  String get stageEncode => 'Kodieren';

  @override
  String get stageAudio => 'Audio';

  @override
  String get stagePackage => 'Verpacken';

  @override
  String get stageVerify => 'Prüfen';

  @override
  String get leaveHint =>
      'Du kannst motionZ verlassen – es läuft weiter und meldet sich, wenn es fertig ist.';

  @override
  String get holdToCancel => 'Zum Abbrechen gedrückt halten';

  @override
  String get turbo => 'Turbo';

  @override
  String get turboHint =>
      'Blendet die Live-Vorschau aus für den schnellsten Export';

  @override
  String get doneTitle => 'Fertig';

  @override
  String exportedIn(String time) {
    return 'In $time exportiert';
  }

  @override
  String get exportAgainAs => 'Erneut exportieren als';

  @override
  String get backToEditor => 'Zurück zum Editor';

  @override
  String failedAt(int percent) {
    return 'Bei $percent % angehalten';
  }

  @override
  String get projectSafe => 'Dein Projekt ist sicher – nichts wurde verändert.';

  @override
  String get fixSoftware => 'Software-Encoder versuchen';

  @override
  String get fixSoftwareHint =>
      'Langsamer, funktioniert aber auf jedem Telefon';

  @override
  String get fixLower => 'Auf 1080p reduzieren';

  @override
  String get fixLowerHint => 'Gleicher Codec, weniger Pixel';

  @override
  String get fixH264 => 'Zu H.264 wechseln';

  @override
  String get fixH264Hint => 'Der kompatibelste Codec';

  @override
  String get fixFreeSpace => 'Speicher freigeben';

  @override
  String get fixFreeSpaceHint =>
      'Leere die Caches in den Einstellungen und versuche es erneut';

  @override
  String get fixTryAgain => 'Erneut versuchen';

  @override
  String get fixTryAgainHint => 'Gleiche Einstellungen';

  @override
  String get whyFailed => 'Warum es angehalten hat';

  @override
  String get tryThese => 'Probiere eine dieser Lösungen';

  @override
  String get defaultFormat => 'Standardformat';

  @override
  String get saveDefault => 'Als Standard speichern';

  @override
  String get yourStudio => 'Dein Studio';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects Projekte · $elements Elemente';
  }

  @override
  String get appearance => 'Darstellung';

  @override
  String get themeSystem => 'System';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeLight => 'Hell';

  @override
  String get keepEditorDark => 'Editor immer dunkel';

  @override
  String get keepEditorDarkHint =>
      'Farben auf der Leinwand wirken auf Dunkel am echtesten';

  @override
  String get reduceMotion => 'Bewegung reduzieren';

  @override
  String get reduceMotionHint => 'Weniger Federeffekte, kein Parallax';

  @override
  String get editorSection => 'Editor';

  @override
  String get newProjects => 'Neue Projekte';

  @override
  String get rememberLastUsed => 'Mit dem zuletzt genutzten Format starten';

  @override
  String get rememberLastUsedHint => 'Sonst das Standardformat unten';

  @override
  String get clearAll => 'Alle leeren';

  @override
  String storageUsed(String size) {
    return '$size Caches';
  }

  @override
  String get help => 'Hilfe';

  @override
  String get sendFeedback => 'Feedback senden';

  @override
  String get sendFeedbackHint => 'Ideen, Fehler, alles';

  @override
  String get privacyTerms => 'Datenschutz & Bedingungen';

  @override
  String get privacyTermsHint =>
      'Kurz gesagt: Deine Projekte verlassen nie dein Telefon';

  @override
  String get privacy => 'Datenschutz';

  @override
  String get terms => 'Bedingungen';

  @override
  String get draft => 'ENTWURF';

  @override
  String get followUs => 'Folge uns';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get replayIntro => 'Intro erneut abspielen';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackKind => 'Worum geht es?';

  @override
  String get feedbackIdea => 'Idee';

  @override
  String get feedbackBug => 'Fehler';

  @override
  String get feedbackOther => 'Sonstiges';

  @override
  String get feedbackHint =>
      'Erzähl uns, was passiert ist oder was du dir wünschst…';

  @override
  String get includeDiagnostics => 'Gerätedetails anhängen';

  @override
  String get includeDiagnosticsHint =>
      'Android-Version, GPU und Speicher – keine Projekte oder Medien';

  @override
  String get send => 'Senden';

  @override
  String get noEmailApp => 'Keine E-Mail-App gefunden';

  @override
  String get privacySummary =>
      'motionZ funktioniert offline. Kein Konto, keine Werbung, kein Tracking. Deine Projekte, Medien und Exporte bleiben auf diesem Gerät, außer du teilst sie.';

  @override
  String get introTitle => 'Motion, gemacht auf deinem Telefon';

  @override
  String get introBody =>
      'Keyframes, Effekte, Text und 4K-Export – ein ganzes Motion-Studio in deiner Tasche. Schieb die Werkzeuge herum.';

  @override
  String get introStart => 'Loslegen';

  @override
  String get introSkip => 'Überspringen';

  @override
  String get toolKeyframes => 'Keyframes';

  @override
  String get toolEffects => 'Effekte';

  @override
  String get toolMasks => 'Masken';

  @override
  String get toolExport4k => '4K-Export';

  @override
  String get toolCurves => 'Kurven';

  @override
  String get toolScripting => 'Skripte';

  @override
  String get interfaceScale => 'Oberflächengröße';

  @override
  String get interfaceScaleHint =>
      'Alles größer oder kleiner machen. Zum Übernehmen loslassen.';

  @override
  String get interfaceScaleReset => 'Zurücksetzen';

  @override
  String get yourTemplates => 'Deine Vorlagen';

  @override
  String get yourTemplatesHint =>
      'Projekte, die du importiert oder gespeichert hast. Tippe auf eines, um daraus ein neues Projekt zu starten.';

  @override
  String get noTemplates => 'Noch keine Vorlagen';

  @override
  String get noTemplatesHint =>
      'Importiere eine .mzp-Datei, die jemand mit dir geteilt hat, oder speichere eines deiner Projekte über sein •••-Menü als Vorlage.';

  @override
  String get importMzp => '.mzp importieren';

  @override
  String get importMzpHint => 'Nur motionZ-Dateien';

  @override
  String get uploadXml => 'XML-Datei hochladen';

  @override
  String get uploadXmlHint => 'Wird zu .mzp umgewandelt';

  @override
  String get comingSoonBadge => 'BALD';

  @override
  String get xmlComingSoon => 'XML-Import kommt bald';

  @override
  String get templatesAll => 'Alle';

  @override
  String get templatesImported => 'Importiert';

  @override
  String get templatesSaved => 'Gespeichert';

  @override
  String get recentlyAdded => 'Zuletzt hinzugefügt';

  @override
  String templateImportedWhen(String when) {
    return 'Importiert · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'Gespeichert · aus $title';
  }

  @override
  String templateSavedWhen(String when) {
    return 'Gespeichert · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name zu deinen Vorlagen hinzugefügt';
  }

  @override
  String get useTemplate => 'Verwenden';

  @override
  String get notMzpTitle => 'Keine motionZ-Datei';

  @override
  String notMzpBody(String name) {
    return '„$name“ ist kein .mzp-Paket und kann daher nicht importiert werden. Hier funktionieren nur .mzp-Dateien, die aus motionZ exportiert wurden.';
  }

  @override
  String get chooseAnother => 'Andere wählen';

  @override
  String get newProjectFromTemplate => 'Neues Projekt daraus starten';

  @override
  String get shareMzp => '.mzp-Datei teilen';

  @override
  String get removeFromLibrary => 'Aus der Bibliothek entfernen';

  @override
  String get removeFromLibraryHint =>
      'Projekte, die du daraus gemacht hast, bleiben, wie sie sind';

  @override
  String removeTemplateTitle(String name) {
    return '„$name“ aus deinen Vorlagen entfernen?';
  }

  @override
  String get remove => 'Entfernen';

  @override
  String get saveAsTemplate => 'Als Vorlage speichern';

  @override
  String savedAsTemplate(String name) {
    return '$name in deinen Vorlagen gespeichert';
  }

  @override
  String get starters => 'Zum Start';

  @override
  String get searchTemplates => 'Vorlagen suchen';

  @override
  String get viewTemplates => 'Ansehen';

  @override
  String get templatesTabEmptyHint =>
      'Oder speichere eines deiner Projekte als Vorlage';

  @override
  String get templateTag => 'Vorlage';

  @override
  String editFailed(String reason) {
    return 'Das ging nicht: $reason';
  }

  @override
  String get libraryLoadFailed => 'Deine Projekte konnten nicht geladen werden';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String studioTemplates(int count) {
    return '$count Vorlagen';
  }

  @override
  String get templatesFilterEmpty => 'Hier noch keine';

  @override
  String get starterTitleCard => 'Titelkarte';

  @override
  String get starterStory => 'Story';

  @override
  String get starterCards => '3D-Karten';

  @override
  String get starterLowerThird => 'Bauchbinde';

  @override
  String copyOf(String title) {
    return '$title (Kopie)';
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
}
