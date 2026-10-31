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
  String get undo => 'Rückgängig';

  @override
  String undoNamed(String action) {
    return '$action rückgängig';
  }

  @override
  String get redo => 'Wiederholen';

  @override
  String get previousFrame => 'Vorheriges Bild';

  @override
  String get nextFrame => 'Nächstes Bild';

  @override
  String get play => 'Abspielen';

  @override
  String get pause => 'Pause';

  @override
  String get zoomIn => 'Vergrößern';

  @override
  String get zoomOut => 'Verkleinern';

  @override
  String get timelineAddMedia => 'Medien hinzufügen';

  @override
  String get timelineAddMusic => 'Musik hinzufügen';

  @override
  String get timelineLabel => 'Zeitleiste';

  @override
  String get timelineHint =>
      'Tippe auf einen Clip, um ihn auszuwählen, ziehe zum Scrubben';

  @override
  String get canvasLabel => 'Leinwand';

  @override
  String get canvasHint =>
      'Tippe auf eine Ebene, um sie auszuwählen, ziehe, um sie zu verschieben';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get rotateAndScale => 'Drehen und skalieren';

  @override
  String get showThisPage => 'Nur diese Seite';

  @override
  String get showEverySection => 'Alle Abschnitte';

  @override
  String get selectALayer => 'Wähle eine Ebene';

  @override
  String get scale => 'Skalierung';

  @override
  String get rotation => 'Drehung';

  @override
  String get opacity => 'Deckkraft';

  @override
  String get colour => 'Farbe';

  @override
  String get styleCorners => 'Ecken';

  @override
  String get styleFont => 'Schrift';

  @override
  String get styleRegular => 'Normal';

  @override
  String get styleBold => 'Fett';

  @override
  String get alignLeft => 'Links';

  @override
  String get alignCentre => 'Mitte';

  @override
  String get alignRight => 'Rechts';

  @override
  String get alignJustify => 'Blocksatz';

  @override
  String get styleSpacing => 'Laufweite';

  @override
  String get styleLines => 'Zeilenabstand';

  @override
  String get styleFill => 'Füllung';

  @override
  String get fillNone => 'Keine';

  @override
  String get fillSolid => 'Einfarbig';

  @override
  String get fillLinear => 'Linear';

  @override
  String get fillRadial => 'Radial';

  @override
  String get fillSweep => 'Konisch';

  @override
  String get gradientFrom => 'Von';

  @override
  String get gradientTo => 'Bis';

  @override
  String get styleOutline => 'Kontur';

  @override
  String get strokeInside => 'Innen';

  @override
  String get strokeCentre => 'Mittig';

  @override
  String get strokeOutside => 'Außen';

  @override
  String get styleDashed => 'Gestrichelt';

  @override
  String get trimFrom => 'Trimmen von';

  @override
  String get trimTo => 'Trimmen bis';

  @override
  String get styleShadow => 'Schatten';

  @override
  String get styleBlur => 'Weichzeichnen';

  @override
  String get styleDistance => 'Abstand';

  @override
  String get styleGlow => 'Leuchten';

  @override
  String get styleRadius => 'Radius';

  @override
  String get styleStrength => 'Stärke';

  @override
  String get styleBorder => 'Rahmen';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'Tiefe';

  @override
  String get composeTiltX => 'Neigung X';

  @override
  String get composeTiltY => 'Neigung Y';

  @override
  String get cameraPerspective => 'Perspektive';

  @override
  String get cameraFlat => 'Flach';

  @override
  String get cameraLens => 'Objektiv';

  @override
  String get cameraFog => 'Nebel';

  @override
  String get cameraFogFar => 'Nebel fern';

  @override
  String get cameraDepthOfField => 'Tiefenschärfe';

  @override
  String get cameraFocus => 'Fokus';

  @override
  String get retimeOff => 'Aus';

  @override
  String get retimeStretch => 'Dehnen';

  @override
  String get retimeFreezeEnd => 'Ende einfrieren';

  @override
  String get retimeLoop => 'Schleife';

  @override
  String get retimeLoopToFit => 'Schleife bis Ende';

  @override
  String get retimePlayOnce => 'Einmal';

  @override
  String get groupPassThrough => 'Durchreichen';

  @override
  String get groupIsolated => 'Isoliert';

  @override
  String get groupFixedSize => 'Feste Größe';

  @override
  String get groupFillClip => 'Clip füllen';

  @override
  String get groupShowBackground => 'Hintergrund zeigen';

  @override
  String get composeTiming => 'Timing';

  @override
  String get composeSpeed => 'Tempo';

  @override
  String get clipReverse => 'Rückwärts';

  @override
  String get clipLoop => 'Schleife';

  @override
  String get clipFreezeFrame => 'Standbild';

  @override
  String get clipTimeRemap => 'Zeitverzerrung';

  @override
  String get clipShows => 'Zeigt';

  @override
  String get textAnimation => 'Textanimation';

  @override
  String get addTextAnimation => 'Textanimation hinzufügen';

  @override
  String get textAnimator => 'Animator';

  @override
  String get animatorAmount => 'Anteil';

  @override
  String get animatorTypewriter => 'Schreibmaschine';

  @override
  String get animatorFadeUp => 'Einblenden von unten';

  @override
  String get animatorPopWords => 'Wörter poppen';

  @override
  String get animatorWave => 'Welle';

  @override
  String get animatorScramble => 'Durcheinander';

  @override
  String get followLayer => 'Ebene folgen';

  @override
  String get none => 'Keine';

  @override
  String get motionShake => 'Wackeln';

  @override
  String get shakeTwist => 'Drehung';

  @override
  String get shakeSettle => 'Ausklingen (s)';

  @override
  String get followPath => 'Pfad folgen';

  @override
  String get followOrient => 'Mit dem Pfad drehen';

  @override
  String get followAlong => 'Position';

  @override
  String get morphInto => 'Verwandeln in';

  @override
  String get morph => 'Verwandlung';

  @override
  String get blendNormal => 'Normal';

  @override
  String get blendDarken => 'Abdunkeln';

  @override
  String get blendMultiply => 'Multiplizieren';

  @override
  String get blendColorBurn => 'Farbig nachbelichten';

  @override
  String get blendLinearBurn => 'Linear nachbelichten';

  @override
  String get blendDarkerColor => 'Dunklere Farbe';

  @override
  String get blendLighten => 'Aufhellen';

  @override
  String get blendScreen => 'Negativ multiplizieren';

  @override
  String get blendColorDodge => 'Farbig abwedeln';

  @override
  String get blendLinearDodge => 'Linear abwedeln';

  @override
  String get blendLighterColor => 'Hellere Farbe';

  @override
  String get blendOverlay => 'Ineinanderkopieren';

  @override
  String get blendSoftLight => 'Weiches Licht';

  @override
  String get blendHardLight => 'Hartes Licht';

  @override
  String get blendVividLight => 'Strahlendes Licht';

  @override
  String get blendLinearLight => 'Lineares Licht';

  @override
  String get blendPinLight => 'Lichtpunkt';

  @override
  String get blendHardMix => 'Hart mischen';

  @override
  String get blendDifference => 'Differenz';

  @override
  String get blendExclusion => 'Ausschluss';

  @override
  String get blendSubtract => 'Subtrahieren';

  @override
  String get blendDivide => 'Dividieren';

  @override
  String get blendHue => 'Farbton';

  @override
  String get blendSaturation => 'Sättigung';

  @override
  String get blendColor => 'Farbe';

  @override
  String get blendLuminosity => 'Luminanz';

  @override
  String get blendMask => 'Maske';

  @override
  String get blendCutout => 'Ausschneiden';

  @override
  String get blendIntersect => 'Schnittmenge';

  @override
  String get fxBlend => 'Mischen';

  @override
  String get fxClipToBelow => 'Auf Ebene darunter beschneiden';

  @override
  String fxEffectsCount(int n) {
    return 'EFFEKTE · $n';
  }

  @override
  String get fxAddEffect => 'Effekt hinzufügen';

  @override
  String get fxTurnOff => 'Ausschalten';

  @override
  String get fxTurnOn => 'Einschalten';

  @override
  String get fxMoveUp => 'Nach oben';

  @override
  String get fxMoveDown => 'Nach unten';

  @override
  String get fxFold => 'Einklappen';

  @override
  String get fxShowSettings => 'Einstellungen zeigen';

  @override
  String get addExpression => 'Ausdruck hinzufügen';

  @override
  String get editExpression => 'Ausdruck bearbeiten';

  @override
  String get addKeyframe => 'Keyframe hinzufügen';

  @override
  String get removeKeyframe => 'Keyframe entfernen';

  @override
  String get fxChooseCube => '.cube-Datei wählen';

  @override
  String get fxReplaceCube => '.cube-Datei ersetzen';

  @override
  String fxSearchEffects(int n) {
    return '$n Effekte durchsuchen';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\nLive-Vorschau';
  }

  @override
  String exprTitle(String label) {
    return 'Ausdruck · $label';
  }

  @override
  String get exprWiggle => 'Wackeln';

  @override
  String get exprShake => 'Rütteln';

  @override
  String get exprLoop => 'Schleife';

  @override
  String get exprPingPong => 'Ping-Pong';

  @override
  String get exprSpin => 'Drehen';

  @override
  String get exprPulse => 'Pulsieren';

  @override
  String get exprClamp => 'Begrenzen';

  @override
  String get exprApply => 'Anwenden';

  @override
  String get fontsTitle => 'Schriften';

  @override
  String get importFontFile => 'Schriftdatei importieren';

  @override
  String get searchFonts => 'Schriften suchen';

  @override
  String get fontsOnDevice => 'Auf diesem Gerät';

  @override
  String get fontBuiltIn => 'Integriert';

  @override
  String get fontImported => 'Importiert';

  @override
  String fontDownloadFailed(String family, String error) {
    return '$family konnte nicht geladen werden: $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return '$name konnte nicht importiert werden: $error';
  }

  @override
  String get shapesTitle => 'Formen';

  @override
  String get shapeFilled => 'Gefüllt';

  @override
  String get shapeRectangle => 'Rechteck';

  @override
  String get shapeRounded => 'Abgerundet';

  @override
  String get shapeEllipse => 'Ellipse';

  @override
  String get pickFromCanvas => 'Von der Leinwand aufnehmen';

  @override
  String get coloursInProject => 'In diesem Projekt';

  @override
  String get coloursSaved => 'Gespeichert';

  @override
  String get saveColour => 'Farbe speichern';

  @override
  String get resetValue => 'Zurücksetzen';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n s';
  }

  @override
  String get widthByHeight => 'B × H';

  @override
  String get widthShort => 'B';

  @override
  String get heightShort => 'H';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'fps';

  @override
  String get gifAsStill =>
      'GIFs werden als Standbild importiert: das erste Bild';

  @override
  String get renameLayer => 'Ebene umbenennen';

  @override
  String get layerShow => 'Ebene einblenden';

  @override
  String get layerHide => 'Ebene ausblenden';

  @override
  String get layerReorder => 'Zum Umordnen ziehen';

  @override
  String get layersNewOnTop => 'Neue Ebenen erscheinen oben';

  @override
  String get previousKeyframe => 'Vorheriger Keyframe';

  @override
  String get nextKeyframe => 'Nächster Keyframe';

  @override
  String get loopOn => 'Schleife an';

  @override
  String get loopOff => 'Schleife aus';

  @override
  String get more => 'Mehr';

  @override
  String get toolTransform => 'Transform';

  @override
  String get toolFill => 'Farbe';

  @override
  String get toolOutline => 'Kontur';

  @override
  String get toolBlend => 'Mischen';

  @override
  String get toolLayer => 'Ebene';

  @override
  String get bringForward => 'Nach vorne';

  @override
  String get sendBackward => 'Nach hinten';

  @override
  String get bringToFront => 'In den Vordergrund';

  @override
  String get sendToBack => 'In den Hintergrund';

  @override
  String get layerVisible => 'Anzeigen';

  @override
  String get fullScreen => 'Vollbild';

  @override
  String get exitFullScreen => 'Vollbild beenden';

  @override
  String get trMove => 'Bewegen';

  @override
  String get trRotate => 'Drehen';

  @override
  String get trSkew => 'Neigen';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'Regler';

  @override
  String get trMovePad => 'Bewegungsfeld: ziehen, um die Ebene zu bewegen';

  @override
  String get trMoveHint => 'Ziehen zum Bewegen · 2 Finger = fein';

  @override
  String get trSnap => 'Einrasten';

  @override
  String get trSnap15 => '15° einrasten';

  @override
  String get trReset => 'Zurücksetzen';

  @override
  String get trFlat => 'Flach';

  @override
  String get trFit => 'Einpassen';

  @override
  String get trFill => 'Füllen';

  @override
  String get trFlip => 'Spiegeln';

  @override
  String get trLink => 'Breite und Höhe verknüpfen';

  @override
  String get trSkewX => 'Neigung X';

  @override
  String get trSkewY => 'Neigung Y';

  @override
  String get trTiltPad => 'Kippfeld: ziehen, um die Ebene in 3D zu kippen';

  @override
  String get trTiltHint => '↔ Kippen Y · ↕ Kippen X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns Umdrehungen',
      one: '1 Umdrehung',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'Easing';

  @override
  String easeInto(int index, int count) {
    return 'Zu Keyframe $index von $count';
  }

  @override
  String get easeNeedsTwo =>
      'Füge einen zweiten Keyframe hinzu, um den Verlauf dazwischen zu formen.';

  @override
  String get easePlaySegment => 'Diesen Abschnitt abspielen';

  @override
  String get easeApplyAll => 'Auf alle Keyframes anwenden';

  @override
  String get easeCopy => 'Easing kopieren';

  @override
  String get easePaste => 'Easing einfügen';

  @override
  String get easeMirror => 'Spiegeln';

  @override
  String get easeCurve => 'Kurve';

  @override
  String get easeSpring => 'Feder';

  @override
  String get easeSteps => 'Stufen';

  @override
  String get easeHold => 'Halten';

  @override
  String get easeBounce => 'Abprallen';

  @override
  String get easeElastic => 'Elastisch';

  @override
  String get easeSwing => 'Schwingen';

  @override
  String get easeWiggle => 'Wackeln';

  @override
  String get easeLinear => 'Linear';

  @override
  String get easeIn => 'Ease-in';

  @override
  String get easeOut => 'Ease-out';

  @override
  String get easeInOut => 'Ease-in-out';

  @override
  String get easeGraph => 'Easing-Kurve: Griffe ziehen, um sie zu formen';

  @override
  String get easeBounces => 'Sprünge';

  @override
  String get easeBounciness => 'Sprungkraft';

  @override
  String get easeOscillations => 'Schwingungen';

  @override
  String get easeDecay => 'Dämpfung';

  @override
  String get easeAmplitude => 'Amplitude';

  @override
  String get easeCycles => 'Zyklen';

  @override
  String get easeSharpness => 'Schärfe';

  @override
  String get easeFrequency => 'Frequenz';

  @override
  String get easeMagnitude => 'Stärke';

  @override
  String get easeSeed => 'Startwert';

  @override
  String get easeStepCount => 'Stufen';

  @override
  String get easeSmoothing => 'Glättung';

  @override
  String get psTitle => 'Projekteinstellungen';

  @override
  String get psApply => 'Übernehmen';

  @override
  String get psReframe => 'Wenn sich der Rahmen ändert, Ebenen';

  @override
  String get psKeep => 'Größe behalten';

  @override
  String get psSwap => 'Breite und Höhe tauschen';

  @override
  String psSummary(String length, int layers, String time) {
    return 'Länge $length · $layers Ebenen · $time bearbeitet';
  }

  @override
  String psHours(int hours, int minutes) {
    return '$hours Std. $minutes Min.';
  }

  @override
  String psMinutes(int minutes) {
    return '$minutes Min.';
  }

  @override
  String get timelineFit => 'Einpassen';

  @override
  String get splitHere => 'Hier teilen';

  @override
  String get alignTop => 'Oben';

  @override
  String get alignMiddle => 'Mitte';

  @override
  String get alignBottom => 'Unten';

  @override
  String get alignToCanvas => 'An Leinwand';

  @override
  String get alignToSelection => 'An Auswahl';

  @override
  String get distribute => 'Verteilen';

  @override
  String get distributeVertically => 'Vertikal verteilen';

  @override
  String selectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String get selectAll => 'Alle auswählen';

  @override
  String get copyLayers => 'Ebenen kopieren';

  @override
  String get lineUp => 'Zeitlich aneinanderreihen';

  @override
  String get selectLayers => 'Ebenen auswählen…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Ebenen',
      one: '1 Ebene',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'mit Keyframes';

  @override
  String get pasteLayers => 'Ebenen einfügen';

  @override
  String get atThePlayhead => 'am Abspielkopf';

  @override
  String get copyStyle => 'Stil kopieren';

  @override
  String get pasteStyle => 'Stil einfügen';

  @override
  String get pasteStyleHint => 'Füllung, Kontur, Schatten';

  @override
  String get saveAsElement => 'Als Element speichern';

  @override
  String get saveAsElementHint => 'in jedem Projekt nutzbar';

  @override
  String savedAsElement(String name) {
    return '„$name“ in deinen Elementen gespeichert';
  }

  @override
  String get layersMenu => 'Ebenenmenü';

  @override
  String get canvasTools => 'Leinwand-Zoom und Hilfslinien';

  @override
  String get canvasGrid => 'Raster';

  @override
  String get canvasSafeAreas => 'Sichere Bereiche';

  @override
  String get timelineShowNames => 'Ebenennamen zeigen';

  @override
  String get timelineHideNames => 'Ebenennamen ausblenden';

  @override
  String get cutBefore => 'Davor schneiden';

  @override
  String get cutAfter => 'Danach schneiden';

  @override
  String get cutBeforeHint => 'Löscht den Teil vor dem Abspielkopf';

  @override
  String get cutAfterHint => 'Löscht den Teil nach dem Abspielkopf';

  @override
  String get splitThis => 'Diesen Clip teilen';

  @override
  String get splitEveryLayer => 'Alle Ebenen hier teilen';

  @override
  String get splitDone => 'In 2 geteilt';

  @override
  String splitDoneMany(int count) {
    return '$count Clips geteilt';
  }

  @override
  String get splitOffClip => 'Der Abspielkopf ist nicht auf diesem Clip.';

  @override
  String get goToClip => 'Zum Clip';

  @override
  String get inTime => 'Zeitlich';

  @override
  String get alignStarts => 'Anfänge angleichen';

  @override
  String get alignEnds => 'Enden angleichen';

  @override
  String get splitAllHere => 'Alle hier teilen';

  @override
  String get tipsTitle => 'So bewegt sich die Zeitleiste';

  @override
  String get tipsCard => 'Neu: eine einfachere Zeitleiste';

  @override
  String get tipsShow => 'So geht’s';

  @override
  String get gotIt => 'Verstanden';

  @override
  String get timelineTips => 'Zeitleisten-Tipps';

  @override
  String get tipTap => 'Clip antippen';

  @override
  String get tipTapBody =>
      'Er ist gewählt: orange Griffe, Schere und Schnellleiste erscheinen.';

  @override
  String get tipSlide => 'Gewählten Clip schieben';

  @override
  String get tipSlideBody =>
      'Zeitlich verschieben; nach oben oder unten in eine andere Zeile.';

  @override
  String get tipScroll => 'Woanders wischen';

  @override
  String get tipScrollBody =>
      'Scrollt die Zeitleiste. Ein nicht gewählter Clip bewegt sich nie aus Versehen.';

  @override
  String get tipHold => 'Lang drücken und schieben';

  @override
  String get tipHoldBody =>
      'Beliebigen Clip wählen und in einem Zug verschieben.';

  @override
  String get tipSelect => 'Lang drücken und loslassen';

  @override
  String get tipSelectBody =>
      'Auswahlmodus: weitere Clips abhaken, dann gemeinsam verschieben, schneiden oder angleichen.';

  @override
  String get tipTrim => 'Orangen Griff ziehen';

  @override
  String get tipTrimBody =>
      'Kürzt den Clip; zeigt die Zeit und rastet am Abspielkopf und an anderen Clips ein.';

  @override
  String get tipPinch => 'Zwei Finger';

  @override
  String get tipPinchBody =>
      'Zeitleiste zoomen. Einpassen zeigt das ganze Projekt.';

  @override
  String get tipRow => 'Zeile halten und schieben';

  @override
  String get tipRowBody =>
      'Halte einen leeren Teil einer Zeile, ihr Symbol oder den ≡-Griff und schiebe die ganze Ebene nach oben oder unten.';

  @override
  String get tipSplit => 'Schere antippen';

  @override
  String get tipSplitBody =>
      'Teilt den gewählten Clip am Abspielkopf. Beide Hälften bleiben in der Zeile.';

  @override
  String get layerMoved => 'Ebene verschoben';

  @override
  String get shapeGroupRecent => 'Zuletzt';

  @override
  String get shapeGroupBasic => 'Grundformen';

  @override
  String get shapeGroupArrows => 'Linien & Pfeile';

  @override
  String get shapeGroupCallouts => 'Sprechblasen';

  @override
  String get shapeGroupSymbols => 'Symbole';

  @override
  String get shapeGroupNature => 'Natur';

  @override
  String get shapeGroupObjects => 'Objekte';

  @override
  String get shapeGroupPeople => 'Menschen & Hände';

  @override
  String get shapeGroupDecor => 'Abzeichen & Deko';

  @override
  String get shapeSearchHint => 'Formen suchen: Herz, Pfeil, Abzeichen…';

  @override
  String get shapeNoResults =>
      'Keine Form gefunden. Versuche ein anderes Wort.';

  @override
  String shapeHandle(String param) {
    return 'Umformen: ziehen, um $param zu ändern';
  }

  @override
  String get changeShape => 'Form ändern';

  @override
  String get toolShape => 'Form';

  @override
  String get fxLookGlowUp => 'Glühen';

  @override
  String get fxLookGlitchWorld => 'Glitch-Welt';

  @override
  String get fxLookRetroWave => 'Retro-Welle';

  @override
  String get fxLookMovieLooks => 'Filmlooks';

  @override
  String get fxLookFireSmoke => 'Feuer & Rauch';

  @override
  String get fxLookGalaxyStars => 'Galaxie & Sterne';

  @override
  String get fxLookLensFlares => 'Lens Flares';

  @override
  String get fxLookKaleidoscope => 'Kaleidoskop';

  @override
  String get fxLookNorthernLights => 'Nordlichter';

  @override
  String get fxLookWaterRipples => 'Wasserwellen';

  @override
  String get fxLookLiquidFlow => 'Flüssiger Fluss';

  @override
  String get fxLookHeatVision => 'Wärmebild';

  @override
  String get fxLookMirrorSplit => 'Spiegelteilung';

  @override
  String get fxLookPixelKingdom => 'Pixel-Königreich';

  @override
  String get fxLookComicDots => 'Comic-Punkte';

  @override
  String get fxLookStainedGlass => 'Buntglas';

  @override
  String get fxLookGodRays => 'Lichtstrahlen';

  @override
  String get fxLookSpeedBlur => 'Geschwindigkeitsunschärfe';

  @override
  String get fxLookPrismLight => 'Prismenlicht';

  @override
  String get fxLookGlitterShine => 'Glitzer';

  @override
  String get fxGroupBlur => 'Unschärfe';

  @override
  String get fxGroupColor => 'Farbe';

  @override
  String get fxGroupDistort => 'Verzerren';

  @override
  String get fxGroupGenerate => 'Erzeugen';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'Zeichnen & Kanten';

  @override
  String get fxGroupStylize => 'Stil & Licht';

  @override
  String get fxGroupTransform => 'Bewegen & Wackeln';

  @override
  String get fxGroupMatte => 'Matte & Deckkraft';

  @override
  String get fxGroupText => 'Text';

  @override
  String get fxGroupRepeat => 'Wiederholen';

  @override
  String get fxGroupTime => 'Zeit';

  @override
  String get fxGroupTransition => 'Übergang';

  @override
  String get fxGroupOther => 'Mehr';

  @override
  String get fxTabLooks => 'Looks';

  @override
  String get fxTabCategories => 'Kategorien';

  @override
  String get fxTabFavourites => 'Favoriten';

  @override
  String get fxTabRecent => 'Zuletzt';

  @override
  String get fxPopular => 'Beliebt';

  @override
  String get fxLooksHint => 'Looks · zum Öffnen tippen';

  @override
  String get fxHeavy => 'Aufwendig';

  @override
  String get fxFilterText => 'Für Text';

  @override
  String get fxFilterLight => 'Nur leichte';

  @override
  String get fxNoFavourites =>
      'Tippe ★ bei einem Effekt, um ihn hier zu behalten.';

  @override
  String get fxNoRecent => 'Hinzugefügte Effekte erscheinen hier.';

  @override
  String get fxFavourite => 'Favorit';

  @override
  String fxResults(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Ergebnisse',
      one: '1 Ergebnis',
    );
    return '$_temp0';
  }

  @override
  String fxAlsoMatching(String words) {
    return 'auch: $words';
  }

  @override
  String get fxEssentials => 'Wichtigste';

  @override
  String fxAllSettings(int n) {
    return 'Alle Einstellungen · $n';
  }

  @override
  String get fxSolo => 'Solo (nur dieser)';

  @override
  String get fxCopyEffect => 'Effekt kopieren';

  @override
  String get fxResetSettings => 'Zurücksetzen';

  @override
  String get fxPasteEffects => 'Effekte einfügen';
}
