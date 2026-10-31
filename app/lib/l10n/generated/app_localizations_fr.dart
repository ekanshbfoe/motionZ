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
  String get undo => 'Annuler';

  @override
  String undoNamed(String action) {
    return 'Annuler $action';
  }

  @override
  String get redo => 'Rétablir';

  @override
  String get previousFrame => 'Image précédente';

  @override
  String get nextFrame => 'Image suivante';

  @override
  String get play => 'Lecture';

  @override
  String get pause => 'Pause';

  @override
  String get zoomIn => 'Zoom avant';

  @override
  String get zoomOut => 'Zoom arrière';

  @override
  String get timelineAddMedia => 'Ajouter un média';

  @override
  String get timelineAddMusic => 'Ajouter une musique';

  @override
  String get timelineLabel => 'Timeline';

  @override
  String get timelineHint =>
      'Touchez un clip pour le sélectionner, faites glisser pour naviguer';

  @override
  String get canvasLabel => 'Canevas';

  @override
  String get canvasHint =>
      'Touchez un calque pour le sélectionner, faites glisser pour le déplacer';

  @override
  String get edit => 'Modifier';

  @override
  String get rotateAndScale => 'Pivoter et redimensionner';

  @override
  String get showThisPage => 'Afficher cette page';

  @override
  String get showEverySection => 'Afficher toutes les sections';

  @override
  String get selectALayer => 'Sélectionnez un calque';

  @override
  String get scale => 'Échelle';

  @override
  String get rotation => 'Rotation';

  @override
  String get opacity => 'Opacité';

  @override
  String get colour => 'Couleur';

  @override
  String get styleCorners => 'Coins';

  @override
  String get styleFont => 'Police';

  @override
  String get styleRegular => 'Normal';

  @override
  String get styleBold => 'Gras';

  @override
  String get alignLeft => 'Gauche';

  @override
  String get alignCentre => 'Centre';

  @override
  String get alignRight => 'Droite';

  @override
  String get alignJustify => 'Justifié';

  @override
  String get styleSpacing => 'Espacement';

  @override
  String get styleLines => 'Interligne';

  @override
  String get styleFill => 'Remplissage';

  @override
  String get fillNone => 'Aucun';

  @override
  String get fillSolid => 'Uni';

  @override
  String get fillLinear => 'Linéaire';

  @override
  String get fillRadial => 'Radial';

  @override
  String get fillSweep => 'Conique';

  @override
  String get gradientFrom => 'De';

  @override
  String get gradientTo => 'À';

  @override
  String get styleOutline => 'Contour';

  @override
  String get strokeInside => 'Intérieur';

  @override
  String get strokeCentre => 'Centre';

  @override
  String get strokeOutside => 'Extérieur';

  @override
  String get styleDashed => 'Pointillés';

  @override
  String get trimFrom => 'Rogner de';

  @override
  String get trimTo => 'Rogner à';

  @override
  String get styleShadow => 'Ombre';

  @override
  String get styleBlur => 'Flou';

  @override
  String get styleDistance => 'Distance';

  @override
  String get styleGlow => 'Lueur';

  @override
  String get styleRadius => 'Rayon';

  @override
  String get styleStrength => 'Intensité';

  @override
  String get styleBorder => 'Bordure';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'Profondeur';

  @override
  String get composeTiltX => 'Inclinaison X';

  @override
  String get composeTiltY => 'Inclinaison Y';

  @override
  String get cameraPerspective => 'Perspective';

  @override
  String get cameraFlat => 'Plate';

  @override
  String get cameraLens => 'Objectif';

  @override
  String get cameraFog => 'Brouillard';

  @override
  String get cameraFogFar => 'Brouillard lointain';

  @override
  String get cameraDepthOfField => 'Profondeur de champ';

  @override
  String get cameraFocus => 'Mise au point';

  @override
  String get retimeOff => 'Non';

  @override
  String get retimeStretch => 'Étirer';

  @override
  String get retimeFreezeEnd => 'Figer la fin';

  @override
  String get retimeLoop => 'Boucle';

  @override
  String get retimeLoopToFit => 'Boucle ajustée';

  @override
  String get retimePlayOnce => 'Une fois';

  @override
  String get groupPassThrough => 'Transparent';

  @override
  String get groupIsolated => 'Isolé';

  @override
  String get groupFixedSize => 'Taille fixe';

  @override
  String get groupFillClip => 'Remplir le clip';

  @override
  String get groupShowBackground => 'Afficher le fond';

  @override
  String get composeTiming => 'Temps';

  @override
  String get composeSpeed => 'Vitesse';

  @override
  String get clipReverse => 'Inverser';

  @override
  String get clipLoop => 'Boucle';

  @override
  String get clipFreezeFrame => 'Arrêt sur image';

  @override
  String get clipTimeRemap => 'Remappage temporel';

  @override
  String get clipShows => 'Affiche';

  @override
  String get textAnimation => 'Animation de texte';

  @override
  String get addTextAnimation => 'Ajouter une animation de texte';

  @override
  String get textAnimator => 'Animateur';

  @override
  String get animatorAmount => 'Quantité';

  @override
  String get animatorTypewriter => 'Machine à écrire';

  @override
  String get animatorFadeUp => 'Fondu montant';

  @override
  String get animatorPopWords => 'Mots en pop';

  @override
  String get animatorWave => 'Vague';

  @override
  String get animatorScramble => 'Brouillage';

  @override
  String get followLayer => 'Suivre le calque';

  @override
  String get none => 'Aucun';

  @override
  String get motionShake => 'Secousse';

  @override
  String get shakeTwist => 'Torsion';

  @override
  String get shakeSettle => 'Apaisement (s)';

  @override
  String get followPath => 'Suivre le tracé';

  @override
  String get followOrient => 'Pivoter avec le tracé';

  @override
  String get followAlong => 'Position';

  @override
  String get morphInto => 'Transformer en';

  @override
  String get morph => 'Transformation';

  @override
  String get blendNormal => 'Normal';

  @override
  String get blendDarken => 'Obscurcir';

  @override
  String get blendMultiply => 'Produit';

  @override
  String get blendColorBurn => 'Densité couleur +';

  @override
  String get blendLinearBurn => 'Densité linéaire +';

  @override
  String get blendDarkerColor => 'Couleur plus foncée';

  @override
  String get blendLighten => 'Éclaircir';

  @override
  String get blendScreen => 'Superposition';

  @override
  String get blendColorDodge => 'Densité couleur -';

  @override
  String get blendLinearDodge => 'Densité linéaire -';

  @override
  String get blendLighterColor => 'Couleur plus claire';

  @override
  String get blendOverlay => 'Incrustation';

  @override
  String get blendSoftLight => 'Lumière tamisée';

  @override
  String get blendHardLight => 'Lumière crue';

  @override
  String get blendVividLight => 'Lumière vive';

  @override
  String get blendLinearLight => 'Lumière linéaire';

  @override
  String get blendPinLight => 'Lumière ponctuelle';

  @override
  String get blendHardMix => 'Mélange maximal';

  @override
  String get blendDifference => 'Différence';

  @override
  String get blendExclusion => 'Exclusion';

  @override
  String get blendSubtract => 'Soustraction';

  @override
  String get blendDivide => 'Division';

  @override
  String get blendHue => 'Teinte';

  @override
  String get blendSaturation => 'Saturation';

  @override
  String get blendColor => 'Couleur';

  @override
  String get blendLuminosity => 'Luminosité';

  @override
  String get blendMask => 'Masque';

  @override
  String get blendCutout => 'Découpe';

  @override
  String get blendIntersect => 'Intersection';

  @override
  String get fxBlend => 'Fusion';

  @override
  String get fxClipToBelow => 'Écrêter au calque inférieur';

  @override
  String fxEffectsCount(int n) {
    return 'EFFETS · $n';
  }

  @override
  String get fxAddEffect => 'Ajouter un effet';

  @override
  String get fxTurnOff => 'Désactiver';

  @override
  String get fxTurnOn => 'Activer';

  @override
  String get fxMoveUp => 'Monter';

  @override
  String get fxMoveDown => 'Descendre';

  @override
  String get fxFold => 'Replier';

  @override
  String get fxShowSettings => 'Afficher les réglages';

  @override
  String get addExpression => 'Ajouter une expression';

  @override
  String get editExpression => 'Modifier l’expression';

  @override
  String get addKeyframe => 'Ajouter une image clé';

  @override
  String get removeKeyframe => 'Supprimer l’image clé';

  @override
  String get fxChooseCube => 'Choisir un fichier .cube';

  @override
  String get fxReplaceCube => 'Remplacer le fichier .cube';

  @override
  String fxSearchEffects(int n) {
    return 'Rechercher parmi $n effets';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\naperçu en direct';
  }

  @override
  String exprTitle(String label) {
    return 'Expression · $label';
  }

  @override
  String get exprWiggle => 'Tremblement';

  @override
  String get exprShake => 'Secousse';

  @override
  String get exprLoop => 'Boucle';

  @override
  String get exprPingPong => 'Ping-pong';

  @override
  String get exprSpin => 'Rotation';

  @override
  String get exprPulse => 'Pulsation';

  @override
  String get exprClamp => 'Limiter';

  @override
  String get exprApply => 'Appliquer';

  @override
  String get fontsTitle => 'Polices';

  @override
  String get importFontFile => 'Importer un fichier de police';

  @override
  String get searchFonts => 'Rechercher des polices';

  @override
  String get fontsOnDevice => 'Sur cet appareil';

  @override
  String get fontBuiltIn => 'Intégrée';

  @override
  String get fontImported => 'Importée';

  @override
  String fontDownloadFailed(String family, String error) {
    return 'Impossible de télécharger $family : $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return 'Impossible d’importer $name : $error';
  }

  @override
  String get shapesTitle => 'Formes';

  @override
  String get shapeFilled => 'Pleine';

  @override
  String get shapeRectangle => 'Rectangle';

  @override
  String get shapeRounded => 'Arrondi';

  @override
  String get shapeEllipse => 'Ellipse';

  @override
  String get pickFromCanvas => 'Prélever sur le canevas';

  @override
  String get coloursInProject => 'Dans ce projet';

  @override
  String get coloursSaved => 'Enregistrées';

  @override
  String get saveColour => 'Enregistrer la couleur';

  @override
  String get resetValue => 'Réinitialiser';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n s';
  }

  @override
  String get widthByHeight => 'L × H';

  @override
  String get widthShort => 'L';

  @override
  String get heightShort => 'H';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'i/s';

  @override
  String get gifAsStill =>
      'Les GIF sont importés en image fixe : la première image';

  @override
  String get renameLayer => 'Renommer le calque';

  @override
  String get layerShow => 'Afficher le calque';

  @override
  String get layerHide => 'Masquer le calque';

  @override
  String get layerReorder => 'Faites glisser pour réorganiser';

  @override
  String get layersNewOnTop => 'Les nouveaux calques apparaissent en haut';

  @override
  String get previousKeyframe => 'Image clé précédente';

  @override
  String get nextKeyframe => 'Image clé suivante';

  @override
  String get loopOn => 'Boucle activée';

  @override
  String get loopOff => 'Boucle désactivée';

  @override
  String get more => 'Plus';

  @override
  String get toolTransform => 'Transformer';

  @override
  String get toolFill => 'Couleur';

  @override
  String get toolOutline => 'Contour';

  @override
  String get toolBlend => 'Fusion';

  @override
  String get toolLayer => 'Calque';

  @override
  String get bringForward => 'Avancer';

  @override
  String get sendBackward => 'Reculer';

  @override
  String get bringToFront => 'Mettre au premier plan';

  @override
  String get sendToBack => 'Mettre à l’arrière-plan';

  @override
  String get layerVisible => 'Afficher';

  @override
  String get fullScreen => 'Plein écran';

  @override
  String get exitFullScreen => 'Quitter le plein écran';

  @override
  String get trMove => 'Déplacer';

  @override
  String get trRotate => 'Pivoter';

  @override
  String get trSkew => 'Inclinaison';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'Curseurs';

  @override
  String get trMovePad =>
      'Pavé de déplacement : faites glisser pour déplacer le calque';

  @override
  String get trMoveHint => 'Glissez pour déplacer · 2 doigts = précis';

  @override
  String get trSnap => 'Aimanter';

  @override
  String get trSnap15 => 'Aimanter 15°';

  @override
  String get trReset => 'Réinitialiser';

  @override
  String get trFlat => 'À plat';

  @override
  String get trFit => 'Ajuster';

  @override
  String get trFill => 'Remplir';

  @override
  String get trFlip => 'Retourner';

  @override
  String get trLink => 'Lier la largeur et la hauteur';

  @override
  String get trSkewX => 'Inclinaison X';

  @override
  String get trSkewY => 'Inclinaison Y';

  @override
  String get trTiltPad =>
      'Pavé d\'inclinaison : faites glisser pour incliner le calque en 3D';

  @override
  String get trTiltHint => '↔ Inclinaison Y · ↕ Inclinaison X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns tours',
      one: '1 tour',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'Lissage';

  @override
  String easeInto(int index, int count) {
    return 'Vers l\'image clé $index sur $count';
  }

  @override
  String get easeNeedsTwo =>
      'Ajoutez une deuxième image clé pour façonner le trajet entre les deux.';

  @override
  String get easePlaySegment => 'Lire ce segment';

  @override
  String get easeApplyAll => 'Appliquer à toutes les images clés';

  @override
  String get easeCopy => 'Copier le lissage';

  @override
  String get easePaste => 'Coller le lissage';

  @override
  String get easeMirror => 'Inverser';

  @override
  String get easeCurve => 'Courbe';

  @override
  String get easeSpring => 'Ressort';

  @override
  String get easeSteps => 'Paliers';

  @override
  String get easeHold => 'Maintien';

  @override
  String get easeBounce => 'Rebond';

  @override
  String get easeElastic => 'Élastique';

  @override
  String get easeSwing => 'Balancier';

  @override
  String get easeWiggle => 'Tremblement';

  @override
  String get easeLinear => 'Linéaire';

  @override
  String get easeIn => 'Accélération';

  @override
  String get easeOut => 'Décélération';

  @override
  String get easeInOut => 'Accélération-décélération';

  @override
  String get easeGraph =>
      'Courbe de lissage : faites glisser les poignées pour la modifier';

  @override
  String get easeBounces => 'Rebonds';

  @override
  String get easeBounciness => 'Élasticité';

  @override
  String get easeOscillations => 'Oscillations';

  @override
  String get easeDecay => 'Amortissement';

  @override
  String get easeAmplitude => 'Amplitude';

  @override
  String get easeCycles => 'Cycles';

  @override
  String get easeSharpness => 'Netteté';

  @override
  String get easeFrequency => 'Fréquence';

  @override
  String get easeMagnitude => 'Intensité';

  @override
  String get easeSeed => 'Graine';

  @override
  String get easeStepCount => 'Paliers';

  @override
  String get easeSmoothing => 'Adoucissement';

  @override
  String get psTitle => 'Réglages du projet';

  @override
  String get psApply => 'Appliquer';

  @override
  String get psReframe => 'Quand le cadre change, les calques';

  @override
  String get psKeep => 'Garder la taille';

  @override
  String get psSwap => 'Inverser largeur et hauteur';

  @override
  String psSummary(String length, int layers, String time) {
    return 'Durée $length · $layers calques · modifié pendant $time';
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
  String get timelineFit => 'Ajuster';

  @override
  String get splitHere => 'Couper ici';

  @override
  String get alignTop => 'Haut';

  @override
  String get alignMiddle => 'Milieu';

  @override
  String get alignBottom => 'Bas';

  @override
  String get alignToCanvas => 'Au canevas';

  @override
  String get alignToSelection => 'À la sélection';

  @override
  String get distribute => 'Répartir';

  @override
  String get distributeVertically => 'Répartir verticalement';

  @override
  String selectedCount(int count) {
    return '$count sélectionnés';
  }

  @override
  String get selectAll => 'Tout sélectionner';

  @override
  String get copyLayers => 'Copier les calques';

  @override
  String get lineUp => 'Aligner dans le temps';

  @override
  String get selectLayers => 'Sélectionner des calques…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calques',
      one: '1 calque',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'avec images clés';

  @override
  String get pasteLayers => 'Coller les calques';

  @override
  String get atThePlayhead => 'à la tête de lecture';

  @override
  String get copyStyle => 'Copier le style';

  @override
  String get pasteStyle => 'Coller le style';

  @override
  String get pasteStyleHint => 'remplissage, contour, ombre';

  @override
  String get saveAsElement => 'Enregistrer comme élément';

  @override
  String get saveAsElementHint => 'réutilisable partout';

  @override
  String savedAsElement(String name) {
    return '« $name » enregistré dans vos éléments';
  }

  @override
  String get layersMenu => 'Menu des calques';

  @override
  String get canvasTools => 'Zoom et repères du canevas';

  @override
  String get canvasGrid => 'Grille';

  @override
  String get canvasSafeAreas => 'Zones de sécurité';

  @override
  String get timelineShowNames => 'Afficher les noms des calques';

  @override
  String get timelineHideNames => 'Masquer les noms des calques';

  @override
  String get cutBefore => 'Couper avant';

  @override
  String get cutAfter => 'Couper après';

  @override
  String get cutBeforeHint => 'Supprime la partie avant la tête de lecture';

  @override
  String get cutAfterHint => 'Supprime la partie après la tête de lecture';

  @override
  String get splitThis => 'Scinder ce clip';

  @override
  String get splitEveryLayer => 'Scinder tous les calques ici';

  @override
  String get splitDone => 'Scindé en 2';

  @override
  String splitDoneMany(int count) {
    return '$count clips scindés';
  }

  @override
  String get splitOffClip => 'La tête de lecture n\'est pas sur ce clip.';

  @override
  String get goToClip => 'Aller au clip';

  @override
  String get inTime => 'Dans le temps';

  @override
  String get alignStarts => 'Aligner les débuts';

  @override
  String get alignEnds => 'Aligner les fins';

  @override
  String get splitAllHere => 'Tout scinder ici';

  @override
  String get tipsTitle => 'Comment bouge la timeline';

  @override
  String get tipsCard => 'Nouveau : une timeline plus simple';

  @override
  String get tipsShow => 'Voir comment';

  @override
  String get gotIt => 'Compris';

  @override
  String get timelineTips => 'Astuces de la timeline';

  @override
  String get tipTap => 'Touchez un clip';

  @override
  String get tipTapBody =>
      'Il est choisi : poignées orange, ciseaux et barre rapide apparaissent.';

  @override
  String get tipSlide => 'Glissez un clip choisi';

  @override
  String get tipSlideBody =>
      'Déplacez-le dans le temps ; vers le haut ou le bas pour changer de ligne.';

  @override
  String get tipScroll => 'Glissez ailleurs';

  @override
  String get tipScrollBody =>
      'Fait défiler la timeline. Un clip non choisi ne bouge jamais par erreur.';

  @override
  String get tipHold => 'Appui long et glisser';

  @override
  String get tipHoldBody =>
      'Choisissez un clip et déplacez-le d’un seul geste.';

  @override
  String get tipSelect => 'Appui long puis relâcher';

  @override
  String get tipSelectBody =>
      'Mode sélection : cochez d’autres clips puis déplacez, coupez ou alignez-les ensemble.';

  @override
  String get tipTrim => 'Tirez une poignée orange';

  @override
  String get tipTrimBody =>
      'Raccourcit le clip ; affiche le temps et s’aimante à la tête de lecture et aux autres clips.';

  @override
  String get tipPinch => 'Pincer';

  @override
  String get tipPinchBody =>
      'Zoome la timeline. Ajuster montre tout le projet.';

  @override
  String get tipRow => 'Maintenez une ligne et glissez';

  @override
  String get tipRowBody =>
      'Maintenez une partie vide d’une ligne, son icône ou la poignée ≡, puis glissez tout le calque vers le haut ou le bas.';

  @override
  String get tipSplit => 'Touchez les ciseaux';

  @override
  String get tipSplitBody =>
      'Scinde le clip choisi à la tête de lecture. Les deux moitiés restent sur la ligne.';

  @override
  String get layerMoved => 'Calque déplacé';

  @override
  String get shapeGroupRecent => 'Récentes';

  @override
  String get shapeGroupBasic => 'De base';

  @override
  String get shapeGroupArrows => 'Lignes et flèches';

  @override
  String get shapeGroupCallouts => 'Bulles';

  @override
  String get shapeGroupSymbols => 'Symboles';

  @override
  String get shapeGroupNature => 'Nature';

  @override
  String get shapeGroupObjects => 'Objets';

  @override
  String get shapeGroupPeople => 'Personnes et mains';

  @override
  String get shapeGroupDecor => 'Badges et déco';

  @override
  String get shapeSearchHint => 'Chercher : cœur, flèche, badge…';

  @override
  String get shapeNoResults => 'Aucune forme trouvée. Essayez un autre mot.';

  @override
  String shapeHandle(String param) {
    return 'Remodeler : faites glisser pour changer $param';
  }

  @override
  String get changeShape => 'Changer de forme';

  @override
  String get toolShape => 'Forme';

  @override
  String get fxLookGlowUp => 'Éclat';

  @override
  String get fxLookGlitchWorld => 'Monde glitch';

  @override
  String get fxLookRetroWave => 'Vague rétro';

  @override
  String get fxLookMovieLooks => 'Looks ciné';

  @override
  String get fxLookFireSmoke => 'Feu et fumée';

  @override
  String get fxLookGalaxyStars => 'Galaxie et étoiles';

  @override
  String get fxLookLensFlares => 'Reflets d’objectif';

  @override
  String get fxLookKaleidoscope => 'Kaléidoscope';

  @override
  String get fxLookNorthernLights => 'Aurores boréales';

  @override
  String get fxLookWaterRipples => 'Ondes d’eau';

  @override
  String get fxLookLiquidFlow => 'Flux liquide';

  @override
  String get fxLookHeatVision => 'Vision thermique';

  @override
  String get fxLookMirrorSplit => 'Miroir divisé';

  @override
  String get fxLookPixelKingdom => 'Royaume pixel';

  @override
  String get fxLookComicDots => 'Points BD';

  @override
  String get fxLookStainedGlass => 'Vitrail';

  @override
  String get fxLookGodRays => 'Rayons divins';

  @override
  String get fxLookSpeedBlur => 'Flou de vitesse';

  @override
  String get fxLookPrismLight => 'Lumière prisme';

  @override
  String get fxLookGlitterShine => 'Paillettes';

  @override
  String get fxGroupBlur => 'Flou';

  @override
  String get fxGroupColor => 'Couleur';

  @override
  String get fxGroupDistort => 'Déformation';

  @override
  String get fxGroupGenerate => 'Générer';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'Dessin et contours';

  @override
  String get fxGroupStylize => 'Style et lumière';

  @override
  String get fxGroupTransform => 'Bouger et secouer';

  @override
  String get fxGroupMatte => 'Cache et opacité';

  @override
  String get fxGroupText => 'Texte';

  @override
  String get fxGroupRepeat => 'Répéter';

  @override
  String get fxGroupTime => 'Temps';

  @override
  String get fxGroupTransition => 'Transition';

  @override
  String get fxGroupOther => 'Plus';

  @override
  String get fxTabLooks => 'Looks';

  @override
  String get fxTabCategories => 'Catégories';

  @override
  String get fxTabFavourites => 'Favoris';

  @override
  String get fxTabRecent => 'Récents';

  @override
  String get fxPopular => 'Populaires';

  @override
  String get fxLooksHint => 'Looks · touchez pour ouvrir';

  @override
  String get fxHeavy => 'Lourd';

  @override
  String get fxFilterText => 'Pour le texte';

  @override
  String get fxFilterLight => 'Légers seulement';

  @override
  String get fxNoFavourites => 'Touchez ★ sur un effet pour le garder ici.';

  @override
  String get fxNoRecent => 'Les effets ajoutés apparaissent ici.';

  @override
  String get fxFavourite => 'Favori';

  @override
  String fxResults(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n résultats',
      one: '1 résultat',
    );
    return '$_temp0';
  }

  @override
  String fxAlsoMatching(String words) {
    return 'aussi : $words';
  }

  @override
  String get fxEssentials => 'Essentiels';

  @override
  String fxAllSettings(int n) {
    return 'Tous les réglages · $n';
  }

  @override
  String get fxSolo => 'Solo (seulement lui)';

  @override
  String get fxCopyEffect => 'Copier l’effet';

  @override
  String get fxResetSettings => 'Réinitialiser';

  @override
  String get fxPasteEffects => 'Coller les effets';
}
