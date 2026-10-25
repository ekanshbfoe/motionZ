// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'Nouveau projet';

  @override
  String get importPackage => 'Importer un paquet de projet';

  @override
  String get startFromTemplate => 'Partir d’un modèle';

  @override
  String get noProjects => 'Aucun projet pour l’instant';

  @override
  String get noProjectsHint => 'Touchez « Nouveau projet » pour commencer.';

  @override
  String get duplicate => 'Dupliquer';

  @override
  String get sharePackage => 'Partager en paquet';

  @override
  String get delete => 'Supprimer';

  @override
  String deleteTitle(String title) {
    return 'Supprimer « $title » ?';
  }

  @override
  String get cannotUndo => 'Cette action est irréversible.';

  @override
  String get cancel => 'Annuler';

  @override
  String get notAPackage => 'Ce fichier n’est pas un paquet motionZ';

  @override
  String packageFailed(String error) {
    return 'Impossible d’empaqueter le projet : $error';
  }

  @override
  String get settings => 'Réglages';

  @override
  String get export => 'Exporter';

  @override
  String get kindVideo => 'Vidéo';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'Image';

  @override
  String get kindFrames => 'Images PNG';

  @override
  String get kindAudio => 'Audio';

  @override
  String get format => 'Format';

  @override
  String get codec => 'Codec';

  @override
  String get quality => 'Qualité';

  @override
  String get qualityStandard => 'Standard';

  @override
  String get qualityHigh => 'Haute';

  @override
  String get qualityMaster => 'Master';

  @override
  String get tenBit => '10 bits (dégradés plus doux)';

  @override
  String get colours => 'Couleurs';

  @override
  String get gifGlobal => 'Une palette pour toutes les images (plus léger)';

  @override
  String get gifDither => 'Tramage (dégradés plus doux)';

  @override
  String get loopForever => 'Boucler sans fin';

  @override
  String get imageAtPlayhead => 'Image à la tête de lecture';

  @override
  String get audioFormat => 'Format audio';

  @override
  String get audioAac => 'AAC (léger)';

  @override
  String get audioFlac => 'FLAC (sans perte)';

  @override
  String get size => 'Taille';

  @override
  String projectSize(int width, int height) {
    return 'Projet ($width×$height)';
  }

  @override
  String get frameRate => 'Images par seconde';

  @override
  String projectRate(String fps) {
    return 'Projet ($fps)';
  }

  @override
  String get transparentBackground => 'Fond transparent';

  @override
  String get cannotExport => 'Cette combinaison ne peut pas être exportée.';

  @override
  String estimate(String size, String time) {
    return 'Environ $size · environ $time';
  }

  @override
  String get starting => 'Démarrage…';

  @override
  String frameOf(int done, int total) {
    return 'Image $done sur $total';
  }

  @override
  String get exported => 'Exporté';

  @override
  String exportedSummary(String size, String time) {
    return 'Exporté · $size en $time';
  }

  @override
  String alreadyExported(String size) {
    return 'Déjà exporté · $size';
  }

  @override
  String get saveToDevice => 'Enregistrer sur l’appareil';

  @override
  String get saved => 'Enregistré';

  @override
  String get savedToDevice => 'Enregistré sur votre appareil';

  @override
  String couldNotSave(String error) {
    return 'Échec de l’enregistrement : $error';
  }

  @override
  String get share => 'Partager';

  @override
  String get exportAnother => 'Exporter autre chose';

  @override
  String get exportFailed => 'L’exportation a échoué';

  @override
  String get backToOptions => 'Retour aux options';

  @override
  String get interrupted => 'Une exportation a été interrompue';

  @override
  String get interruptedHint => 'Reprendre là où elle s’est arrêtée';

  @override
  String get resume => 'Reprendre';

  @override
  String exportingTitle(String title) {
    return 'Exportation de $title';
  }

  @override
  String exportedNotice(String title) {
    return '$title exporté';
  }

  @override
  String get previewQuality => 'Qualité de l’aperçu';

  @override
  String get previewAuto => 'Automatique';

  @override
  String get previewAutoHint => 'Choisie pour ce téléphone';

  @override
  String get previewSmooth => 'Fluide';

  @override
  String get previewSmoothHint => 'Aperçu plus léger, lecture régulière';

  @override
  String get previewBalanced => 'Équilibrée';

  @override
  String get previewBalancedHint => 'Un juste milieu';

  @override
  String get previewSharp => 'Nette';

  @override
  String get previewSharpHint => 'Tous les détails, peut saccader';

  @override
  String get previewNote =>
      'Les exportations utilisent toujours la qualité maximale.';

  @override
  String get language => 'Langue';

  @override
  String get systemLanguage => 'Langue du téléphone';

  @override
  String get storage => 'Stockage';

  @override
  String get storageProxies => 'Aperçus vidéo';

  @override
  String get storageThumbnails => 'Vignettes';

  @override
  String get storageAudio => 'Audio décodé';

  @override
  String get storageExports => 'Exportations terminées';

  @override
  String get storageIncoming => 'Fichiers reçus';

  @override
  String get storageNote => 'Tout cela est recréé au besoin.';

  @override
  String get clear => 'Effacer';

  @override
  String get diagnostics => 'Diagnostic';

  @override
  String get shareDiagnostics => 'Partager le diagnostic';

  @override
  String get diagnosticsNote =>
      'Rien ne quitte votre téléphone sauf si vous le partagez.';

  @override
  String get about => 'À propos';

  @override
  String get licenses => 'Licences open source';

  @override
  String get navHome => 'Accueil';

  @override
  String get navProjects => 'Projets';

  @override
  String get navTemplates => 'Modèles';

  @override
  String get comingSoon => 'Dans cette mise à jour';

  @override
  String get quickStart => 'Démarrage rapide';

  @override
  String get recent => 'Récents';

  @override
  String get viewAll => 'Tout voir';

  @override
  String get recentEmpty => 'Vos projets s’afficheront ici';

  @override
  String get justNow => 'À l’instant';

  @override
  String minutesAgo(int n) {
    return 'Il y a $n min';
  }

  @override
  String hoursAgo(int n) {
    return 'Il y a $n h';
  }

  @override
  String get yesterday => 'Hier';

  @override
  String daysAgo(int n) {
    return 'Il y a $n jours';
  }

  @override
  String fps(int n) {
    return '$n i/s';
  }

  @override
  String get search => 'Rechercher';

  @override
  String get importProject => 'Importer un fichier de projet';

  @override
  String get rename => 'Renommer';

  @override
  String get open => 'Ouvrir';

  @override
  String get renameTitle => 'Renommer le projet';

  @override
  String get name => 'Nom';

  @override
  String get save => 'Enregistrer';

  @override
  String get today => 'Aujourd’hui';

  @override
  String get thisWeek => 'Cette semaine';

  @override
  String get earlier => 'Plus tôt';

  @override
  String get groups => 'Groupes';

  @override
  String get elements => 'Éléments';

  @override
  String get sortRecent => 'Récents';

  @override
  String get sortName => 'Nom';

  @override
  String get sortLength => 'Durée';

  @override
  String sortBy(String order) {
    return 'Tri : $order';
  }

  @override
  String get importShort => 'Importer';

  @override
  String get searchProjects => 'Rechercher projets et groupes';

  @override
  String get noGroups => 'Aucun groupe pour l’instant';

  @override
  String get noGroupsHint =>
      'Regroupez vos projets par client, série ou travail scolaire.';

  @override
  String get noElements => 'Aucun élément pour l’instant';

  @override
  String get noElementsHint =>
      'Les éléments sont des pièces réutilisables — un jingle de logo, un bandeau-titre — à insérer dans vos projets.';

  @override
  String get newGroup => 'Nouveau groupe';

  @override
  String projectsInGroup(int n) {
    return '$n projets';
  }

  @override
  String get newInGroup => 'Nouveau dans le groupe';

  @override
  String get moveToGroup => 'Déplacer vers un groupe';

  @override
  String get noGroup => 'Aucun groupe';

  @override
  String get renameGroup => 'Renommer le groupe';

  @override
  String get deleteGroup => 'Supprimer le groupe';

  @override
  String deleteGroupTitle(String name) {
    return 'Supprimer le groupe « $name » ?';
  }

  @override
  String get deleteGroupBody =>
      'Ses projets sont conservés ; ils quittent simplement le groupe.';

  @override
  String get groupName => 'Nom du groupe';

  @override
  String get all => 'Tous';

  @override
  String get searchHint =>
      'Recherche dans les titres, les noms de groupe et les formats comme 9:16.';

  @override
  String noMatches(String query) {
    return 'Aucun résultat pour « $query »';
  }

  @override
  String get newElement => 'Nouvel élément';

  @override
  String get templatesHint =>
      'Partez d’un projet prêt à l’emploi et personnalisez-le.';

  @override
  String get modeProject => 'Projet';

  @override
  String get modeElement => 'Élément';

  @override
  String get frame => 'Cadre';

  @override
  String get resolution => 'Résolution';

  @override
  String get background => 'Fond';

  @override
  String get saveToGroup => 'Enregistrer dans un groupe';

  @override
  String get createProjectButton => 'Créer le projet';

  @override
  String get createElementButton => 'Créer l’élément';

  @override
  String get frameStory => 'Story';

  @override
  String get frameVideo => 'Vidéo';

  @override
  String get frameFeed => 'Fil';

  @override
  String get frameSquare => 'Carré';

  @override
  String get frameClassic => 'Classique';

  @override
  String get frameCinema => 'Cinéma';

  @override
  String get frameCustom => 'Personnalisé';

  @override
  String untitledOn(String date) {
    return 'Sans titre · $date';
  }

  @override
  String elementN(int n) {
    return 'Élément $n';
  }

  @override
  String get elementWhere =>
      'Enregistré dans Projets → Éléments et dans Ajouter → Mes éléments de l’éditeur. Durée initiale : 5 s.';

  @override
  String ratioLocked(String ratio) {
    return 'Ratio verrouillé · $ratio';
  }

  @override
  String get ratioFree => 'Ratio libre';

  @override
  String evenMax(int max) {
    return 'Nombres pairs · max $max';
  }

  @override
  String get colorBlack => 'Noir';

  @override
  String get colorWhite => 'Blanc';

  @override
  String get colorGrey => 'Gris';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorTransparent => 'Transparent';

  @override
  String get colorCustom => 'Couleur personnalisée';

  @override
  String customSize(int width, int height) {
    return 'Personnalisé · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'Verrouiller le ratio';

  @override
  String get swapOrientation => 'Inverser portrait et paysage';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (nouveau)';
  }

  @override
  String get width => 'Largeur';

  @override
  String get height => 'Hauteur';

  @override
  String get add => 'Ajouter';

  @override
  String get swipeForMore => 'balayez pour plus →';

  @override
  String get addMedia => 'Média';

  @override
  String get addText => 'Texte';

  @override
  String get addShape => 'Forme';

  @override
  String get addAudio => 'Audio';

  @override
  String get addDraw => 'Dessin';

  @override
  String get addPen => 'Plume';

  @override
  String get addElements => 'Éléments';

  @override
  String get addCamera => 'Caméra';

  @override
  String get addNull => 'Objet nul';

  @override
  String get addAdjustment => 'Réglage';

  @override
  String get split => 'Scinder';

  @override
  String get group => 'Grouper';

  @override
  String get ungroup => 'Dissocier';

  @override
  String get points => 'Points';

  @override
  String get deselect => 'Désélectionner';

  @override
  String layersSelected(int n) {
    return '$n calques';
  }

  @override
  String get propTransform => 'Transformation et 3D';

  @override
  String get propFill => 'Remplissage et couleur';

  @override
  String get propOutline => 'Contour et ombre';

  @override
  String get propText => 'Texte';

  @override
  String get propSpeed => 'Vitesse et volume';

  @override
  String get propVolume => 'Volume';

  @override
  String get propCamera => 'Caméra';

  @override
  String get propBlend => 'Fusion et masque';

  @override
  String get propMotion => 'Mouvement';

  @override
  String get propEffects => 'Effets';

  @override
  String get autoKey => 'Clé auto';

  @override
  String get noElementsToInsert =>
      'Aucun élément pour l’instant. Créez-en un via Nouveau projet → Élément.';

  @override
  String get done => 'OK';

  @override
  String get penMode => 'Plume';

  @override
  String get penEditMode => 'Plume · modifier les points';

  @override
  String get drawMode => 'Dessin';

  @override
  String get penHint =>
      'Touchez pour ajouter des points, faites glisser pour courber, touchez le premier point pour fermer.';

  @override
  String get penEditHint => 'Faites glisser les points et les poignées.';

  @override
  String get undoPoint => 'Retirer le dernier point';

  @override
  String get precisionPad => 'Glissez ici pour ajuster le dernier point';

  @override
  String get brushSize => 'Taille';

  @override
  String get brushPen => 'Stylo';

  @override
  String get brushBrush => 'Pinceau';

  @override
  String get brushMarker => 'Marqueur';

  @override
  String get brushEraser => 'Gomme';

  @override
  String get textMode => 'Texte';

  @override
  String get defaultFont => 'Par défaut';

  @override
  String get textSize => 'Taille';

  @override
  String get textColour => 'Couleur du texte';

  @override
  String get alignment => 'Alignement';

  @override
  String get photosVideos => 'Photos et vidéos';

  @override
  String get photosVideosHint =>
      'Votre galerie, sans autorisation supplémentaire';

  @override
  String get filesSource => 'Fichiers';

  @override
  String get filesHint =>
      'ProRes, GIF, séquences PNG et dossiers d’autres applis';

  @override
  String get mediaNote =>
      'Les nouveaux médias arrivent sur leur propre piste, à la tête de lecture.';

  @override
  String get myElements => 'Mes éléments';

  @override
  String get newElementHint => 'Créez-en un via Nouveau projet → Élément.';

  @override
  String get kindFrame => 'Image';

  @override
  String get kindPackage => 'Paquet';

  @override
  String get advanced => 'Avancé';

  @override
  String get container => 'Conteneur';

  @override
  String get encoder => 'Encodeur';

  @override
  String get encoderAuto => 'Automatique';

  @override
  String get encoderHardware => 'Matériel';

  @override
  String get encoderSoftware => 'Logiciel';

  @override
  String get needsWebm => 'Nécessite WebM · VP9';

  @override
  String get notOnThisPhone => 'Indisponible sur ce téléphone';

  @override
  String aboutSize(String size) {
    return '≈ $size';
  }

  @override
  String aboutTime(String time) {
    return '≈ $time d’exportation';
  }

  @override
  String freeSpace(String size) {
    return '$size libres';
  }

  @override
  String get presets => 'Préréglages';

  @override
  String get lastUsed => 'Dernier utilisé';

  @override
  String get saveCurrent => 'Enregistrer l’actuel';

  @override
  String get presetName => 'Nom du préréglage';

  @override
  String exportKind(String kind) {
    return 'Exporter : $kind';
  }

  @override
  String get exporting => 'Exportation';

  @override
  String get frames => 'images';

  @override
  String get speed => 'vitesse';

  @override
  String get timeLeft => 'restant';

  @override
  String get soFar => 'écoulé';

  @override
  String get stageRender => 'Rendu';

  @override
  String get stageEncode => 'Encodage';

  @override
  String get stageAudio => 'Audio';

  @override
  String get stagePackage => 'Empaquetage';

  @override
  String get stageVerify => 'Vérification';

  @override
  String get leaveHint =>
      'Vous pouvez quitter motionZ — l’exportation continue et vous serez prévenu à la fin.';

  @override
  String get holdToCancel => 'Maintenez pour annuler';

  @override
  String get turbo => 'Turbo';

  @override
  String get turboHint =>
      'Masque l’aperçu en direct pour exporter au plus vite';

  @override
  String get doneTitle => 'Terminé';

  @override
  String exportedIn(String time) {
    return 'Exporté en $time';
  }

  @override
  String get exportAgainAs => 'Exporter à nouveau en';

  @override
  String get backToEditor => 'Retour à l’éditeur';

  @override
  String failedAt(int percent) {
    return 'Arrêté à $percent %';
  }

  @override
  String get projectSafe => 'Votre projet est intact — rien n’a été modifié.';

  @override
  String get fixSoftware => 'Essayer l’encodeur logiciel';

  @override
  String get fixSoftwareHint =>
      'Plus lent, mais fonctionne sur tous les téléphones';

  @override
  String get fixLower => 'Passer en 1080p';

  @override
  String get fixLowerHint => 'Même codec, moins de pixels';

  @override
  String get fixH264 => 'Passer en H.264';

  @override
  String get fixH264Hint => 'Le codec le plus compatible';

  @override
  String get fixFreeSpace => 'Libérer de l’espace';

  @override
  String get fixFreeSpaceHint =>
      'Videz les caches dans Réglages, puis réessayez';

  @override
  String get fixTryAgain => 'Réessayer';

  @override
  String get fixTryAgainHint => 'Mêmes réglages';

  @override
  String get whyFailed => 'Pourquoi ça s’est arrêté';

  @override
  String get tryThese => 'Essayez l’une de ces solutions';

  @override
  String get defaultFormat => 'Format par défaut';

  @override
  String get saveDefault => 'Définir par défaut';

  @override
  String get yourStudio => 'Votre studio';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects projets · $elements éléments';
  }

  @override
  String get appearance => 'Apparence';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeLight => 'Clair';

  @override
  String get keepEditorDark => 'Garder l’éditeur sombre';

  @override
  String get keepEditorDarkHint =>
      'Les couleurs du canevas sont plus fidèles sur fond sombre';

  @override
  String get reduceMotion => 'Réduire les animations';

  @override
  String get reduceMotionHint => 'Moins de rebonds, pas de parallaxe';

  @override
  String get editorSection => 'Éditeur';

  @override
  String get newProjects => 'Nouveaux projets';

  @override
  String get rememberLastUsed => 'Reprendre le dernier format utilisé';

  @override
  String get rememberLastUsedHint => 'Sinon, le format par défaut ci-dessous';

  @override
  String get clearAll => 'Tout effacer';

  @override
  String storageUsed(String size) {
    return '$size de caches';
  }

  @override
  String get help => 'Aide';

  @override
  String get sendFeedback => 'Envoyer un avis';

  @override
  String get sendFeedbackHint => 'Idées, bugs, tout ce que vous voulez';

  @override
  String get privacyTerms => 'Confidentialité et conditions';

  @override
  String get privacyTermsHint =>
      'En bref : vos projets ne quittent jamais votre téléphone';

  @override
  String get privacy => 'Confidentialité';

  @override
  String get terms => 'Conditions';

  @override
  String get draft => 'BROUILLON';

  @override
  String get followUs => 'Suivez-nous';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get replayIntro => 'Revoir l’introduction';

  @override
  String get feedbackTitle => 'Avis';

  @override
  String get feedbackKind => 'De quoi s’agit-il ?';

  @override
  String get feedbackIdea => 'Idée';

  @override
  String get feedbackBug => 'Bug';

  @override
  String get feedbackOther => 'Autre';

  @override
  String get feedbackHint =>
      'Dites-nous ce qui s’est passé ou ce que vous aimeriez…';

  @override
  String get includeDiagnostics => 'Inclure les infos de l’appareil';

  @override
  String get includeDiagnosticsHint =>
      'Version d’Android, GPU et mémoire — aucun projet ni média';

  @override
  String get send => 'Envoyer';

  @override
  String get noEmailApp => 'Aucune appli de messagerie trouvée';

  @override
  String get privacySummary =>
      'motionZ fonctionne hors ligne. Pas de compte, pas de pub, pas de pistage. Vos projets, médias et exportations restent sur cet appareil, sauf si vous les partagez.';

  @override
  String get introTitle => 'L’animation, créée sur votre téléphone';

  @override
  String get introBody =>
      'Images clés, effets, texte et export 4K — un vrai studio d’animation dans votre poche. Faites glisser les outils.';

  @override
  String get introStart => 'Commencer à créer';

  @override
  String get introSkip => 'Passer';

  @override
  String get toolKeyframes => 'Images clés';

  @override
  String get toolEffects => 'Effets';

  @override
  String get toolMasks => 'Masques';

  @override
  String get toolExport4k => 'Export 4K';

  @override
  String get toolCurves => 'Courbes';

  @override
  String get toolScripting => 'Scripts';

  @override
  String get interfaceScale => 'Taille de l’interface';

  @override
  String get interfaceScaleHint =>
      'Agrandissez ou réduisez tout. Relâchez pour appliquer.';

  @override
  String get interfaceScaleReset => 'Réinitialiser';

  @override
  String get yourTemplates => 'Vos modèles';

  @override
  String get yourTemplatesHint =>
      'Les projets que vous avez importés ou enregistrés. Touchez-en un pour démarrer un nouveau projet à partir de celui-ci.';

  @override
  String get noTemplates => 'Aucun modèle pour l’instant';

  @override
  String get noTemplatesHint =>
      'Importez un fichier .mzp qu’on vous a partagé, ou enregistrez un de vos projets comme modèle depuis son menu •••.';

  @override
  String get importMzp => 'Importer un .mzp';

  @override
  String get importMzpHint => 'Fichiers motionZ uniquement';

  @override
  String get uploadXml => 'Importer un fichier XML';

  @override
  String get uploadXmlHint => 'Converti en .mzp';

  @override
  String get comingSoonBadge => 'BIENTÔT';

  @override
  String get xmlComingSoon => 'L’import XML arrive bientôt';

  @override
  String get templatesAll => 'Tous';

  @override
  String get templatesImported => 'Importés';

  @override
  String get templatesSaved => 'Enregistrés';

  @override
  String get recentlyAdded => 'Ajoutés récemment';

  @override
  String templateImportedWhen(String when) {
    return 'Importé · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'Enregistré · depuis $title';
  }

  @override
  String templateSavedWhen(String when) {
    return 'Enregistré · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name ajouté à vos modèles';
  }

  @override
  String get useTemplate => 'Utiliser';

  @override
  String get notMzpTitle => 'Pas un fichier motionZ';

  @override
  String notMzpBody(String name) {
    return '« $name » n’est pas un paquet .mzp et ne peut donc pas être importé. Seuls les fichiers .mzp exportés depuis motionZ fonctionnent ici.';
  }

  @override
  String get chooseAnother => 'En choisir un autre';

  @override
  String get newProjectFromTemplate => 'Démarrer un nouveau projet avec';

  @override
  String get shareMzp => 'Partager le fichier .mzp';

  @override
  String get removeFromLibrary => 'Retirer de la bibliothèque';

  @override
  String get removeFromLibraryHint =>
      'Les projets créés à partir de lui restent inchangés';

  @override
  String removeTemplateTitle(String name) {
    return 'Retirer « $name » de vos modèles ?';
  }

  @override
  String get remove => 'Retirer';

  @override
  String get saveAsTemplate => 'Enregistrer comme modèle';

  @override
  String savedAsTemplate(String name) {
    return '$name enregistré dans vos modèles';
  }

  @override
  String get starters => 'Pour commencer';

  @override
  String get searchTemplates => 'Rechercher des modèles';

  @override
  String get viewTemplates => 'Voir';

  @override
  String get templatesTabEmptyHint =>
      'Ou enregistrez un de vos projets comme modèle';

  @override
  String get templateTag => 'Modèle';

  @override
  String editFailed(String reason) {
    return 'Action impossible : $reason';
  }

  @override
  String get libraryLoadFailed => 'Impossible de charger vos projets';

  @override
  String get retry => 'Réessayer';

  @override
  String studioTemplates(int count) {
    return '$count modèles';
  }

  @override
  String get templatesFilterEmpty => 'Aucun pour l’instant';

  @override
  String get starterTitleCard => 'Carton titre';

  @override
  String get starterStory => 'Story';

  @override
  String get starterCards => 'Cartes 3D';

  @override
  String get starterLowerThird => 'Bandeau bas';

  @override
  String copyOf(String title) {
    return '$title (copie)';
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
