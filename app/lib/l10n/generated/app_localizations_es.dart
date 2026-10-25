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
  String get navHome => 'Inicio';

  @override
  String get navProjects => 'Proyectos';

  @override
  String get navTemplates => 'Plantillas';

  @override
  String get comingSoon => 'Llega en esta actualización';

  @override
  String get quickStart => 'Inicio rápido';

  @override
  String get recent => 'Recientes';

  @override
  String get viewAll => 'Ver todo';

  @override
  String get recentEmpty => 'Tus proyectos aparecerán aquí';

  @override
  String get justNow => 'Ahora mismo';

  @override
  String minutesAgo(int n) {
    return 'Hace $n min';
  }

  @override
  String hoursAgo(int n) {
    return 'Hace $n h';
  }

  @override
  String get yesterday => 'Ayer';

  @override
  String daysAgo(int n) {
    return 'Hace $n días';
  }

  @override
  String fps(int n) {
    return '$n fps';
  }

  @override
  String get search => 'Buscar';

  @override
  String get importProject => 'Importar un archivo de proyecto';

  @override
  String get rename => 'Renombrar';

  @override
  String get open => 'Abrir';

  @override
  String get renameTitle => 'Renombrar proyecto';

  @override
  String get name => 'Nombre';

  @override
  String get save => 'Guardar';

  @override
  String get today => 'Hoy';

  @override
  String get thisWeek => 'Esta semana';

  @override
  String get earlier => 'Anteriores';

  @override
  String get groups => 'Grupos';

  @override
  String get elements => 'Elementos';

  @override
  String get sortRecent => 'Recientes';

  @override
  String get sortName => 'Nombre';

  @override
  String get sortLength => 'Duración';

  @override
  String sortBy(String order) {
    return 'Orden: $order';
  }

  @override
  String get importShort => 'Importar';

  @override
  String get searchProjects => 'Buscar proyectos y grupos';

  @override
  String get noGroups => 'Aún no hay grupos';

  @override
  String get noGroupsHint =>
      'Agrupa proyectos para tener juntos clientes, series o trabajos de clase.';

  @override
  String get noElements => 'Aún no hay elementos';

  @override
  String get noElementsHint =>
      'Los elementos son piezas reutilizables —una cortinilla con logo, un rótulo— que insertas en tus proyectos.';

  @override
  String get newGroup => 'Nuevo grupo';

  @override
  String projectsInGroup(int n) {
    return '$n proyectos';
  }

  @override
  String get newInGroup => 'Nuevo en el grupo';

  @override
  String get moveToGroup => 'Mover a un grupo';

  @override
  String get noGroup => 'Sin grupo';

  @override
  String get renameGroup => 'Renombrar grupo';

  @override
  String get deleteGroup => 'Eliminar grupo';

  @override
  String deleteGroupTitle(String name) {
    return '¿Eliminar el grupo “$name”?';
  }

  @override
  String get deleteGroupBody =>
      'Sus proyectos se conservan; solo salen del grupo.';

  @override
  String get groupName => 'Nombre del grupo';

  @override
  String get all => 'Todo';

  @override
  String get searchHint =>
      'Busca en títulos, nombres de grupo y formatos como 9:16.';

  @override
  String noMatches(String query) {
    return 'Nada coincide con “$query”';
  }

  @override
  String get newElement => 'Nuevo elemento';

  @override
  String get templatesHint => 'Empieza con un proyecto ya hecho y hazlo tuyo.';

  @override
  String get modeProject => 'Proyecto';

  @override
  String get modeElement => 'Elemento';

  @override
  String get frame => 'Formato';

  @override
  String get resolution => 'Resolución';

  @override
  String get background => 'Fondo';

  @override
  String get saveToGroup => 'Guardar en un grupo';

  @override
  String get createProjectButton => 'Crear proyecto';

  @override
  String get createElementButton => 'Crear elemento';

  @override
  String get frameStory => 'Historia';

  @override
  String get frameVideo => 'Vídeo';

  @override
  String get frameFeed => 'Feed';

  @override
  String get frameSquare => 'Cuadrado';

  @override
  String get frameClassic => 'Clásico';

  @override
  String get frameCinema => 'Cine';

  @override
  String get frameCustom => 'Personalizado';

  @override
  String untitledOn(String date) {
    return 'Sin título · $date';
  }

  @override
  String elementN(int n) {
    return 'Elemento $n';
  }

  @override
  String get elementWhere =>
      'Se guarda en Proyectos → Elementos y en Añadir → Mis elementos del editor. Empieza con 5 s.';

  @override
  String ratioLocked(String ratio) {
    return 'Proporción bloqueada · $ratio';
  }

  @override
  String get ratioFree => 'Proporción libre';

  @override
  String evenMax(int max) {
    return 'Números pares · máx. $max';
  }

  @override
  String get colorBlack => 'Negro';

  @override
  String get colorWhite => 'Blanco';

  @override
  String get colorGrey => 'Gris';

  @override
  String get colorOrange => 'Naranja';

  @override
  String get colorTransparent => 'Transparente';

  @override
  String get colorCustom => 'Color personalizado';

  @override
  String customSize(int width, int height) {
    return 'Personalizado · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'Bloquear la proporción';

  @override
  String get swapOrientation => 'Cambiar entre vertical y horizontal';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (nuevo)';
  }

  @override
  String get width => 'Ancho';

  @override
  String get height => 'Alto';

  @override
  String get add => 'Añadir';

  @override
  String get swipeForMore => 'desliza para ver más →';

  @override
  String get addMedia => 'Multimedia';

  @override
  String get addText => 'Texto';

  @override
  String get addShape => 'Forma';

  @override
  String get addAudio => 'Audio';

  @override
  String get addDraw => 'Dibujo';

  @override
  String get addPen => 'Pluma';

  @override
  String get addElements => 'Elementos';

  @override
  String get addCamera => 'Cámara';

  @override
  String get addNull => 'Nulo';

  @override
  String get addAdjustment => 'Ajuste';

  @override
  String get split => 'Dividir';

  @override
  String get group => 'Agrupar';

  @override
  String get ungroup => 'Desagrupar';

  @override
  String get points => 'Puntos';

  @override
  String get deselect => 'Deseleccionar';

  @override
  String layersSelected(int n) {
    return '$n capas';
  }

  @override
  String get propTransform => 'Transformar y 3D';

  @override
  String get propFill => 'Relleno y color';

  @override
  String get propOutline => 'Contorno y sombra';

  @override
  String get propText => 'Texto';

  @override
  String get propSpeed => 'Velocidad y volumen';

  @override
  String get propVolume => 'Volumen';

  @override
  String get propCamera => 'Cámara';

  @override
  String get propBlend => 'Fusión y recorte';

  @override
  String get propMotion => 'Movimiento';

  @override
  String get propEffects => 'Efectos';

  @override
  String get autoKey => 'Clave automática';

  @override
  String get noElementsToInsert =>
      'Aún no hay elementos. Crea uno en Nuevo proyecto → Elemento.';

  @override
  String get done => 'Listo';

  @override
  String get penMode => 'Pluma';

  @override
  String get penEditMode => 'Pluma · editar puntos';

  @override
  String get drawMode => 'Dibujo';

  @override
  String get penHint =>
      'Toca para añadir puntos, arrastra para curvar y toca el primer punto para cerrar.';

  @override
  String get penEditHint => 'Arrastra los puntos y los tiradores.';

  @override
  String get undoPoint => 'Quitar el último punto';

  @override
  String get precisionPad => 'Desliza aquí para ajustar el último punto';

  @override
  String get brushSize => 'Tamaño';

  @override
  String get brushPen => 'Pluma';

  @override
  String get brushBrush => 'Pincel';

  @override
  String get brushMarker => 'Rotulador';

  @override
  String get brushEraser => 'Borrador';

  @override
  String get textMode => 'Texto';

  @override
  String get defaultFont => 'Predeterminada';

  @override
  String get textSize => 'Tamaño';

  @override
  String get textColour => 'Color del texto';

  @override
  String get alignment => 'Alineación';

  @override
  String get photosVideos => 'Fotos y vídeos';

  @override
  String get photosVideosHint => 'Tu galería, sin permisos extra';

  @override
  String get filesSource => 'Archivos';

  @override
  String get filesHint =>
      'ProRes, GIF, secuencias PNG y carpetas de otras apps';

  @override
  String get mediaNote =>
      'El nuevo contenido se añade en su propia pista en el cabezal.';

  @override
  String get myElements => 'Mis elementos';

  @override
  String get newElementHint => 'Crea uno en Nuevo proyecto → Elemento.';

  @override
  String get kindFrame => 'Fotograma';

  @override
  String get kindPackage => 'Paquete';

  @override
  String get advanced => 'Avanzado';

  @override
  String get container => 'Contenedor';

  @override
  String get encoder => 'Codificador';

  @override
  String get encoderAuto => 'Automático';

  @override
  String get encoderHardware => 'Hardware';

  @override
  String get encoderSoftware => 'Software';

  @override
  String get needsWebm => 'Requiere WebM · VP9';

  @override
  String get notOnThisPhone => 'No disponible en este teléfono';

  @override
  String aboutSize(String size) {
    return '≈ $size';
  }

  @override
  String aboutTime(String time) {
    return '≈ $time para exportar';
  }

  @override
  String freeSpace(String size) {
    return '$size libres';
  }

  @override
  String get presets => 'Ajustes predefinidos';

  @override
  String get lastUsed => 'Último usado';

  @override
  String get saveCurrent => 'Guardar actual';

  @override
  String get presetName => 'Nombre del ajuste';

  @override
  String exportKind(String kind) {
    return 'Exportar $kind';
  }

  @override
  String get exporting => 'Exportando';

  @override
  String get frames => 'fotogramas';

  @override
  String get speed => 'velocidad';

  @override
  String get timeLeft => 'restante';

  @override
  String get soFar => 'hasta ahora';

  @override
  String get stageRender => 'Renderizar';

  @override
  String get stageEncode => 'Codificar';

  @override
  String get stageAudio => 'Audio';

  @override
  String get stagePackage => 'Empaquetar';

  @override
  String get stageVerify => 'Verificar';

  @override
  String get leaveHint =>
      'Puedes salir de motionZ: sigue trabajando y te avisa cuando termine.';

  @override
  String get holdToCancel => 'Mantén pulsado para cancelar';

  @override
  String get turbo => 'Turbo';

  @override
  String get turboHint =>
      'Oculta la vista previa en directo para exportar más rápido';

  @override
  String get doneTitle => 'Listo';

  @override
  String exportedIn(String time) {
    return 'Exportado en $time';
  }

  @override
  String get exportAgainAs => 'Exportar de nuevo como';

  @override
  String get backToEditor => 'Volver al editor';

  @override
  String failedAt(int percent) {
    return 'Se detuvo en el $percent%';
  }

  @override
  String get projectSafe => 'Tu proyecto está a salvo: no se ha cambiado nada.';

  @override
  String get fixSoftware => 'Prueba el codificador por software';

  @override
  String get fixSoftwareHint =>
      'Más lento, pero funciona en cualquier teléfono';

  @override
  String get fixLower => 'Bajar a 1080p';

  @override
  String get fixLowerHint => 'El mismo códec, menos píxeles';

  @override
  String get fixH264 => 'Cambiar a H.264';

  @override
  String get fixH264Hint => 'El códec más compatible';

  @override
  String get fixFreeSpace => 'Liberar espacio';

  @override
  String get fixFreeSpaceHint =>
      'Borra las cachés en Ajustes y vuelve a intentarlo';

  @override
  String get fixTryAgain => 'Reintentar';

  @override
  String get fixTryAgainHint => 'Mismos ajustes';

  @override
  String get whyFailed => 'Por qué se detuvo';

  @override
  String get tryThese => 'Prueba una de estas opciones';

  @override
  String get defaultFormat => 'Formato predeterminado';

  @override
  String get saveDefault => 'Guardar como predeterminado';

  @override
  String get yourStudio => 'Tu estudio';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects proyectos · $elements elementos';
  }

  @override
  String get appearance => 'Apariencia';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get keepEditorDark => 'Mantener el editor oscuro';

  @override
  String get keepEditorDarkHint =>
      'Los colores del lienzo se ven más fieles sobre oscuro';

  @override
  String get reduceMotion => 'Reducir movimiento';

  @override
  String get reduceMotionHint => 'Menos rebotes, sin paralaje';

  @override
  String get editorSection => 'Editor';

  @override
  String get newProjects => 'Nuevos proyectos';

  @override
  String get rememberLastUsed => 'Empezar con el último formato usado';

  @override
  String get rememberLastUsedHint =>
      'Si no, el formato predeterminado de abajo';

  @override
  String get clearAll => 'Borrar todo';

  @override
  String storageUsed(String size) {
    return '$size de cachés';
  }

  @override
  String get help => 'Ayuda';

  @override
  String get sendFeedback => 'Enviar comentarios';

  @override
  String get sendFeedbackHint => 'Ideas, errores, lo que sea';

  @override
  String get privacyTerms => 'Privacidad y términos';

  @override
  String get privacyTermsHint =>
      'Resumen: tus proyectos nunca salen de tu teléfono';

  @override
  String get privacy => 'Privacidad';

  @override
  String get terms => 'Términos';

  @override
  String get draft => 'BORRADOR';

  @override
  String get followUs => 'Síguenos';

  @override
  String version(String version) {
    return 'Versión $version';
  }

  @override
  String get replayIntro => 'Ver la introducción otra vez';

  @override
  String get feedbackTitle => 'Comentarios';

  @override
  String get feedbackKind => '¿De qué se trata?';

  @override
  String get feedbackIdea => 'Idea';

  @override
  String get feedbackBug => 'Error';

  @override
  String get feedbackOther => 'Otro';

  @override
  String get feedbackHint => 'Cuéntanos qué pasó o qué te gustaría…';

  @override
  String get includeDiagnostics => 'Incluir datos del dispositivo';

  @override
  String get includeDiagnosticsHint =>
      'Versión de Android, GPU y memoria; ni proyectos ni multimedia';

  @override
  String get send => 'Enviar';

  @override
  String get noEmailApp => 'No se encontró ninguna app de correo';

  @override
  String get privacySummary =>
      'motionZ funciona sin conexión. Sin cuenta, sin anuncios, sin rastreo. Tus proyectos, archivos multimedia y exportaciones se quedan en este dispositivo salvo que los compartas.';

  @override
  String get introTitle => 'Motion, hecho en tu teléfono';

  @override
  String get introBody =>
      'Fotogramas clave, efectos, texto y exportación en 4K: todo un estudio de animación en tu bolsillo. Mueve las herramientas con el dedo.';

  @override
  String get introStart => 'Empezar a crear';

  @override
  String get introSkip => 'Omitir';

  @override
  String get toolKeyframes => 'Fotogramas clave';

  @override
  String get toolEffects => 'Efectos';

  @override
  String get toolMasks => 'Máscaras';

  @override
  String get toolExport4k => 'Exportar en 4K';

  @override
  String get toolCurves => 'Curvas';

  @override
  String get toolScripting => 'Scripts';

  @override
  String get interfaceScale => 'Escala de la interfaz';

  @override
  String get interfaceScaleHint =>
      'Haz todo más grande o más pequeño. Suelta para aplicar.';

  @override
  String get interfaceScaleReset => 'Restablecer';

  @override
  String get yourTemplates => 'Tus plantillas';

  @override
  String get yourTemplatesHint =>
      'Proyectos que importaste o guardaste. Toca uno para empezar un proyecto nuevo a partir de él.';

  @override
  String get noTemplates => 'Aún no hay plantillas';

  @override
  String get noTemplatesHint =>
      'Importa un archivo .mzp que alguien compartió contigo, o guarda uno de tus proyectos como plantilla desde su menú •••.';

  @override
  String get importMzp => 'Importar .mzp';

  @override
  String get importMzpHint => 'Solo archivos de motionZ';

  @override
  String get uploadXml => 'Subir archivo XML';

  @override
  String get uploadXmlHint => 'Se convierte a .mzp';

  @override
  String get comingSoonBadge => 'PRONTO';

  @override
  String get xmlComingSoon => 'La importación de XML llegará pronto';

  @override
  String get templatesAll => 'Todas';

  @override
  String get templatesImported => 'Importadas';

  @override
  String get templatesSaved => 'Guardadas';

  @override
  String get recentlyAdded => 'Añadidas recientemente';

  @override
  String templateImportedWhen(String when) {
    return 'Importada · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'Guardada · de $title';
  }

  @override
  String templateSavedWhen(String when) {
    return 'Guardada · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name se añadió a tus plantillas';
  }

  @override
  String get useTemplate => 'Usar';

  @override
  String get notMzpTitle => 'No es un archivo de motionZ';

  @override
  String notMzpBody(String name) {
    return '“$name” no es un paquete .mzp, así que no se puede importar. Aquí solo funcionan los archivos .mzp exportados desde motionZ.';
  }

  @override
  String get chooseAnother => 'Elegir otro';

  @override
  String get newProjectFromTemplate => 'Empezar un proyecto nuevo con ella';

  @override
  String get shareMzp => 'Compartir archivo .mzp';

  @override
  String get removeFromLibrary => 'Quitar de la biblioteca';

  @override
  String get removeFromLibraryHint =>
      'Los proyectos que hiciste con ella se quedan como están';

  @override
  String removeTemplateTitle(String name) {
    return '¿Quitar “$name” de tus plantillas?';
  }

  @override
  String get remove => 'Quitar';

  @override
  String get saveAsTemplate => 'Guardar como plantilla';

  @override
  String savedAsTemplate(String name) {
    return '$name se guardó en tus plantillas';
  }

  @override
  String get starters => 'Para empezar';

  @override
  String get searchTemplates => 'Buscar plantillas';

  @override
  String get viewTemplates => 'Ver';

  @override
  String get templatesTabEmptyHint =>
      'O guarda uno de tus proyectos como plantilla';

  @override
  String get templateTag => 'Plantilla';

  @override
  String editFailed(String reason) {
    return 'No se pudo hacer: $reason';
  }

  @override
  String get libraryLoadFailed => 'No se pudieron cargar tus proyectos';

  @override
  String get retry => 'Reintentar';

  @override
  String studioTemplates(int count) {
    return '$count plantillas';
  }

  @override
  String get templatesFilterEmpty => 'Todavía no hay ninguna';

  @override
  String get starterTitleCard => 'Título';

  @override
  String get starterStory => 'Historia';

  @override
  String get starterCards => 'Tarjetas 3D';

  @override
  String get starterLowerThird => 'Rótulo inferior';

  @override
  String copyOf(String title) {
    return '$title (copia)';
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
