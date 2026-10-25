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
