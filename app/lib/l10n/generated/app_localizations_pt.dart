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
