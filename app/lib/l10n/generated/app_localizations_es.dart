// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'Nuevo proyecto';

  @override
  String get importPackage => 'Importar un paquete de proyecto';

  @override
  String get startFromTemplate => 'Empezar con una plantilla';

  @override
  String get noProjects => 'Aún no hay proyectos';

  @override
  String get noProjectsHint => 'Toca “Nuevo proyecto” para empezar.';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get sharePackage => 'Compartir como paquete';

  @override
  String get delete => 'Eliminar';

  @override
  String deleteTitle(String title) {
    return '¿Eliminar “$title”?';
  }

  @override
  String get cannotUndo => 'No se puede deshacer.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get notAPackage => 'Ese archivo no es un paquete de motionZ';

  @override
  String packageFailed(String error) {
    return 'No se pudo empaquetar el proyecto: $error';
  }

  @override
  String get settings => 'Ajustes';

  @override
  String get export => 'Exportar';

  @override
  String get kindVideo => 'Vídeo';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'Imagen';

  @override
  String get kindFrames => 'Fotogramas PNG';

  @override
  String get kindAudio => 'Audio';

  @override
  String get format => 'Formato';

  @override
  String get codec => 'Códec';

  @override
  String get quality => 'Calidad';

  @override
  String get qualityStandard => 'Estándar';

  @override
  String get qualityHigh => 'Alta';

  @override
  String get qualityMaster => 'Máster';

  @override
  String get tenBit => '10 bits (degradados más suaves)';

  @override
  String get colours => 'Colores';

  @override
  String get gifGlobal => 'Una paleta para todos los fotogramas (más ligero)';

  @override
  String get gifDither => 'Tramado (degradados más suaves)';

  @override
  String get loopForever => 'Repetir siempre';

  @override
  String get imageAtPlayhead => 'Imagen en el cabezal';

  @override
  String get audioFormat => 'Formato de audio';

  @override
  String get audioAac => 'AAC (ligero)';

  @override
  String get audioFlac => 'FLAC (sin pérdida)';

  @override
  String get size => 'Tamaño';

  @override
  String projectSize(int width, int height) {
    return 'Proyecto ($width×$height)';
  }

  @override
  String get frameRate => 'Fotogramas por segundo';

  @override
  String projectRate(String fps) {
    return 'Proyecto ($fps)';
  }

  @override
  String get transparentBackground => 'Fondo transparente';

  @override
  String get cannotExport => 'Esta combinación no se puede exportar.';

  @override
  String estimate(String size, String time) {
    return 'Unos $size · unos $time';
  }

  @override
  String get starting => 'Empezando…';

  @override
  String frameOf(int done, int total) {
    return 'Fotograma $done de $total';
  }

  @override
  String get exported => 'Exportado';

  @override
  String exportedSummary(String size, String time) {
    return 'Exportado · $size en $time';
  }

  @override
  String alreadyExported(String size) {
    return 'Ya exportado · $size';
  }

  @override
  String get saveToDevice => 'Guardar en el dispositivo';

  @override
  String get saved => 'Guardado';

  @override
  String get savedToDevice => 'Guardado en tu dispositivo';

  @override
  String couldNotSave(String error) {
    return 'No se pudo guardar: $error';
  }

  @override
  String get share => 'Compartir';

  @override
  String get exportAnother => 'Exportar otro';

  @override
  String get exportFailed => 'La exportación falló';

  @override
  String get backToOptions => 'Volver a las opciones';

  @override
  String get interrupted => 'Se interrumpió una exportación';

  @override
  String get interruptedHint => 'Continúa donde se quedó';

  @override
  String get resume => 'Reanudar';

  @override
  String exportingTitle(String title) {
    return 'Exportando $title';
  }

  @override
  String exportedNotice(String title) {
    return '$title exportado';
  }

  @override
  String get previewQuality => 'Calidad de la vista previa';

  @override
  String get previewAuto => 'Automática';

  @override
  String get previewAutoHint => 'Elegida para este teléfono';

  @override
  String get previewSmooth => 'Fluida';

  @override
  String get previewSmoothHint => 'Vista más ligera, reproducción estable';

  @override
  String get previewBalanced => 'Equilibrada';

  @override
  String get previewBalancedHint => 'Un término medio';

  @override
  String get previewSharp => 'Nítida';

  @override
  String get previewSharpHint => 'Todo el detalle, puede ir a tirones';

  @override
  String get previewNote =>
      'Las exportaciones siempre usan la calidad completa.';

  @override
  String get language => 'Idioma';

  @override
  String get systemLanguage => 'Idioma del teléfono';

  @override
  String get storage => 'Almacenamiento';

  @override
  String get storageProxies => 'Vistas previas de vídeo';

  @override
  String get storageThumbnails => 'Miniaturas';

  @override
  String get storageAudio => 'Audio descodificado';

  @override
  String get storageExports => 'Exportaciones terminadas';

  @override
  String get storageIncoming => 'Archivos recibidos';

  @override
  String get storageNote => 'Todo esto se vuelve a crear cuando hace falta.';

  @override
  String get clear => 'Borrar';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get shareDiagnostics => 'Compartir diagnóstico';

  @override
  String get diagnosticsNote =>
      'Nada sale de tu teléfono salvo que lo compartas.';

  @override
  String get about => 'Acerca de';

  @override
  String get licenses => 'Licencias de código abierto';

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
}
