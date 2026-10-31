// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'Novo projeto';

  @override
  String get importPackage => 'Importar um pacote de projeto';

  @override
  String get startFromTemplate => 'Começar com um modelo';

  @override
  String get noProjects => 'Ainda não há projetos';

  @override
  String get noProjectsHint => 'Toque em “Novo projeto” para começar.';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get sharePackage => 'Compartilhar como pacote';

  @override
  String get delete => 'Excluir';

  @override
  String deleteTitle(String title) {
    return 'Excluir “$title”?';
  }

  @override
  String get cannotUndo => 'Não é possível desfazer.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get notAPackage => 'Esse arquivo não é um pacote do motionZ';

  @override
  String packageFailed(String error) {
    return 'Não foi possível empacotar o projeto: $error';
  }

  @override
  String get settings => 'Configurações';

  @override
  String get export => 'Exportar';

  @override
  String get kindVideo => 'Vídeo';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'Imagem';

  @override
  String get kindFrames => 'Quadros PNG';

  @override
  String get kindAudio => 'Áudio';

  @override
  String get format => 'Formato';

  @override
  String get codec => 'Codec';

  @override
  String get quality => 'Qualidade';

  @override
  String get qualityStandard => 'Padrão';

  @override
  String get qualityHigh => 'Alta';

  @override
  String get qualityMaster => 'Máster';

  @override
  String get tenBit => '10 bits (degradês mais suaves)';

  @override
  String get colours => 'Cores';

  @override
  String get gifGlobal => 'Uma paleta para todos os quadros (menor)';

  @override
  String get gifDither => 'Pontilhado (degradês mais suaves)';

  @override
  String get loopForever => 'Repetir sempre';

  @override
  String get imageAtPlayhead => 'Imagem na agulha';

  @override
  String get audioFormat => 'Formato de áudio';

  @override
  String get audioAac => 'AAC (pequeno)';

  @override
  String get audioFlac => 'FLAC (sem perdas)';

  @override
  String get size => 'Tamanho';

  @override
  String projectSize(int width, int height) {
    return 'Projeto ($width×$height)';
  }

  @override
  String get frameRate => 'Quadros por segundo';

  @override
  String projectRate(String fps) {
    return 'Projeto ($fps)';
  }

  @override
  String get transparentBackground => 'Fundo transparente';

  @override
  String get cannotExport => 'Esta combinação não pode ser exportada.';

  @override
  String estimate(String size, String time) {
    return 'Cerca de $size · cerca de $time';
  }

  @override
  String get starting => 'Iniciando…';

  @override
  String frameOf(int done, int total) {
    return 'Quadro $done de $total';
  }

  @override
  String get exported => 'Exportado';

  @override
  String exportedSummary(String size, String time) {
    return 'Exportado · $size em $time';
  }

  @override
  String alreadyExported(String size) {
    return 'Já exportado · $size';
  }

  @override
  String get saveToDevice => 'Salvar no dispositivo';

  @override
  String get saved => 'Salvo';

  @override
  String get savedToDevice => 'Salvo no seu dispositivo';

  @override
  String couldNotSave(String error) {
    return 'Não foi possível salvar: $error';
  }

  @override
  String get share => 'Compartilhar';

  @override
  String get exportAnother => 'Exportar outro';

  @override
  String get exportFailed => 'A exportação falhou';

  @override
  String get backToOptions => 'Voltar às opções';

  @override
  String get interrupted => 'Uma exportação foi interrompida';

  @override
  String get interruptedHint => 'Continue de onde parou';

  @override
  String get resume => 'Retomar';

  @override
  String exportingTitle(String title) {
    return 'Exportando $title';
  }

  @override
  String exportedNotice(String title) {
    return '$title exportado';
  }

  @override
  String get previewQuality => 'Qualidade da prévia';

  @override
  String get previewAuto => 'Automática';

  @override
  String get previewAutoHint => 'Escolhida para este celular';

  @override
  String get previewSmooth => 'Fluida';

  @override
  String get previewSmoothHint => 'Prévia mais leve, reprodução estável';

  @override
  String get previewBalanced => 'Equilibrada';

  @override
  String get previewBalancedHint => 'Um meio-termo';

  @override
  String get previewSharp => 'Nítida';

  @override
  String get previewSharpHint => 'Todos os detalhes, pode travar';

  @override
  String get previewNote => 'As exportações sempre usam a qualidade máxima.';

  @override
  String get language => 'Idioma';

  @override
  String get systemLanguage => 'Idioma do celular';

  @override
  String get storage => 'Armazenamento';

  @override
  String get storageProxies => 'Prévias de vídeo';

  @override
  String get storageThumbnails => 'Miniaturas';

  @override
  String get storageAudio => 'Áudio decodificado';

  @override
  String get storageExports => 'Exportações concluídas';

  @override
  String get storageIncoming => 'Arquivos recebidos';

  @override
  String get storageNote => 'Tudo isso é recriado quando necessário.';

  @override
  String get clear => 'Limpar';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get shareDiagnostics => 'Compartilhar diagnóstico';

  @override
  String get diagnosticsNote =>
      'Nada sai do seu celular a menos que você compartilhe.';

  @override
  String get about => 'Sobre';

  @override
  String get licenses => 'Licenças de código aberto';

  @override
  String get navHome => 'Início';

  @override
  String get navProjects => 'Projetos';

  @override
  String get navTemplates => 'Modelos';

  @override
  String get comingSoon => 'Chega nesta atualização';

  @override
  String get quickStart => 'Início rápido';

  @override
  String get recent => 'Recentes';

  @override
  String get viewAll => 'Ver tudo';

  @override
  String get recentEmpty => 'Seus projetos aparecem aqui';

  @override
  String get justNow => 'Agora mesmo';

  @override
  String minutesAgo(int n) {
    return 'Há $n min';
  }

  @override
  String hoursAgo(int n) {
    return 'Há $n h';
  }

  @override
  String get yesterday => 'Ontem';

  @override
  String daysAgo(int n) {
    return 'Há $n dias';
  }

  @override
  String fps(int n) {
    return '$n fps';
  }

  @override
  String get search => 'Pesquisar';

  @override
  String get importProject => 'Importar um arquivo de projeto';

  @override
  String get rename => 'Renomear';

  @override
  String get open => 'Abrir';

  @override
  String get renameTitle => 'Renomear projeto';

  @override
  String get name => 'Nome';

  @override
  String get save => 'Salvar';

  @override
  String get today => 'Hoje';

  @override
  String get thisWeek => 'Esta semana';

  @override
  String get earlier => 'Anteriores';

  @override
  String get groups => 'Grupos';

  @override
  String get elements => 'Elementos';

  @override
  String get sortRecent => 'Recentes';

  @override
  String get sortName => 'Nome';

  @override
  String get sortLength => 'Duração';

  @override
  String sortBy(String order) {
    return 'Ordem: $order';
  }

  @override
  String get importShort => 'Importar';

  @override
  String get searchProjects => 'Pesquisar projetos e grupos';

  @override
  String get noGroups => 'Ainda não há grupos';

  @override
  String get noGroupsHint =>
      'Agrupe projetos para manter juntos clientes, séries ou trabalhos da escola.';

  @override
  String get noElements => 'Ainda não há elementos';

  @override
  String get noElementsHint =>
      'Elementos são peças reutilizáveis — uma vinheta de logo, um letreiro — que você insere nos projetos.';

  @override
  String get newGroup => 'Novo grupo';

  @override
  String projectsInGroup(int n) {
    return '$n projetos';
  }

  @override
  String get newInGroup => 'Novo no grupo';

  @override
  String get moveToGroup => 'Mover para um grupo';

  @override
  String get noGroup => 'Sem grupo';

  @override
  String get renameGroup => 'Renomear grupo';

  @override
  String get deleteGroup => 'Excluir grupo';

  @override
  String deleteGroupTitle(String name) {
    return 'Excluir o grupo “$name”?';
  }

  @override
  String get deleteGroupBody => 'Os projetos continuam; só saem do grupo.';

  @override
  String get groupName => 'Nome do grupo';

  @override
  String get all => 'Tudo';

  @override
  String get searchHint =>
      'Busca em títulos, nomes de grupos e formatos como 9:16.';

  @override
  String noMatches(String query) {
    return 'Nada corresponde a “$query”';
  }

  @override
  String get newElement => 'Novo elemento';

  @override
  String get templatesHint =>
      'Comece com um projeto pronto e deixe com a sua cara.';

  @override
  String get modeProject => 'Projeto';

  @override
  String get modeElement => 'Elemento';

  @override
  String get frame => 'Formato';

  @override
  String get resolution => 'Resolução';

  @override
  String get background => 'Fundo';

  @override
  String get saveToGroup => 'Salvar em um grupo';

  @override
  String get createProjectButton => 'Criar projeto';

  @override
  String get createElementButton => 'Criar elemento';

  @override
  String get frameStory => 'Story';

  @override
  String get frameVideo => 'Vídeo';

  @override
  String get frameFeed => 'Feed';

  @override
  String get frameSquare => 'Quadrado';

  @override
  String get frameClassic => 'Clássico';

  @override
  String get frameCinema => 'Cinema';

  @override
  String get frameCustom => 'Personalizado';

  @override
  String untitledOn(String date) {
    return 'Sem título · $date';
  }

  @override
  String elementN(int n) {
    return 'Elemento $n';
  }

  @override
  String get elementWhere =>
      'Fica salvo em Projetos → Elementos e em Adicionar → Meus elementos no editor. Começa com 5 s.';

  @override
  String ratioLocked(String ratio) {
    return 'Proporção travada · $ratio';
  }

  @override
  String get ratioFree => 'Proporção livre';

  @override
  String evenMax(int max) {
    return 'Números pares · máx. $max';
  }

  @override
  String get colorBlack => 'Preto';

  @override
  String get colorWhite => 'Branco';

  @override
  String get colorGrey => 'Cinza';

  @override
  String get colorOrange => 'Laranja';

  @override
  String get colorTransparent => 'Transparente';

  @override
  String get colorCustom => 'Cor personalizada';

  @override
  String customSize(int width, int height) {
    return 'Personalizado · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'Travar a proporção';

  @override
  String get swapOrientation => 'Alternar entre retrato e paisagem';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (novo)';
  }

  @override
  String get width => 'Largura';

  @override
  String get height => 'Altura';

  @override
  String get add => 'Adicionar';

  @override
  String get swipeForMore => 'deslize para ver mais →';

  @override
  String get addMedia => 'Mídia';

  @override
  String get addText => 'Texto';

  @override
  String get addShape => 'Forma';

  @override
  String get addAudio => 'Áudio';

  @override
  String get addDraw => 'Desenho';

  @override
  String get addPen => 'Caneta';

  @override
  String get addElements => 'Elementos';

  @override
  String get addCamera => 'Câmera';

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
  String get points => 'Pontos';

  @override
  String get deselect => 'Desmarcar';

  @override
  String layersSelected(int n) {
    return '$n camadas';
  }

  @override
  String get propTransform => 'Transformar e 3D';

  @override
  String get propFill => 'Preenchimento e cor';

  @override
  String get propOutline => 'Contorno e sombra';

  @override
  String get propText => 'Texto';

  @override
  String get propSpeed => 'Velocidade e volume';

  @override
  String get propVolume => 'Volume';

  @override
  String get propCamera => 'Câmera';

  @override
  String get propBlend => 'Mesclagem e recorte';

  @override
  String get propMotion => 'Movimento';

  @override
  String get propEffects => 'Efeitos';

  @override
  String get autoKey => 'Quadro-chave automático';

  @override
  String get noElementsToInsert =>
      'Ainda não há elementos. Crie um em Novo projeto → Elemento.';

  @override
  String get done => 'Concluído';

  @override
  String get penMode => 'Caneta';

  @override
  String get penEditMode => 'Caneta · editar pontos';

  @override
  String get drawMode => 'Desenho';

  @override
  String get penHint =>
      'Toque para adicionar pontos, arraste para curvar e toque no primeiro ponto para fechar.';

  @override
  String get penEditHint => 'Arraste os pontos e as alças.';

  @override
  String get undoPoint => 'Remover o último ponto';

  @override
  String get precisionPad => 'Deslize aqui para ajustar o último ponto';

  @override
  String get brushSize => 'Tamanho';

  @override
  String get brushPen => 'Caneta';

  @override
  String get brushBrush => 'Pincel';

  @override
  String get brushMarker => 'Marcador';

  @override
  String get brushEraser => 'Borracha';

  @override
  String get textMode => 'Texto';

  @override
  String get defaultFont => 'Padrão';

  @override
  String get textSize => 'Tamanho';

  @override
  String get textColour => 'Cor do texto';

  @override
  String get alignment => 'Alinhamento';

  @override
  String get photosVideos => 'Fotos e vídeos';

  @override
  String get photosVideosHint => 'Sua galeria, sem permissão extra';

  @override
  String get filesSource => 'Arquivos';

  @override
  String get filesHint => 'ProRes, GIF, sequências PNG e pastas de outros apps';

  @override
  String get mediaNote => 'A nova mídia entra em uma faixa própria na agulha.';

  @override
  String get myElements => 'Meus elementos';

  @override
  String get newElementHint => 'Crie um em Novo projeto → Elemento.';

  @override
  String get kindFrame => 'Quadro';

  @override
  String get kindPackage => 'Pacote';

  @override
  String get advanced => 'Avançado';

  @override
  String get container => 'Contêiner';

  @override
  String get encoder => 'Codificador';

  @override
  String get encoderAuto => 'Automático';

  @override
  String get encoderHardware => 'Hardware';

  @override
  String get encoderSoftware => 'Software';

  @override
  String get needsWebm => 'Requer WebM · VP9';

  @override
  String get notOnThisPhone => 'Indisponível neste celular';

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
    return '$size livres';
  }

  @override
  String get presets => 'Predefinições';

  @override
  String get lastUsed => 'Último usado';

  @override
  String get saveCurrent => 'Salvar atual';

  @override
  String get presetName => 'Nome da predefinição';

  @override
  String exportKind(String kind) {
    return 'Exportar $kind';
  }

  @override
  String get exporting => 'Exportando';

  @override
  String get frames => 'quadros';

  @override
  String get speed => 'velocidade';

  @override
  String get timeLeft => 'restante';

  @override
  String get soFar => 'até agora';

  @override
  String get stageRender => 'Renderizar';

  @override
  String get stageEncode => 'Codificar';

  @override
  String get stageAudio => 'Áudio';

  @override
  String get stagePackage => 'Empacotar';

  @override
  String get stageVerify => 'Verificar';

  @override
  String get leaveHint =>
      'Você pode sair do motionZ — ele continua e avisa quando terminar.';

  @override
  String get holdToCancel => 'Segure para cancelar';

  @override
  String get turbo => 'Turbo';

  @override
  String get turboHint => 'Oculta a prévia ao vivo para exportar mais rápido';

  @override
  String get doneTitle => 'Pronto';

  @override
  String exportedIn(String time) {
    return 'Exportado em $time';
  }

  @override
  String get exportAgainAs => 'Exportar de novo como';

  @override
  String get backToEditor => 'Voltar ao editor';

  @override
  String failedAt(int percent) {
    return 'Parou em $percent%';
  }

  @override
  String get projectSafe => 'Seu projeto está seguro — nada foi alterado.';

  @override
  String get fixSoftware => 'Tente o codificador por software';

  @override
  String get fixSoftwareHint => 'Mais lento, mas funciona em qualquer celular';

  @override
  String get fixLower => 'Reduzir para 1080p';

  @override
  String get fixLowerHint => 'O mesmo codec, menos pixels';

  @override
  String get fixH264 => 'Mudar para H.264';

  @override
  String get fixH264Hint => 'O codec mais compatível';

  @override
  String get fixFreeSpace => 'Liberar espaço';

  @override
  String get fixFreeSpaceHint =>
      'Limpe os caches em Configurações e tente de novo';

  @override
  String get fixTryAgain => 'Tentar de novo';

  @override
  String get fixTryAgainHint => 'Mesmas configurações';

  @override
  String get whyFailed => 'Por que parou';

  @override
  String get tryThese => 'Tente uma destas opções';

  @override
  String get defaultFormat => 'Formato padrão';

  @override
  String get saveDefault => 'Salvar como padrão';

  @override
  String get yourStudio => 'Seu estúdio';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects projetos · $elements elementos';
  }

  @override
  String get appearance => 'Aparência';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeDark => 'Escuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get keepEditorDark => 'Manter o editor escuro';

  @override
  String get keepEditorDarkHint =>
      'As cores na tela ficam mais fiéis no escuro';

  @override
  String get reduceMotion => 'Reduzir movimento';

  @override
  String get reduceMotionHint => 'Menos efeitos de mola, sem paralaxe';

  @override
  String get editorSection => 'Editor';

  @override
  String get newProjects => 'Novos projetos';

  @override
  String get rememberLastUsed => 'Começar com o último formato usado';

  @override
  String get rememberLastUsedHint => 'Senão, o formato padrão abaixo';

  @override
  String get clearAll => 'Limpar tudo';

  @override
  String storageUsed(String size) {
    return '$size de cache';
  }

  @override
  String get help => 'Ajuda';

  @override
  String get sendFeedback => 'Enviar feedback';

  @override
  String get sendFeedbackHint => 'Ideias, bugs, qualquer coisa';

  @override
  String get privacyTerms => 'Privacidade e termos';

  @override
  String get privacyTermsHint =>
      'Resumindo: seus projetos nunca saem do seu celular';

  @override
  String get privacy => 'Privacidade';

  @override
  String get terms => 'Termos';

  @override
  String get draft => 'RASCUNHO';

  @override
  String get followUs => 'Siga a gente';

  @override
  String version(String version) {
    return 'Versão $version';
  }

  @override
  String get replayIntro => 'Rever a introdução';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackKind => 'Sobre o que é?';

  @override
  String get feedbackIdea => 'Ideia';

  @override
  String get feedbackBug => 'Bug';

  @override
  String get feedbackOther => 'Outro';

  @override
  String get feedbackHint => 'Conte o que aconteceu ou o que você gostaria…';

  @override
  String get includeDiagnostics => 'Incluir dados do dispositivo';

  @override
  String get includeDiagnosticsHint =>
      'Versão do Android, GPU e memória — sem projetos nem mídia';

  @override
  String get send => 'Enviar';

  @override
  String get noEmailApp => 'Nenhum app de e-mail encontrado';

  @override
  String get privacySummary =>
      'O motionZ funciona offline. Sem conta, sem anúncios, sem rastreamento. Seus projetos, mídias e exportações ficam neste dispositivo, a menos que você os compartilhe.';

  @override
  String get introTitle => 'Motion, feito no seu celular';

  @override
  String get introBody =>
      'Quadros-chave, efeitos, texto e exportação em 4K — um estúdio de animação completo no seu bolso. Arraste as ferramentas por aí.';

  @override
  String get introStart => 'Começar a criar';

  @override
  String get introSkip => 'Pular';

  @override
  String get toolKeyframes => 'Quadros-chave';

  @override
  String get toolEffects => 'Efeitos';

  @override
  String get toolMasks => 'Máscaras';

  @override
  String get toolExport4k => 'Exportar em 4K';

  @override
  String get toolCurves => 'Curvas';

  @override
  String get toolScripting => 'Scripts';

  @override
  String get interfaceScale => 'Escala da interface';

  @override
  String get interfaceScaleHint =>
      'Deixe tudo maior ou menor. Solte para aplicar.';

  @override
  String get interfaceScaleReset => 'Redefinir';

  @override
  String get yourTemplates => 'Seus modelos';

  @override
  String get yourTemplatesHint =>
      'Projetos que você importou ou salvou. Toque em um para começar um projeto novo a partir dele.';

  @override
  String get noTemplates => 'Nenhum modelo ainda';

  @override
  String get noTemplatesHint =>
      'Importe um arquivo .mzp que alguém compartilhou com você ou salve um dos seus projetos como modelo pelo menu •••.';

  @override
  String get importMzp => 'Importar .mzp';

  @override
  String get importMzpHint => 'Só arquivos do motionZ';

  @override
  String get uploadXml => 'Enviar arquivo XML';

  @override
  String get uploadXmlHint => 'Converte para .mzp';

  @override
  String get comingSoonBadge => 'EM BREVE';

  @override
  String get xmlComingSoon => 'A importação de XML chega em breve';

  @override
  String get templatesAll => 'Todos';

  @override
  String get templatesImported => 'Importados';

  @override
  String get templatesSaved => 'Salvos';

  @override
  String get recentlyAdded => 'Adicionados recentemente';

  @override
  String templateImportedWhen(String when) {
    return 'Importado · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'Salvo · de $title';
  }

  @override
  String templateSavedWhen(String when) {
    return 'Salvo · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name foi adicionado aos seus modelos';
  }

  @override
  String get useTemplate => 'Usar';

  @override
  String get notMzpTitle => 'Não é um arquivo do motionZ';

  @override
  String notMzpBody(String name) {
    return '“$name” não é um pacote .mzp, então não pode ser importado. Aqui só funcionam arquivos .mzp exportados do motionZ.';
  }

  @override
  String get chooseAnother => 'Escolher outro';

  @override
  String get newProjectFromTemplate => 'Começar um projeto novo com ele';

  @override
  String get shareMzp => 'Compartilhar arquivo .mzp';

  @override
  String get removeFromLibrary => 'Remover da biblioteca';

  @override
  String get removeFromLibraryHint =>
      'Os projetos feitos com ele continuam como estão';

  @override
  String removeTemplateTitle(String name) {
    return 'Remover “$name” dos seus modelos?';
  }

  @override
  String get remove => 'Remover';

  @override
  String get saveAsTemplate => 'Salvar como modelo';

  @override
  String savedAsTemplate(String name) {
    return '$name foi salvo nos seus modelos';
  }

  @override
  String get starters => 'Para começar';

  @override
  String get searchTemplates => 'Buscar modelos';

  @override
  String get viewTemplates => 'Ver';

  @override
  String get templatesTabEmptyHint =>
      'Ou salve um dos seus projetos como modelo';

  @override
  String get templateTag => 'Modelo';

  @override
  String editFailed(String reason) {
    return 'Não foi possível: $reason';
  }

  @override
  String get libraryLoadFailed => 'Não foi possível carregar seus projetos';

  @override
  String get retry => 'Tentar de novo';

  @override
  String studioTemplates(int count) {
    return '$count modelos';
  }

  @override
  String get templatesFilterEmpty => 'Nenhum por aqui ainda';

  @override
  String get starterTitleCard => 'Cartela de título';

  @override
  String get starterStory => 'Story';

  @override
  String get starterCards => 'Cartões 3D';

  @override
  String get starterLowerThird => 'Terço inferior';

  @override
  String copyOf(String title) {
    return '$title (cópia)';
  }

  @override
  String get undo => 'Desfazer';

  @override
  String undoNamed(String action) {
    return 'Desfazer $action';
  }

  @override
  String get redo => 'Refazer';

  @override
  String get previousFrame => 'Quadro anterior';

  @override
  String get nextFrame => 'Próximo quadro';

  @override
  String get play => 'Reproduzir';

  @override
  String get pause => 'Pausar';

  @override
  String get zoomIn => 'Aproximar';

  @override
  String get zoomOut => 'Afastar';

  @override
  String get timelineAddMedia => 'Adicionar mídia';

  @override
  String get timelineAddMusic => 'Adicionar música';

  @override
  String get timelineLabel => 'Linha do tempo';

  @override
  String get timelineHint =>
      'Toque em um clipe para selecioná-lo, arraste para navegar';

  @override
  String get canvasLabel => 'Tela';

  @override
  String get canvasHint =>
      'Toque em uma camada para selecioná-la, arraste para movê-la';

  @override
  String get edit => 'Editar';

  @override
  String get rotateAndScale => 'Girar e redimensionar';

  @override
  String get showThisPage => 'Mostrar esta página';

  @override
  String get showEverySection => 'Mostrar todas as seções';

  @override
  String get selectALayer => 'Selecione uma camada';

  @override
  String get scale => 'Escala';

  @override
  String get rotation => 'Rotação';

  @override
  String get opacity => 'Opacidade';

  @override
  String get colour => 'Cor';

  @override
  String get styleCorners => 'Cantos';

  @override
  String get styleFont => 'Fonte';

  @override
  String get styleRegular => 'Normal';

  @override
  String get styleBold => 'Negrito';

  @override
  String get alignLeft => 'Esquerda';

  @override
  String get alignCentre => 'Centro';

  @override
  String get alignRight => 'Direita';

  @override
  String get alignJustify => 'Justificar';

  @override
  String get styleSpacing => 'Espaçamento';

  @override
  String get styleLines => 'Entrelinhas';

  @override
  String get styleFill => 'Preenchimento';

  @override
  String get fillNone => 'Nenhum';

  @override
  String get fillSolid => 'Sólido';

  @override
  String get fillLinear => 'Linear';

  @override
  String get fillRadial => 'Radial';

  @override
  String get fillSweep => 'Cônico';

  @override
  String get gradientFrom => 'De';

  @override
  String get gradientTo => 'Até';

  @override
  String get styleOutline => 'Contorno';

  @override
  String get strokeInside => 'Dentro';

  @override
  String get strokeCentre => 'Centro';

  @override
  String get strokeOutside => 'Fora';

  @override
  String get styleDashed => 'Tracejado';

  @override
  String get trimFrom => 'Aparar de';

  @override
  String get trimTo => 'Aparar até';

  @override
  String get styleShadow => 'Sombra';

  @override
  String get styleBlur => 'Desfoque';

  @override
  String get styleDistance => 'Distância';

  @override
  String get styleGlow => 'Brilho';

  @override
  String get styleRadius => 'Raio';

  @override
  String get styleStrength => 'Intensidade';

  @override
  String get styleBorder => 'Borda';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'Profundidade';

  @override
  String get composeTiltX => 'Inclinação X';

  @override
  String get composeTiltY => 'Inclinação Y';

  @override
  String get cameraPerspective => 'Perspectiva';

  @override
  String get cameraFlat => 'Plana';

  @override
  String get cameraLens => 'Lente';

  @override
  String get cameraFog => 'Névoa';

  @override
  String get cameraFogFar => 'Névoa distante';

  @override
  String get cameraDepthOfField => 'Profundidade de campo';

  @override
  String get cameraFocus => 'Foco';

  @override
  String get retimeOff => 'Desligado';

  @override
  String get retimeStretch => 'Esticar';

  @override
  String get retimeFreezeEnd => 'Congelar final';

  @override
  String get retimeLoop => 'Repetir';

  @override
  String get retimeLoopToFit => 'Repetir até preencher';

  @override
  String get retimePlayOnce => 'Uma vez';

  @override
  String get groupPassThrough => 'Passagem direta';

  @override
  String get groupIsolated => 'Isolado';

  @override
  String get groupFixedSize => 'Tamanho fixo';

  @override
  String get groupFillClip => 'Preencher clipe';

  @override
  String get groupShowBackground => 'Mostrar fundo';

  @override
  String get composeTiming => 'Tempo';

  @override
  String get composeSpeed => 'Velocidade';

  @override
  String get clipReverse => 'Inverter';

  @override
  String get clipLoop => 'Repetir';

  @override
  String get clipFreezeFrame => 'Congelar quadro';

  @override
  String get clipTimeRemap => 'Remapear tempo';

  @override
  String get clipShows => 'Mostra';

  @override
  String get textAnimation => 'Animação de texto';

  @override
  String get addTextAnimation => 'Adicionar animação de texto';

  @override
  String get textAnimator => 'Animador';

  @override
  String get animatorAmount => 'Quantidade';

  @override
  String get animatorTypewriter => 'Máquina de escrever';

  @override
  String get animatorFadeUp => 'Surgir subindo';

  @override
  String get animatorPopWords => 'Palavras saltando';

  @override
  String get animatorWave => 'Onda';

  @override
  String get animatorScramble => 'Embaralhar';

  @override
  String get followLayer => 'Seguir camada';

  @override
  String get none => 'Nenhum';

  @override
  String get motionShake => 'Tremor';

  @override
  String get shakeTwist => 'Torção';

  @override
  String get shakeSettle => 'Acalmar (s)';

  @override
  String get followPath => 'Seguir caminho';

  @override
  String get followOrient => 'Girar com o caminho';

  @override
  String get followAlong => 'Posição';

  @override
  String get morphInto => 'Transformar em';

  @override
  String get morph => 'Transformação';

  @override
  String get blendNormal => 'Normal';

  @override
  String get blendDarken => 'Escurecer';

  @override
  String get blendMultiply => 'Multiplicar';

  @override
  String get blendColorBurn => 'Superexposição de cor';

  @override
  String get blendLinearBurn => 'Superexposição linear';

  @override
  String get blendDarkerColor => 'Cor mais escura';

  @override
  String get blendLighten => 'Clarear';

  @override
  String get blendScreen => 'Divisão';

  @override
  String get blendColorDodge => 'Subexposição de cor';

  @override
  String get blendLinearDodge => 'Subexposição linear';

  @override
  String get blendLighterColor => 'Cor mais clara';

  @override
  String get blendOverlay => 'Sobrepor';

  @override
  String get blendSoftLight => 'Luz suave';

  @override
  String get blendHardLight => 'Luz forte';

  @override
  String get blendVividLight => 'Luz vívida';

  @override
  String get blendLinearLight => 'Luz linear';

  @override
  String get blendPinLight => 'Luz pontual';

  @override
  String get blendHardMix => 'Mistura sólida';

  @override
  String get blendDifference => 'Diferença';

  @override
  String get blendExclusion => 'Exclusão';

  @override
  String get blendSubtract => 'Subtrair';

  @override
  String get blendDivide => 'Dividir';

  @override
  String get blendHue => 'Matiz';

  @override
  String get blendSaturation => 'Saturação';

  @override
  String get blendColor => 'Cor';

  @override
  String get blendLuminosity => 'Luminosidade';

  @override
  String get blendMask => 'Máscara';

  @override
  String get blendCutout => 'Recorte';

  @override
  String get blendIntersect => 'Interseção';

  @override
  String get fxBlend => 'Mesclagem';

  @override
  String get fxClipToBelow => 'Recortar na camada abaixo';

  @override
  String fxEffectsCount(int n) {
    return 'EFEITOS · $n';
  }

  @override
  String get fxAddEffect => 'Adicionar efeito';

  @override
  String get fxTurnOff => 'Desativar';

  @override
  String get fxTurnOn => 'Ativar';

  @override
  String get fxMoveUp => 'Mover para cima';

  @override
  String get fxMoveDown => 'Mover para baixo';

  @override
  String get fxFold => 'Recolher';

  @override
  String get fxShowSettings => 'Mostrar ajustes';

  @override
  String get addExpression => 'Adicionar expressão';

  @override
  String get editExpression => 'Editar expressão';

  @override
  String get addKeyframe => 'Adicionar quadro-chave';

  @override
  String get removeKeyframe => 'Remover quadro-chave';

  @override
  String get fxChooseCube => 'Escolher arquivo .cube';

  @override
  String get fxReplaceCube => 'Substituir arquivo .cube';

  @override
  String fxSearchEffects(int n) {
    return 'Pesquisar $n efeitos';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\nprévia ao vivo';
  }

  @override
  String exprTitle(String label) {
    return 'Expressão · $label';
  }

  @override
  String get exprWiggle => 'Oscilar';

  @override
  String get exprShake => 'Tremor';

  @override
  String get exprLoop => 'Repetir';

  @override
  String get exprPingPong => 'Pingue-pongue';

  @override
  String get exprSpin => 'Girar';

  @override
  String get exprPulse => 'Pulsar';

  @override
  String get exprClamp => 'Limitar';

  @override
  String get exprApply => 'Aplicar';

  @override
  String get fontsTitle => 'Fontes';

  @override
  String get importFontFile => 'Importar um arquivo de fonte';

  @override
  String get searchFonts => 'Pesquisar fontes';

  @override
  String get fontsOnDevice => 'Neste dispositivo';

  @override
  String get fontBuiltIn => 'Integrada';

  @override
  String get fontImported => 'Importada';

  @override
  String fontDownloadFailed(String family, String error) {
    return 'Não foi possível baixar $family: $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return 'Não foi possível importar $name: $error';
  }

  @override
  String get shapesTitle => 'Formas';

  @override
  String get shapeFilled => 'Preenchido';

  @override
  String get shapeRectangle => 'Retângulo';

  @override
  String get shapeRounded => 'Arredondado';

  @override
  String get shapeEllipse => 'Elipse';

  @override
  String get pickFromCanvas => 'Capturar da tela';

  @override
  String get coloursInProject => 'Neste projeto';

  @override
  String get coloursSaved => 'Salvas';

  @override
  String get saveColour => 'Salvar cor';

  @override
  String get resetValue => 'Redefinir';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n s';
  }

  @override
  String get widthByHeight => 'L × A';

  @override
  String get widthShort => 'L';

  @override
  String get heightShort => 'A';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'fps';

  @override
  String get gifAsStill =>
      'GIFs entram como imagem estática: o primeiro quadro';

  @override
  String get renameLayer => 'Renomear camada';

  @override
  String get layerShow => 'Mostrar camada';

  @override
  String get layerHide => 'Ocultar camada';

  @override
  String get layerReorder => 'Arraste para reordenar';

  @override
  String get layersNewOnTop => 'Novas camadas aparecem no topo';

  @override
  String get previousKeyframe => 'Quadro-chave anterior';

  @override
  String get nextKeyframe => 'Próximo quadro-chave';

  @override
  String get loopOn => 'Repetição ativada';

  @override
  String get loopOff => 'Repetição desativada';

  @override
  String get more => 'Mais';

  @override
  String get toolTransform => 'Transformar';

  @override
  String get toolFill => 'Cor';

  @override
  String get toolOutline => 'Contorno';

  @override
  String get toolBlend => 'Mesclar';

  @override
  String get toolLayer => 'Camada';

  @override
  String get bringForward => 'Trazer para frente';

  @override
  String get sendBackward => 'Enviar para trás';

  @override
  String get bringToFront => 'Trazer para o topo';

  @override
  String get sendToBack => 'Enviar para o fundo';

  @override
  String get layerVisible => 'Mostrar';

  @override
  String get fullScreen => 'Tela cheia';

  @override
  String get exitFullScreen => 'Sair da tela cheia';

  @override
  String get trMove => 'Mover';

  @override
  String get trRotate => 'Girar';

  @override
  String get trSkew => 'Inclinar';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'Controles';

  @override
  String get trMovePad => 'Painel de movimento: arraste para mover a camada';

  @override
  String get trMoveHint => 'Arraste para mover · 2 dedos = preciso';

  @override
  String get trSnap => 'Encaixar';

  @override
  String get trSnap15 => 'Encaixar 15°';

  @override
  String get trReset => 'Redefinir';

  @override
  String get trFlat => 'Plano';

  @override
  String get trFit => 'Ajustar';

  @override
  String get trFill => 'Preencher';

  @override
  String get trFlip => 'Espelhar';

  @override
  String get trLink => 'Manter largura e altura vinculadas';

  @override
  String get trSkewX => 'Inclinar X';

  @override
  String get trSkewY => 'Inclinar Y';

  @override
  String get trTiltPad =>
      'Painel de inclinação: arraste para inclinar a camada em 3D';

  @override
  String get trTiltHint => '↔ Inclinação Y · ↕ Inclinação X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns voltas',
      one: '1 volta',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'Suavização';

  @override
  String easeInto(int index, int count) {
    return 'Para o quadro-chave $index de $count';
  }

  @override
  String get easeNeedsTwo =>
      'Adicione um segundo quadro-chave para moldar o trajeto entre eles.';

  @override
  String get easePlaySegment => 'Reproduzir este trecho';

  @override
  String get easeApplyAll => 'Aplicar a todos os quadros-chave';

  @override
  String get easeCopy => 'Copiar suavização';

  @override
  String get easePaste => 'Colar suavização';

  @override
  String get easeMirror => 'Espelhar';

  @override
  String get easeCurve => 'Curva';

  @override
  String get easeSpring => 'Mola';

  @override
  String get easeSteps => 'Degraus';

  @override
  String get easeHold => 'Manter';

  @override
  String get easeBounce => 'Quique';

  @override
  String get easeElastic => 'Elástico';

  @override
  String get easeSwing => 'Balanço';

  @override
  String get easeWiggle => 'Tremor';

  @override
  String get easeLinear => 'Linear';

  @override
  String get easeIn => 'Entrada suave';

  @override
  String get easeOut => 'Saída suave';

  @override
  String get easeInOut => 'Entrada e saída suaves';

  @override
  String get easeGraph => 'Curva de suavização: arraste as alças para mudá-la';

  @override
  String get easeBounces => 'Quiques';

  @override
  String get easeBounciness => 'Elasticidade';

  @override
  String get easeOscillations => 'Oscilações';

  @override
  String get easeDecay => 'Amortecimento';

  @override
  String get easeAmplitude => 'Amplitude';

  @override
  String get easeCycles => 'Ciclos';

  @override
  String get easeSharpness => 'Nitidez';

  @override
  String get easeFrequency => 'Frequência';

  @override
  String get easeMagnitude => 'Intensidade';

  @override
  String get easeSeed => 'Semente';

  @override
  String get easeStepCount => 'Degraus';

  @override
  String get easeSmoothing => 'Suavidade';

  @override
  String get psTitle => 'Configurações do projeto';

  @override
  String get psApply => 'Aplicar';

  @override
  String get psReframe => 'Ao mudar o quadro, as camadas';

  @override
  String get psKeep => 'Manter tamanho';

  @override
  String get psSwap => 'Trocar largura e altura';

  @override
  String psSummary(String length, int layers, String time) {
    return 'Duração $length · $layers camadas · editado por $time';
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
  String get splitHere => 'Dividir aqui';

  @override
  String get alignTop => 'Topo';

  @override
  String get alignMiddle => 'Meio';

  @override
  String get alignBottom => 'Base';

  @override
  String get alignToCanvas => 'À tela';

  @override
  String get alignToSelection => 'À seleção';

  @override
  String get distribute => 'Distribuir';

  @override
  String get distributeVertically => 'Distribuir verticalmente';

  @override
  String selectedCount(int count) {
    return '$count selecionadas';
  }

  @override
  String get selectAll => 'Selecionar tudo';

  @override
  String get copyLayers => 'Copiar camadas';

  @override
  String get lineUp => 'Alinhar no tempo';

  @override
  String get selectLayers => 'Selecionar camadas…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count camadas',
      one: '1 camada',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'com quadros-chave';

  @override
  String get pasteLayers => 'Colar camadas';

  @override
  String get atThePlayhead => 'no cursor';

  @override
  String get copyStyle => 'Copiar estilo';

  @override
  String get pasteStyle => 'Colar estilo';

  @override
  String get pasteStyleHint => 'preenchimento, contorno, sombra';

  @override
  String get saveAsElement => 'Salvar como elemento';

  @override
  String get saveAsElementHint => 'use em qualquer projeto';

  @override
  String savedAsElement(String name) {
    return '“$name” salvo nos seus elementos';
  }

  @override
  String get layersMenu => 'Menu de camadas';

  @override
  String get canvasTools => 'Zoom e guias da tela';

  @override
  String get canvasGrid => 'Grade';

  @override
  String get canvasSafeAreas => 'Áreas seguras';

  @override
  String get timelineShowNames => 'Mostrar nomes das camadas';

  @override
  String get timelineHideNames => 'Ocultar nomes das camadas';

  @override
  String get cutBefore => 'Cortar antes';

  @override
  String get cutAfter => 'Cortar depois';

  @override
  String get cutBeforeHint => 'Apaga a parte antes do cursor';

  @override
  String get cutAfterHint => 'Apaga a parte depois do cursor';

  @override
  String get splitThis => 'Dividir este clipe';

  @override
  String get splitEveryLayer => 'Dividir todas as camadas aqui';

  @override
  String get splitDone => 'Dividido em 2';

  @override
  String splitDoneMany(int count) {
    return '$count clipes divididos';
  }

  @override
  String get splitOffClip => 'O cursor não está neste clipe.';

  @override
  String get goToClip => 'Ir ao clipe';

  @override
  String get inTime => 'No tempo';

  @override
  String get alignStarts => 'Alinhar inícios';

  @override
  String get alignEnds => 'Alinhar finais';

  @override
  String get splitAllHere => 'Dividir tudo aqui';

  @override
  String get tipsTitle => 'Como a linha do tempo se move';

  @override
  String get tipsCard => 'Novo: uma linha do tempo mais fácil';

  @override
  String get tipsShow => 'Ver como';

  @override
  String get gotIt => 'Entendi';

  @override
  String get timelineTips => 'Dicas da linha do tempo';

  @override
  String get tipTap => 'Toque num clipe';

  @override
  String get tipTapBody =>
      'Escolha-o: aparecem as alças laranja, a tesoura e a barra rápida.';

  @override
  String get tipSlide => 'Deslize um clipe escolhido';

  @override
  String get tipSlideBody =>
      'Mova-o no tempo; deslize para cima ou para baixo para mudá-lo de linha.';

  @override
  String get tipScroll => 'Deslize em outro lugar';

  @override
  String get tipScrollBody =>
      'Rola a linha do tempo. Um clipe não escolhido nunca se move sem querer.';

  @override
  String get tipHold => 'Toque longo e deslize';

  @override
  String get tipHoldBody => 'Escolha qualquer clipe e mova-o de uma vez.';

  @override
  String get tipSelect => 'Toque longo e solte';

  @override
  String get tipSelectBody =>
      'Modo de seleção: marque mais clipes e mova, corte ou alinhe juntos.';

  @override
  String get tipTrim => 'Arraste uma alça laranja';

  @override
  String get tipTrimBody =>
      'Apara o clipe; mostra o tempo e encaixa no cursor e em outros clipes.';

  @override
  String get tipPinch => 'Pinça';

  @override
  String get tipPinchBody =>
      'Aproxima ou afasta a linha do tempo. Ajustar mostra o projeto todo.';

  @override
  String get tipRow => 'Segure uma linha e deslize';

  @override
  String get tipRowBody =>
      'Segure uma parte vazia da linha, o ícone ou a alça ≡ e deslize a camada inteira para cima ou para baixo.';

  @override
  String get tipSplit => 'Toque na tesoura';

  @override
  String get tipSplitBody =>
      'Divide o clipe escolhido no cursor. As duas metades ficam na linha.';

  @override
  String get layerMoved => 'Camada movida';

  @override
  String get shapeGroupRecent => 'Recentes';

  @override
  String get shapeGroupBasic => 'Básicas';

  @override
  String get shapeGroupArrows => 'Linhas e setas';

  @override
  String get shapeGroupCallouts => 'Balões';

  @override
  String get shapeGroupSymbols => 'Símbolos';

  @override
  String get shapeGroupNature => 'Natureza';

  @override
  String get shapeGroupObjects => 'Objetos';

  @override
  String get shapeGroupPeople => 'Pessoas e mãos';

  @override
  String get shapeGroupDecor => 'Selos e enfeites';

  @override
  String get shapeSearchHint => 'Buscar formas: coração, seta, selo…';

  @override
  String get shapeNoResults => 'Nenhuma forma encontrada. Tente outra palavra.';

  @override
  String shapeHandle(String param) {
    return 'Remodelar: arraste para mudar $param';
  }

  @override
  String get changeShape => 'Mudar forma';

  @override
  String get toolShape => 'Forma';

  @override
  String get fxLookGlowUp => 'Brilho';

  @override
  String get fxLookGlitchWorld => 'Mundo glitch';

  @override
  String get fxLookRetroWave => 'Onda retrô';

  @override
  String get fxLookMovieLooks => 'Cinema';

  @override
  String get fxLookFireSmoke => 'Fogo e fumaça';

  @override
  String get fxLookGalaxyStars => 'Galáxia e estrelas';

  @override
  String get fxLookLensFlares => 'Reflexos de lente';

  @override
  String get fxLookKaleidoscope => 'Caleidoscópio';

  @override
  String get fxLookNorthernLights => 'Aurora boreal';

  @override
  String get fxLookWaterRipples => 'Ondas na água';

  @override
  String get fxLookLiquidFlow => 'Fluxo líquido';

  @override
  String get fxLookHeatVision => 'Visão térmica';

  @override
  String get fxLookMirrorSplit => 'Espelho dividido';

  @override
  String get fxLookPixelKingdom => 'Reino pixel';

  @override
  String get fxLookComicDots => 'Pontos de quadrinho';

  @override
  String get fxLookStainedGlass => 'Vitral';

  @override
  String get fxLookGodRays => 'Raios de luz';

  @override
  String get fxLookSpeedBlur => 'Desfoque de velocidade';

  @override
  String get fxLookPrismLight => 'Luz de prisma';

  @override
  String get fxLookGlitterShine => 'Brilho de glitter';

  @override
  String get fxGroupBlur => 'Desfoque';

  @override
  String get fxGroupColor => 'Cor';

  @override
  String get fxGroupDistort => 'Distorção';

  @override
  String get fxGroupGenerate => 'Gerar';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'Desenho e bordas';

  @override
  String get fxGroupStylize => 'Estilo e luz';

  @override
  String get fxGroupTransform => 'Mover e tremer';

  @override
  String get fxGroupMatte => 'Matte e opacidade';

  @override
  String get fxGroupText => 'Texto';

  @override
  String get fxGroupRepeat => 'Repetir';

  @override
  String get fxGroupTime => 'Tempo';

  @override
  String get fxGroupTransition => 'Transição';

  @override
  String get fxGroupOther => 'Mais';

  @override
  String get fxTabLooks => 'Looks';

  @override
  String get fxTabCategories => 'Categorias';

  @override
  String get fxTabFavourites => 'Favoritos';

  @override
  String get fxTabRecent => 'Recentes';

  @override
  String get fxPopular => 'Populares';

  @override
  String get fxLooksHint => 'Looks · toque para abrir';

  @override
  String get fxHeavy => 'Pesado';

  @override
  String get fxFilterText => 'Para texto';

  @override
  String get fxFilterLight => 'Só leves';

  @override
  String get fxNoFavourites => 'Toque ★ num efeito para guardá-lo aqui.';

  @override
  String get fxNoRecent => 'Os efeitos que você adicionar aparecem aqui.';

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
    return 'também: $words';
  }

  @override
  String get fxEssentials => 'Essenciais';

  @override
  String fxAllSettings(int n) {
    return 'Todos os ajustes · $n';
  }

  @override
  String get fxSolo => 'Solo (só este)';

  @override
  String get fxCopyEffect => 'Copiar efeito';

  @override
  String get fxResetSettings => 'Redefinir ajustes';

  @override
  String get fxPasteEffects => 'Colar efeitos';
}
