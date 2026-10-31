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
  String get undo => 'Deshacer';

  @override
  String undoNamed(String action) {
    return 'Deshacer $action';
  }

  @override
  String get redo => 'Rehacer';

  @override
  String get previousFrame => 'Fotograma anterior';

  @override
  String get nextFrame => 'Fotograma siguiente';

  @override
  String get play => 'Reproducir';

  @override
  String get pause => 'Pausar';

  @override
  String get zoomIn => 'Acercar';

  @override
  String get zoomOut => 'Alejar';

  @override
  String get timelineAddMedia => 'Añadir medios';

  @override
  String get timelineAddMusic => 'Añadir música';

  @override
  String get timelineLabel => 'Línea de tiempo';

  @override
  String get timelineHint =>
      'Toca un clip para seleccionarlo, arrastra para desplazarte';

  @override
  String get canvasLabel => 'Lienzo';

  @override
  String get canvasHint =>
      'Toca una capa para seleccionarla, arrastra para moverla';

  @override
  String get edit => 'Editar';

  @override
  String get rotateAndScale => 'Rotar y escalar';

  @override
  String get showThisPage => 'Mostrar esta página';

  @override
  String get showEverySection => 'Mostrar todas las secciones';

  @override
  String get selectALayer => 'Selecciona una capa';

  @override
  String get scale => 'Escala';

  @override
  String get rotation => 'Rotación';

  @override
  String get opacity => 'Opacidad';

  @override
  String get colour => 'Color';

  @override
  String get styleCorners => 'Esquinas';

  @override
  String get styleFont => 'Fuente';

  @override
  String get styleRegular => 'Normal';

  @override
  String get styleBold => 'Negrita';

  @override
  String get alignLeft => 'Izquierda';

  @override
  String get alignCentre => 'Centro';

  @override
  String get alignRight => 'Derecha';

  @override
  String get alignJustify => 'Justificar';

  @override
  String get styleSpacing => 'Espaciado';

  @override
  String get styleLines => 'Interlineado';

  @override
  String get styleFill => 'Relleno';

  @override
  String get fillNone => 'Ninguno';

  @override
  String get fillSolid => 'Sólido';

  @override
  String get fillLinear => 'Lineal';

  @override
  String get fillRadial => 'Radial';

  @override
  String get fillSweep => 'Cónico';

  @override
  String get gradientFrom => 'Desde';

  @override
  String get gradientTo => 'Hasta';

  @override
  String get styleOutline => 'Contorno';

  @override
  String get strokeInside => 'Dentro';

  @override
  String get strokeCentre => 'Centro';

  @override
  String get strokeOutside => 'Fuera';

  @override
  String get styleDashed => 'Discontinuo';

  @override
  String get trimFrom => 'Recortar desde';

  @override
  String get trimTo => 'Recortar hasta';

  @override
  String get styleShadow => 'Sombra';

  @override
  String get styleBlur => 'Desenfoque';

  @override
  String get styleDistance => 'Distancia';

  @override
  String get styleGlow => 'Resplandor';

  @override
  String get styleRadius => 'Radio';

  @override
  String get styleStrength => 'Intensidad';

  @override
  String get styleBorder => 'Borde';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'Profundidad';

  @override
  String get composeTiltX => 'Inclinación X';

  @override
  String get composeTiltY => 'Inclinación Y';

  @override
  String get cameraPerspective => 'Perspectiva';

  @override
  String get cameraFlat => 'Plana';

  @override
  String get cameraLens => 'Lente';

  @override
  String get cameraFog => 'Niebla';

  @override
  String get cameraFogFar => 'Niebla lejana';

  @override
  String get cameraDepthOfField => 'Profundidad de campo';

  @override
  String get cameraFocus => 'Enfoque';

  @override
  String get retimeOff => 'No';

  @override
  String get retimeStretch => 'Estirar';

  @override
  String get retimeFreezeEnd => 'Congelar final';

  @override
  String get retimeLoop => 'Bucle';

  @override
  String get retimeLoopToFit => 'Bucle hasta llenar';

  @override
  String get retimePlayOnce => 'Una vez';

  @override
  String get groupPassThrough => 'Transparente';

  @override
  String get groupIsolated => 'Aislado';

  @override
  String get groupFixedSize => 'Tamaño fijo';

  @override
  String get groupFillClip => 'Rellenar clip';

  @override
  String get groupShowBackground => 'Mostrar fondo';

  @override
  String get composeTiming => 'Tiempo';

  @override
  String get composeSpeed => 'Velocidad';

  @override
  String get clipReverse => 'Invertir';

  @override
  String get clipLoop => 'Bucle';

  @override
  String get clipFreezeFrame => 'Congelar fotograma';

  @override
  String get clipTimeRemap => 'Remapear tiempo';

  @override
  String get clipShows => 'Muestra';

  @override
  String get textAnimation => 'Animación de texto';

  @override
  String get addTextAnimation => 'Añadir animación de texto';

  @override
  String get textAnimator => 'Animador';

  @override
  String get animatorAmount => 'Cantidad';

  @override
  String get animatorTypewriter => 'Máquina de escribir';

  @override
  String get animatorFadeUp => 'Aparecer subiendo';

  @override
  String get animatorPopWords => 'Palabras saltando';

  @override
  String get animatorWave => 'Ola';

  @override
  String get animatorScramble => 'Revuelto';

  @override
  String get followLayer => 'Seguir capa';

  @override
  String get none => 'Ninguno';

  @override
  String get motionShake => 'Sacudida';

  @override
  String get shakeTwist => 'Giro';

  @override
  String get shakeSettle => 'Calma (s)';

  @override
  String get followPath => 'Seguir trazado';

  @override
  String get followOrient => 'Girar con el trazado';

  @override
  String get followAlong => 'Posición';

  @override
  String get morphInto => 'Transformar en';

  @override
  String get morph => 'Transformación';

  @override
  String get blendNormal => 'Normal';

  @override
  String get blendDarken => 'Oscurecer';

  @override
  String get blendMultiply => 'Multiplicar';

  @override
  String get blendColorBurn => 'Subexponer color';

  @override
  String get blendLinearBurn => 'Subexposición lineal';

  @override
  String get blendDarkerColor => 'Color más oscuro';

  @override
  String get blendLighten => 'Aclarar';

  @override
  String get blendScreen => 'Trama';

  @override
  String get blendColorDodge => 'Sobreexponer color';

  @override
  String get blendLinearDodge => 'Sobreexposición lineal';

  @override
  String get blendLighterColor => 'Color más claro';

  @override
  String get blendOverlay => 'Superponer';

  @override
  String get blendSoftLight => 'Luz suave';

  @override
  String get blendHardLight => 'Luz fuerte';

  @override
  String get blendVividLight => 'Luz intensa';

  @override
  String get blendLinearLight => 'Luz lineal';

  @override
  String get blendPinLight => 'Luz focal';

  @override
  String get blendHardMix => 'Mezcla definida';

  @override
  String get blendDifference => 'Diferencia';

  @override
  String get blendExclusion => 'Exclusión';

  @override
  String get blendSubtract => 'Restar';

  @override
  String get blendDivide => 'Dividir';

  @override
  String get blendHue => 'Tono';

  @override
  String get blendSaturation => 'Saturación';

  @override
  String get blendColor => 'Color';

  @override
  String get blendLuminosity => 'Luminosidad';

  @override
  String get blendMask => 'Máscara';

  @override
  String get blendCutout => 'Recorte';

  @override
  String get blendIntersect => 'Intersección';

  @override
  String get fxBlend => 'Fusión';

  @override
  String get fxClipToBelow => 'Recortar a la capa inferior';

  @override
  String fxEffectsCount(int n) {
    return 'EFECTOS · $n';
  }

  @override
  String get fxAddEffect => 'Añadir efecto';

  @override
  String get fxTurnOff => 'Desactivar';

  @override
  String get fxTurnOn => 'Activar';

  @override
  String get fxMoveUp => 'Subir';

  @override
  String get fxMoveDown => 'Bajar';

  @override
  String get fxFold => 'Plegar';

  @override
  String get fxShowSettings => 'Mostrar ajustes';

  @override
  String get addExpression => 'Añadir expresión';

  @override
  String get editExpression => 'Editar expresión';

  @override
  String get addKeyframe => 'Añadir fotograma clave';

  @override
  String get removeKeyframe => 'Quitar fotograma clave';

  @override
  String get fxChooseCube => 'Elegir archivo .cube';

  @override
  String get fxReplaceCube => 'Reemplazar archivo .cube';

  @override
  String fxSearchEffects(int n) {
    return 'Buscar entre $n efectos';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\nvista previa en vivo';
  }

  @override
  String exprTitle(String label) {
    return 'Expresión · $label';
  }

  @override
  String get exprWiggle => 'Vibración';

  @override
  String get exprShake => 'Sacudida';

  @override
  String get exprLoop => 'Bucle';

  @override
  String get exprPingPong => 'Ping-pong';

  @override
  String get exprSpin => 'Giro';

  @override
  String get exprPulse => 'Pulso';

  @override
  String get exprClamp => 'Limitar';

  @override
  String get exprApply => 'Aplicar';

  @override
  String get fontsTitle => 'Fuentes';

  @override
  String get importFontFile => 'Importar un archivo de fuente';

  @override
  String get searchFonts => 'Buscar fuentes';

  @override
  String get fontsOnDevice => 'En este dispositivo';

  @override
  String get fontBuiltIn => 'Integrada';

  @override
  String get fontImported => 'Importada';

  @override
  String fontDownloadFailed(String family, String error) {
    return 'No se pudo descargar $family: $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return 'No se pudo importar $name: $error';
  }

  @override
  String get shapesTitle => 'Formas';

  @override
  String get shapeFilled => 'Relleno';

  @override
  String get shapeRectangle => 'Rectángulo';

  @override
  String get shapeRounded => 'Redondeado';

  @override
  String get shapeEllipse => 'Elipse';

  @override
  String get pickFromCanvas => 'Tomar del lienzo';

  @override
  String get coloursInProject => 'En este proyecto';

  @override
  String get coloursSaved => 'Guardados';

  @override
  String get saveColour => 'Guardar color';

  @override
  String get resetValue => 'Restablecer';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n s';
  }

  @override
  String get widthByHeight => 'An × Al';

  @override
  String get widthShort => 'An';

  @override
  String get heightShort => 'Al';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'fps';

  @override
  String get gifAsStill =>
      'Los GIF se importan como imagen fija: el primer fotograma';

  @override
  String get renameLayer => 'Renombrar capa';

  @override
  String get layerShow => 'Mostrar capa';

  @override
  String get layerHide => 'Ocultar capa';

  @override
  String get layerReorder => 'Arrastra para reordenar';

  @override
  String get layersNewOnTop => 'Las capas nuevas aparecen arriba';

  @override
  String get previousKeyframe => 'Fotograma clave anterior';

  @override
  String get nextKeyframe => 'Siguiente fotograma clave';

  @override
  String get loopOn => 'Bucle activado';

  @override
  String get loopOff => 'Bucle desactivado';

  @override
  String get more => 'Más';

  @override
  String get toolTransform => 'Transformar';

  @override
  String get toolFill => 'Color';

  @override
  String get toolOutline => 'Contorno';

  @override
  String get toolBlend => 'Fusión';

  @override
  String get toolLayer => 'Capa';

  @override
  String get bringForward => 'Traer adelante';

  @override
  String get sendBackward => 'Enviar atrás';

  @override
  String get bringToFront => 'Traer al frente';

  @override
  String get sendToBack => 'Enviar al fondo';

  @override
  String get layerVisible => 'Mostrar';

  @override
  String get fullScreen => 'Pantalla completa';

  @override
  String get exitFullScreen => 'Salir de pantalla completa';

  @override
  String get trMove => 'Mover';

  @override
  String get trRotate => 'Girar';

  @override
  String get trSkew => 'Sesgar';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'Controles';

  @override
  String get trMovePad => 'Panel de movimiento: arrastra para mover la capa';

  @override
  String get trMoveHint => 'Arrastra para mover · 2 dedos = preciso';

  @override
  String get trSnap => 'Ajustar';

  @override
  String get trSnap15 => 'Ajustar 15°';

  @override
  String get trReset => 'Restablecer';

  @override
  String get trFlat => 'Plano';

  @override
  String get trFit => 'Ajustar';

  @override
  String get trFill => 'Llenar';

  @override
  String get trFlip => 'Voltear';

  @override
  String get trLink => 'Mantener ancho y alto vinculados';

  @override
  String get trSkewX => 'Sesgo X';

  @override
  String get trSkewY => 'Sesgo Y';

  @override
  String get trTiltPad =>
      'Panel de inclinación: arrastra para inclinar la capa en 3D';

  @override
  String get trTiltHint => '↔ Inclinar Y · ↕ Inclinar X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns vueltas',
      one: '1 vuelta',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'Suavizado';

  @override
  String easeInto(int index, int count) {
    return 'Hacia el fotograma clave $index de $count';
  }

  @override
  String get easeNeedsTwo =>
      'Añade un segundo fotograma clave para dar forma al recorrido entre ellos.';

  @override
  String get easePlaySegment => 'Reproducir este tramo';

  @override
  String get easeApplyAll => 'Aplicar a todos los fotogramas clave';

  @override
  String get easeCopy => 'Copiar suavizado';

  @override
  String get easePaste => 'Pegar suavizado';

  @override
  String get easeMirror => 'Invertir';

  @override
  String get easeCurve => 'Curva';

  @override
  String get easeSpring => 'Resorte';

  @override
  String get easeSteps => 'Pasos';

  @override
  String get easeHold => 'Mantener';

  @override
  String get easeBounce => 'Rebote';

  @override
  String get easeElastic => 'Elástico';

  @override
  String get easeSwing => 'Vaivén';

  @override
  String get easeWiggle => 'Temblor';

  @override
  String get easeLinear => 'Lineal';

  @override
  String get easeIn => 'Entrada suave';

  @override
  String get easeOut => 'Salida suave';

  @override
  String get easeInOut => 'Entrada y salida suaves';

  @override
  String get easeGraph =>
      'Curva de suavizado: arrastra los tiradores para cambiarla';

  @override
  String get easeBounces => 'Rebotes';

  @override
  String get easeBounciness => 'Rebote';

  @override
  String get easeOscillations => 'Oscilaciones';

  @override
  String get easeDecay => 'Amortiguación';

  @override
  String get easeAmplitude => 'Amplitud';

  @override
  String get easeCycles => 'Ciclos';

  @override
  String get easeSharpness => 'Nitidez';

  @override
  String get easeFrequency => 'Frecuencia';

  @override
  String get easeMagnitude => 'Intensidad';

  @override
  String get easeSeed => 'Semilla';

  @override
  String get easeStepCount => 'Pasos';

  @override
  String get easeSmoothing => 'Suavidad';

  @override
  String get psTitle => 'Ajustes del proyecto';

  @override
  String get psApply => 'Aplicar';

  @override
  String get psReframe => 'Al cambiar el encuadre, las capas';

  @override
  String get psKeep => 'Mantener tamaño';

  @override
  String get psSwap => 'Intercambiar ancho y alto';

  @override
  String psSummary(String length, int layers, String time) {
    return 'Duración $length · $layers capas · editado durante $time';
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
  String get timelineFit => 'Ajustar';

  @override
  String get splitHere => 'Dividir aquí';

  @override
  String get alignTop => 'Arriba';

  @override
  String get alignMiddle => 'Centro';

  @override
  String get alignBottom => 'Abajo';

  @override
  String get alignToCanvas => 'Al lienzo';

  @override
  String get alignToSelection => 'A la selección';

  @override
  String get distribute => 'Distribuir';

  @override
  String get distributeVertically => 'Distribuir verticalmente';

  @override
  String selectedCount(int count) {
    return '$count seleccionadas';
  }

  @override
  String get selectAll => 'Seleccionar todo';

  @override
  String get copyLayers => 'Copiar capas';

  @override
  String get lineUp => 'Alinear en el tiempo';

  @override
  String get selectLayers => 'Seleccionar capas…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capas',
      one: '1 capa',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'con fotogramas clave';

  @override
  String get pasteLayers => 'Pegar capas';

  @override
  String get atThePlayhead => 'en el cabezal';

  @override
  String get copyStyle => 'Copiar estilo';

  @override
  String get pasteStyle => 'Pegar estilo';

  @override
  String get pasteStyleHint => 'relleno, contorno, sombra';

  @override
  String get saveAsElement => 'Guardar como elemento';

  @override
  String get saveAsElementHint => 'úsalo en cualquier proyecto';

  @override
  String savedAsElement(String name) {
    return '“$name” guardado en tus elementos';
  }

  @override
  String get layersMenu => 'Menú de capas';

  @override
  String get canvasTools => 'Zoom y guías del lienzo';

  @override
  String get canvasGrid => 'Cuadrícula';

  @override
  String get canvasSafeAreas => 'Zonas seguras';

  @override
  String get timelineShowNames => 'Mostrar nombres de capas';

  @override
  String get timelineHideNames => 'Ocultar nombres de capas';

  @override
  String get cutBefore => 'Cortar antes';

  @override
  String get cutAfter => 'Cortar después';

  @override
  String get cutBeforeHint => 'Borra la parte anterior al cabezal';

  @override
  String get cutAfterHint => 'Borra la parte posterior al cabezal';

  @override
  String get splitThis => 'Dividir este clip';

  @override
  String get splitEveryLayer => 'Dividir todas las capas aquí';

  @override
  String get splitDone => 'Dividido en 2';

  @override
  String splitDoneMany(int count) {
    return '$count clips divididos';
  }

  @override
  String get splitOffClip => 'El cabezal no está sobre este clip.';

  @override
  String get goToClip => 'Ir al clip';

  @override
  String get inTime => 'En el tiempo';

  @override
  String get alignStarts => 'Alinear inicios';

  @override
  String get alignEnds => 'Alinear finales';

  @override
  String get splitAllHere => 'Dividir todo aquí';

  @override
  String get tipsTitle => 'Cómo se mueve la línea de tiempo';

  @override
  String get tipsCard => 'Nuevo: una línea de tiempo más fácil';

  @override
  String get tipsShow => 'Ver cómo';

  @override
  String get gotIt => 'Entendido';

  @override
  String get timelineTips => 'Consejos de la línea de tiempo';

  @override
  String get tipTap => 'Toca un clip';

  @override
  String get tipTapBody =>
      'Lo eliges: aparecen las asas naranjas, las tijeras y la barra rápida.';

  @override
  String get tipSlide => 'Desliza un clip elegido';

  @override
  String get tipSlideBody =>
      'Muévelo en el tiempo; desliza arriba o abajo para pasarlo a otra fila.';

  @override
  String get tipScroll => 'Desliza en otro sitio';

  @override
  String get tipScrollBody =>
      'Desplaza la línea de tiempo. Un clip no elegido nunca se mueve por accidente.';

  @override
  String get tipHold => 'Mantén pulsado y desliza';

  @override
  String get tipHoldBody => 'Elige cualquier clip y muévelo de una vez.';

  @override
  String get tipSelect => 'Mantén pulsado y suelta';

  @override
  String get tipSelectBody =>
      'Modo selección: marca más clips y muévelos, córtalos o alinéalos juntos.';

  @override
  String get tipTrim => 'Arrastra un asa naranja';

  @override
  String get tipTrimBody =>
      'Recorta el clip; muestra el tiempo y se ajusta al cabezal y a otros clips.';

  @override
  String get tipPinch => 'Pellizca';

  @override
  String get tipPinchBody =>
      'Acerca o aleja la línea de tiempo. Ajustar muestra todo el proyecto.';

  @override
  String get tipRow => 'Mantén una fila y desliza';

  @override
  String get tipRowBody =>
      'Mantén pulsada una parte vacía de una fila, su icono o el agarre ≡ y desliza toda la capa arriba o abajo.';

  @override
  String get tipSplit => 'Toca las tijeras';

  @override
  String get tipSplitBody =>
      'Divide el clip elegido en el cabezal. Las dos mitades quedan en la fila.';

  @override
  String get layerMoved => 'Capa movida';

  @override
  String get shapeGroupRecent => 'Recientes';

  @override
  String get shapeGroupBasic => 'Básicas';

  @override
  String get shapeGroupArrows => 'Líneas y flechas';

  @override
  String get shapeGroupCallouts => 'Bocadillos';

  @override
  String get shapeGroupSymbols => 'Símbolos';

  @override
  String get shapeGroupNature => 'Naturaleza';

  @override
  String get shapeGroupObjects => 'Objetos';

  @override
  String get shapeGroupPeople => 'Personas y manos';

  @override
  String get shapeGroupDecor => 'Insignias y adornos';

  @override
  String get shapeSearchHint => 'Busca formas: corazón, flecha, insignia…';

  @override
  String get shapeNoResults => 'Ninguna forma coincide. Prueba otra palabra.';

  @override
  String shapeHandle(String param) {
    return 'Remodelar: arrastra para cambiar $param';
  }

  @override
  String get changeShape => 'Cambiar forma';

  @override
  String get toolShape => 'Forma';

  @override
  String get fxLookGlowUp => 'Brillo';

  @override
  String get fxLookGlitchWorld => 'Mundo glitch';

  @override
  String get fxLookRetroWave => 'Ola retro';

  @override
  String get fxLookMovieLooks => 'Cine';

  @override
  String get fxLookFireSmoke => 'Fuego y humo';

  @override
  String get fxLookGalaxyStars => 'Galaxia y estrellas';

  @override
  String get fxLookLensFlares => 'Destellos';

  @override
  String get fxLookKaleidoscope => 'Caleidoscopio';

  @override
  String get fxLookNorthernLights => 'Auroras';

  @override
  String get fxLookWaterRipples => 'Ondas de agua';

  @override
  String get fxLookLiquidFlow => 'Flujo líquido';

  @override
  String get fxLookHeatVision => 'Visión térmica';

  @override
  String get fxLookMirrorSplit => 'Espejo dividido';

  @override
  String get fxLookPixelKingdom => 'Reino píxel';

  @override
  String get fxLookComicDots => 'Puntos de cómic';

  @override
  String get fxLookStainedGlass => 'Vitral';

  @override
  String get fxLookGodRays => 'Rayos de luz';

  @override
  String get fxLookSpeedBlur => 'Desenfoque de velocidad';

  @override
  String get fxLookPrismLight => 'Luz de prisma';

  @override
  String get fxLookGlitterShine => 'Brillo de purpurina';

  @override
  String get fxGroupBlur => 'Desenfoque';

  @override
  String get fxGroupColor => 'Color';

  @override
  String get fxGroupDistort => 'Distorsión';

  @override
  String get fxGroupGenerate => 'Generar';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'Dibujo y bordes';

  @override
  String get fxGroupStylize => 'Estilo y luz';

  @override
  String get fxGroupTransform => 'Mover y sacudir';

  @override
  String get fxGroupMatte => 'Mate y opacidad';

  @override
  String get fxGroupText => 'Texto';

  @override
  String get fxGroupRepeat => 'Repetir';

  @override
  String get fxGroupTime => 'Tiempo';

  @override
  String get fxGroupTransition => 'Transición';

  @override
  String get fxGroupOther => 'Más';

  @override
  String get fxTabLooks => 'Looks';

  @override
  String get fxTabCategories => 'Categorías';

  @override
  String get fxTabFavourites => 'Favoritos';

  @override
  String get fxTabRecent => 'Recientes';

  @override
  String get fxPopular => 'Populares';

  @override
  String get fxLooksHint => 'Looks · toca para abrir';

  @override
  String get fxHeavy => 'Pesado';

  @override
  String get fxFilterText => 'Para texto';

  @override
  String get fxFilterLight => 'Solo ligeros';

  @override
  String get fxNoFavourites => 'Toca ★ en un efecto para guardarlo aquí.';

  @override
  String get fxNoRecent => 'Los efectos que añadas aparecen aquí.';

  @override
  String get fxFavourite => 'Favorito';

  @override
  String fxResults(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n resultados',
      one: '1 resultado',
    );
    return '$_temp0';
  }

  @override
  String fxAlsoMatching(String words) {
    return 'también: $words';
  }

  @override
  String get fxEssentials => 'Esenciales';

  @override
  String fxAllSettings(int n) {
    return 'Todos los ajustes · $n';
  }

  @override
  String get fxSolo => 'Solo (solo este)';

  @override
  String get fxCopyEffect => 'Copiar efecto';

  @override
  String get fxResetSettings => 'Restablecer ajustes';

  @override
  String get fxPasteEffects => 'Pegar efectos';
}
