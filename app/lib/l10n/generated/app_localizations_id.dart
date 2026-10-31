// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'Proyek baru';

  @override
  String get importPackage => 'Impor paket proyek';

  @override
  String get startFromTemplate => 'Mulai dari templat';

  @override
  String get noProjects => 'Belum ada proyek';

  @override
  String get noProjectsHint => 'Ketuk “Proyek baru” untuk memulai.';

  @override
  String get duplicate => 'Duplikat';

  @override
  String get sharePackage => 'Bagikan sebagai paket';

  @override
  String get delete => 'Hapus';

  @override
  String deleteTitle(String title) {
    return 'Hapus “$title”?';
  }

  @override
  String get cannotUndo => 'Tindakan ini tidak dapat dibatalkan.';

  @override
  String get cancel => 'Batal';

  @override
  String get notAPackage => 'File itu bukan paket motionZ';

  @override
  String packageFailed(String error) {
    return 'Proyek tidak dapat dikemas: $error';
  }

  @override
  String get settings => 'Setelan';

  @override
  String get export => 'Ekspor';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'Gambar';

  @override
  String get kindFrames => 'Bingkai PNG';

  @override
  String get kindAudio => 'Audio';

  @override
  String get format => 'Format';

  @override
  String get codec => 'Codec';

  @override
  String get quality => 'Kualitas';

  @override
  String get qualityStandard => 'Standar';

  @override
  String get qualityHigh => 'Tinggi';

  @override
  String get qualityMaster => 'Master';

  @override
  String get tenBit => '10-bit (gradasi lebih halus)';

  @override
  String get colours => 'Warna';

  @override
  String get gifGlobal => 'Satu palet untuk semua bingkai (lebih kecil)';

  @override
  String get gifDither => 'Dithering (gradasi lebih halus)';

  @override
  String get loopForever => 'Ulangi terus';

  @override
  String get imageAtPlayhead => 'Gambar di posisi putar';

  @override
  String get audioFormat => 'Format audio';

  @override
  String get audioAac => 'AAC (kecil)';

  @override
  String get audioFlac => 'FLAC (lossless)';

  @override
  String get size => 'Ukuran';

  @override
  String projectSize(int width, int height) {
    return 'Proyek ($width×$height)';
  }

  @override
  String get frameRate => 'Kecepatan bingkai';

  @override
  String projectRate(String fps) {
    return 'Proyek ($fps)';
  }

  @override
  String get transparentBackground => 'Latar transparan';

  @override
  String get cannotExport => 'Kombinasi ini tidak dapat diekspor.';

  @override
  String estimate(String size, String time) {
    return 'Sekitar $size · sekitar $time';
  }

  @override
  String get starting => 'Memulai…';

  @override
  String frameOf(int done, int total) {
    return 'Bingkai $done dari $total';
  }

  @override
  String get exported => 'Diekspor';

  @override
  String exportedSummary(String size, String time) {
    return 'Diekspor · $size dalam $time';
  }

  @override
  String alreadyExported(String size) {
    return 'Sudah diekspor · $size';
  }

  @override
  String get saveToDevice => 'Simpan ke perangkat';

  @override
  String get saved => 'Tersimpan';

  @override
  String get savedToDevice => 'Tersimpan di perangkat Anda';

  @override
  String couldNotSave(String error) {
    return 'Gagal menyimpan: $error';
  }

  @override
  String get share => 'Bagikan';

  @override
  String get exportAnother => 'Ekspor lagi';

  @override
  String get exportFailed => 'Ekspor gagal';

  @override
  String get backToOptions => 'Kembali ke opsi';

  @override
  String get interrupted => 'Sebuah ekspor terhenti';

  @override
  String get interruptedHint => 'Lanjutkan dari bagian terakhir';

  @override
  String get resume => 'Lanjutkan';

  @override
  String exportingTitle(String title) {
    return 'Mengekspor $title';
  }

  @override
  String exportedNotice(String title) {
    return '$title diekspor';
  }

  @override
  String get previewQuality => 'Kualitas pratinjau';

  @override
  String get previewAuto => 'Otomatis';

  @override
  String get previewAutoHint => 'Dipilih untuk ponsel ini';

  @override
  String get previewSmooth => 'Lancar';

  @override
  String get previewSmoothHint => 'Pratinjau lebih ringan, pemutaran stabil';

  @override
  String get previewBalanced => 'Seimbang';

  @override
  String get previewBalancedHint => 'Jalan tengah';

  @override
  String get previewSharp => 'Tajam';

  @override
  String get previewSharpHint => 'Detail penuh, mungkin tersendat';

  @override
  String get previewNote => 'Ekspor selalu memakai kualitas penuh.';

  @override
  String get language => 'Bahasa';

  @override
  String get systemLanguage => 'Bahasa ponsel';

  @override
  String get storage => 'Penyimpanan';

  @override
  String get storageProxies => 'Pratinjau video';

  @override
  String get storageThumbnails => 'Gambar mini';

  @override
  String get storageAudio => 'Audio terdekode';

  @override
  String get storageExports => 'Ekspor selesai';

  @override
  String get storageIncoming => 'File yang diterima';

  @override
  String get storageNote => 'Semua ini dibuat ulang saat diperlukan.';

  @override
  String get clear => 'Hapus';

  @override
  String get diagnostics => 'Diagnostik';

  @override
  String get shareDiagnostics => 'Bagikan diagnostik';

  @override
  String get diagnosticsNote =>
      'Tidak ada yang keluar dari ponsel Anda kecuali Anda membagikannya.';

  @override
  String get about => 'Tentang';

  @override
  String get licenses => 'Lisensi sumber terbuka';

  @override
  String get navHome => 'Beranda';

  @override
  String get navProjects => 'Proyek';

  @override
  String get navTemplates => 'Templat';

  @override
  String get comingSoon => 'Hadir di pembaruan ini';

  @override
  String get quickStart => 'Mulai cepat';

  @override
  String get recent => 'Terbaru';

  @override
  String get viewAll => 'Lihat semua';

  @override
  String get recentEmpty => 'Proyek Anda akan muncul di sini';

  @override
  String get justNow => 'Baru saja';

  @override
  String minutesAgo(int n) {
    return '$n mnt lalu';
  }

  @override
  String hoursAgo(int n) {
    return '$n jam lalu';
  }

  @override
  String get yesterday => 'Kemarin';

  @override
  String daysAgo(int n) {
    return '$n hari lalu';
  }

  @override
  String fps(int n) {
    return '$n fps';
  }

  @override
  String get search => 'Cari';

  @override
  String get importProject => 'Impor file proyek';

  @override
  String get rename => 'Ganti nama';

  @override
  String get open => 'Buka';

  @override
  String get renameTitle => 'Ganti nama proyek';

  @override
  String get name => 'Nama';

  @override
  String get save => 'Simpan';

  @override
  String get today => 'Hari ini';

  @override
  String get thisWeek => 'Minggu ini';

  @override
  String get earlier => 'Sebelumnya';

  @override
  String get groups => 'Grup';

  @override
  String get elements => 'Elemen';

  @override
  String get sortRecent => 'Terbaru';

  @override
  String get sortName => 'Nama';

  @override
  String get sortLength => 'Durasi';

  @override
  String sortBy(String order) {
    return 'Urutkan: $order';
  }

  @override
  String get importShort => 'Impor';

  @override
  String get searchProjects => 'Cari proyek dan grup';

  @override
  String get noGroups => 'Belum ada grup';

  @override
  String get noGroupsHint =>
      'Kelompokkan proyek agar klien, seri, atau tugas sekolah tetap rapi.';

  @override
  String get noElements => 'Belum ada elemen';

  @override
  String get noElementsHint =>
      'Elemen adalah bagian yang bisa dipakai ulang — sting logo, lower third — yang Anda sisipkan ke proyek.';

  @override
  String get newGroup => 'Grup baru';

  @override
  String projectsInGroup(int n) {
    return '$n proyek';
  }

  @override
  String get newInGroup => 'Baru di grup';

  @override
  String get moveToGroup => 'Pindahkan ke grup';

  @override
  String get noGroup => 'Tanpa grup';

  @override
  String get renameGroup => 'Ganti nama grup';

  @override
  String get deleteGroup => 'Hapus grup';

  @override
  String deleteGroupTitle(String name) {
    return 'Hapus grup “$name”?';
  }

  @override
  String get deleteGroupBody => 'Proyeknya tetap ada; hanya keluar dari grup.';

  @override
  String get groupName => 'Nama grup';

  @override
  String get all => 'Semua';

  @override
  String get searchHint =>
      'Mencocokkan judul, nama grup, dan format seperti 9:16.';

  @override
  String noMatches(String query) {
    return 'Tidak ada yang cocok dengan “$query”';
  }

  @override
  String get newElement => 'Elemen baru';

  @override
  String get templatesHint =>
      'Mulai dari proyek siap pakai dan jadikan milik Anda.';

  @override
  String get modeProject => 'Proyek';

  @override
  String get modeElement => 'Elemen';

  @override
  String get frame => 'Bingkai';

  @override
  String get resolution => 'Resolusi';

  @override
  String get background => 'Latar';

  @override
  String get saveToGroup => 'Simpan ke grup';

  @override
  String get createProjectButton => 'Buat proyek';

  @override
  String get createElementButton => 'Buat elemen';

  @override
  String get frameStory => 'Story';

  @override
  String get frameVideo => 'Video';

  @override
  String get frameFeed => 'Feed';

  @override
  String get frameSquare => 'Persegi';

  @override
  String get frameClassic => 'Klasik';

  @override
  String get frameCinema => 'Sinema';

  @override
  String get frameCustom => 'Kustom';

  @override
  String untitledOn(String date) {
    return 'Tanpa judul · $date';
  }

  @override
  String elementN(int n) {
    return 'Elemen $n';
  }

  @override
  String get elementWhere =>
      'Disimpan di Proyek → Elemen dan di Tambah → Elemen saya pada editor. Mulai dari 5 dtk.';

  @override
  String ratioLocked(String ratio) {
    return 'Rasio terkunci · $ratio';
  }

  @override
  String get ratioFree => 'Rasio bebas';

  @override
  String evenMax(int max) {
    return 'Angka genap · maks $max';
  }

  @override
  String get colorBlack => 'Hitam';

  @override
  String get colorWhite => 'Putih';

  @override
  String get colorGrey => 'Abu-abu';

  @override
  String get colorOrange => 'Oranye';

  @override
  String get colorTransparent => 'Transparan';

  @override
  String get colorCustom => 'Warna kustom';

  @override
  String customSize(int width, int height) {
    return 'Kustom · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'Kunci rasio';

  @override
  String get swapOrientation => 'Tukar potret dan lanskap';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (baru)';
  }

  @override
  String get width => 'Lebar';

  @override
  String get height => 'Tinggi';

  @override
  String get add => 'Tambah';

  @override
  String get swipeForMore => 'geser untuk lainnya →';

  @override
  String get addMedia => 'Media';

  @override
  String get addText => 'Teks';

  @override
  String get addShape => 'Bentuk';

  @override
  String get addAudio => 'Audio';

  @override
  String get addDraw => 'Gambar';

  @override
  String get addPen => 'Pena';

  @override
  String get addElements => 'Elemen';

  @override
  String get addCamera => 'Kamera';

  @override
  String get addNull => 'Null';

  @override
  String get addAdjustment => 'Penyesuaian';

  @override
  String get split => 'Pisah';

  @override
  String get group => 'Grupkan';

  @override
  String get ungroup => 'Pisahkan grup';

  @override
  String get points => 'Titik';

  @override
  String get deselect => 'Batal pilih';

  @override
  String layersSelected(int n) {
    return '$n lapisan';
  }

  @override
  String get propTransform => 'Transformasi & 3D';

  @override
  String get propFill => 'Isian & Warna';

  @override
  String get propOutline => 'Garis tepi & Bayangan';

  @override
  String get propText => 'Teks';

  @override
  String get propSpeed => 'Kecepatan & Volume';

  @override
  String get propVolume => 'Volume';

  @override
  String get propCamera => 'Kamera';

  @override
  String get propBlend => 'Campuran & Klip';

  @override
  String get propMotion => 'Gerakan';

  @override
  String get propEffects => 'Efek';

  @override
  String get autoKey => 'Kunci otomatis';

  @override
  String get noElementsToInsert =>
      'Belum ada elemen. Buat dari Proyek baru → Elemen.';

  @override
  String get done => 'Selesai';

  @override
  String get penMode => 'Pena';

  @override
  String get penEditMode => 'Pena · edit titik';

  @override
  String get drawMode => 'Gambar';

  @override
  String get penHint =>
      'Ketuk untuk menambah titik, seret untuk melengkung, ketuk titik pertama untuk menutup.';

  @override
  String get penEditHint => 'Seret titik dan handle.';

  @override
  String get undoPoint => 'Hapus titik terakhir';

  @override
  String get precisionPad =>
      'Geser di sini untuk menggeser titik terakhir sedikit';

  @override
  String get brushSize => 'Ukuran';

  @override
  String get brushPen => 'Pena';

  @override
  String get brushBrush => 'Kuas';

  @override
  String get brushMarker => 'Spidol';

  @override
  String get brushEraser => 'Penghapus';

  @override
  String get textMode => 'Teks';

  @override
  String get defaultFont => 'Bawaan';

  @override
  String get textSize => 'Ukuran';

  @override
  String get textColour => 'Warna teks';

  @override
  String get alignment => 'Perataan';

  @override
  String get photosVideos => 'Foto & video';

  @override
  String get photosVideosHint => 'Galeri Anda, tanpa izin tambahan';

  @override
  String get filesSource => 'File';

  @override
  String get filesHint => 'ProRes, GIF, urutan PNG, dan folder aplikasi lain';

  @override
  String get mediaNote => 'Media baru masuk ke trek sendiri di posisi putar.';

  @override
  String get myElements => 'Elemen saya';

  @override
  String get newElementHint => 'Buat dari Proyek baru → Elemen.';

  @override
  String get kindFrame => 'Bingkai';

  @override
  String get kindPackage => 'Paket';

  @override
  String get advanced => 'Lanjutan';

  @override
  String get container => 'Kontainer';

  @override
  String get encoder => 'Encoder';

  @override
  String get encoderAuto => 'Otomatis';

  @override
  String get encoderHardware => 'Perangkat keras';

  @override
  String get encoderSoftware => 'Perangkat lunak';

  @override
  String get needsWebm => 'Perlu WebM · VP9';

  @override
  String get notOnThisPhone => 'Tidak ada di ponsel ini';

  @override
  String aboutSize(String size) {
    return '≈ $size';
  }

  @override
  String aboutTime(String time) {
    return '≈ $time untuk ekspor';
  }

  @override
  String freeSpace(String size) {
    return '$size tersedia';
  }

  @override
  String get presets => 'Preset';

  @override
  String get lastUsed => 'Terakhir dipakai';

  @override
  String get saveCurrent => 'Simpan yang sekarang';

  @override
  String get presetName => 'Nama preset';

  @override
  String exportKind(String kind) {
    return 'Ekspor $kind';
  }

  @override
  String get exporting => 'Mengekspor';

  @override
  String get frames => 'bingkai';

  @override
  String get speed => 'kecepatan';

  @override
  String get timeLeft => 'tersisa';

  @override
  String get soFar => 'sejauh ini';

  @override
  String get stageRender => 'Render';

  @override
  String get stageEncode => 'Encode';

  @override
  String get stageAudio => 'Audio';

  @override
  String get stagePackage => 'Kemas';

  @override
  String get stageVerify => 'Verifikasi';

  @override
  String get leaveHint =>
      'Anda bisa keluar dari motionZ — ekspor tetap berjalan dan Anda akan diberi tahu saat selesai.';

  @override
  String get holdToCancel => 'Tahan untuk membatalkan';

  @override
  String get turbo => 'Turbo';

  @override
  String get turboHint =>
      'Menyembunyikan pratinjau langsung agar ekspor tercepat';

  @override
  String get doneTitle => 'Selesai';

  @override
  String exportedIn(String time) {
    return 'Diekspor dalam $time';
  }

  @override
  String get exportAgainAs => 'Ekspor lagi sebagai';

  @override
  String get backToEditor => 'Kembali ke editor';

  @override
  String failedAt(int percent) {
    return 'Berhenti di $percent%';
  }

  @override
  String get projectSafe => 'Proyek Anda aman — tidak ada yang berubah.';

  @override
  String get fixSoftware => 'Coba encoder perangkat lunak';

  @override
  String get fixSoftwareHint => 'Lebih lambat, tapi berfungsi di semua ponsel';

  @override
  String get fixLower => 'Turunkan ke 1080p';

  @override
  String get fixLowerHint => 'Codec sama, piksel lebih sedikit';

  @override
  String get fixH264 => 'Beralih ke H.264';

  @override
  String get fixH264Hint => 'Codec paling kompatibel';

  @override
  String get fixFreeSpace => 'Kosongkan ruang';

  @override
  String get fixFreeSpaceHint => 'Hapus cache di Setelan, lalu coba lagi';

  @override
  String get fixTryAgain => 'Coba lagi';

  @override
  String get fixTryAgainHint => 'Setelan yang sama';

  @override
  String get whyFailed => 'Mengapa berhenti';

  @override
  String get tryThese => 'Coba salah satu ini';

  @override
  String get defaultFormat => 'Format bawaan';

  @override
  String get saveDefault => 'Simpan sebagai bawaan';

  @override
  String get yourStudio => 'Studio Anda';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects proyek · $elements elemen';
  }

  @override
  String get appearance => 'Tampilan';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeDark => 'Gelap';

  @override
  String get themeLight => 'Terang';

  @override
  String get keepEditorDark => 'Editor tetap gelap';

  @override
  String get keepEditorDarkHint =>
      'Warna di kanvas paling akurat di latar gelap';

  @override
  String get reduceMotion => 'Kurangi animasi';

  @override
  String get reduceMotionHint => 'Lebih sedikit pantulan, tanpa paralaks';

  @override
  String get editorSection => 'Editor';

  @override
  String get newProjects => 'Proyek baru';

  @override
  String get rememberLastUsed => 'Mulai dari format terakhir';

  @override
  String get rememberLastUsedHint => 'Jika tidak, pakai format bawaan di bawah';

  @override
  String get clearAll => 'Hapus semua';

  @override
  String storageUsed(String size) {
    return '$size cache';
  }

  @override
  String get help => 'Bantuan';

  @override
  String get sendFeedback => 'Kirim masukan';

  @override
  String get sendFeedbackHint => 'Ide, bug, apa saja';

  @override
  String get privacyTerms => 'Privasi & ketentuan';

  @override
  String get privacyTermsHint =>
      'Singkatnya: proyek Anda tidak pernah keluar dari ponsel';

  @override
  String get privacy => 'Privasi';

  @override
  String get terms => 'Ketentuan';

  @override
  String get draft => 'DRAF';

  @override
  String get followUs => 'Ikuti kami';

  @override
  String version(String version) {
    return 'Versi $version';
  }

  @override
  String get replayIntro => 'Putar ulang intro';

  @override
  String get feedbackTitle => 'Masukan';

  @override
  String get feedbackKind => 'Tentang apa?';

  @override
  String get feedbackIdea => 'Ide';

  @override
  String get feedbackBug => 'Bug';

  @override
  String get feedbackOther => 'Lainnya';

  @override
  String get feedbackHint =>
      'Ceritakan apa yang terjadi atau apa yang Anda inginkan…';

  @override
  String get includeDiagnostics => 'Sertakan detail perangkat';

  @override
  String get includeDiagnosticsHint =>
      'Versi Android, GPU, dan memori — tanpa proyek atau media';

  @override
  String get send => 'Kirim';

  @override
  String get noEmailApp => 'Aplikasi email tidak ditemukan';

  @override
  String get privacySummary =>
      'motionZ bekerja offline. Tanpa akun, tanpa iklan, tanpa pelacakan. Proyek, media, dan hasil ekspor Anda tetap di perangkat ini kecuali Anda membagikannya.';

  @override
  String get introTitle => 'Animasi, dibuat di ponsel Anda';

  @override
  String get introBody =>
      'Keyframe, efek, teks, dan ekspor 4K — studio animasi lengkap di saku Anda. Coba geser alat-alatnya.';

  @override
  String get introStart => 'Mulai berkreasi';

  @override
  String get introSkip => 'Lewati';

  @override
  String get toolKeyframes => 'Keyframe';

  @override
  String get toolEffects => 'Efek';

  @override
  String get toolMasks => 'Mask';

  @override
  String get toolExport4k => 'Ekspor 4K';

  @override
  String get toolCurves => 'Kurva';

  @override
  String get toolScripting => 'Skrip';

  @override
  String get interfaceScale => 'Skala antarmuka';

  @override
  String get interfaceScaleHint =>
      'Perbesar atau perkecil semuanya. Lepaskan untuk menerapkan.';

  @override
  String get interfaceScaleReset => 'Atur ulang';

  @override
  String get yourTemplates => 'Template Anda';

  @override
  String get yourTemplatesHint =>
      'Proyek yang Anda impor atau simpan. Ketuk salah satunya untuk memulai proyek baru darinya.';

  @override
  String get noTemplates => 'Belum ada template';

  @override
  String get noTemplatesHint =>
      'Impor file .mzp yang dibagikan seseorang kepada Anda, atau simpan salah satu proyek Anda sebagai template dari menu •••.';

  @override
  String get importMzp => 'Impor .mzp';

  @override
  String get importMzpHint => 'Hanya file motionZ';

  @override
  String get uploadXml => 'Unggah file XML';

  @override
  String get uploadXmlHint => 'Diubah menjadi .mzp';

  @override
  String get comingSoonBadge => 'SEGERA';

  @override
  String get xmlComingSoon => 'Impor XML segera hadir';

  @override
  String get templatesAll => 'Semua';

  @override
  String get templatesImported => 'Diimpor';

  @override
  String get templatesSaved => 'Disimpan';

  @override
  String get recentlyAdded => 'Baru ditambahkan';

  @override
  String templateImportedWhen(String when) {
    return 'Diimpor · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'Disimpan · dari $title';
  }

  @override
  String templateSavedWhen(String when) {
    return 'Disimpan · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name ditambahkan ke template Anda';
  }

  @override
  String get useTemplate => 'Pakai';

  @override
  String get notMzpTitle => 'Bukan file motionZ';

  @override
  String notMzpBody(String name) {
    return '“$name” bukan paket .mzp, jadi tidak bisa diimpor. Hanya file .mzp yang diekspor dari motionZ yang bisa dipakai di sini.';
  }

  @override
  String get chooseAnother => 'Pilih yang lain';

  @override
  String get newProjectFromTemplate => 'Mulai proyek baru darinya';

  @override
  String get shareMzp => 'Bagikan file .mzp';

  @override
  String get removeFromLibrary => 'Hapus dari koleksi';

  @override
  String get removeFromLibraryHint =>
      'Proyek yang Anda buat darinya tetap seperti semula';

  @override
  String removeTemplateTitle(String name) {
    return 'Hapus “$name” dari template Anda?';
  }

  @override
  String get remove => 'Hapus';

  @override
  String get saveAsTemplate => 'Simpan sebagai template';

  @override
  String savedAsTemplate(String name) {
    return '$name disimpan ke template Anda';
  }

  @override
  String get starters => 'Awal cepat';

  @override
  String get searchTemplates => 'Cari template';

  @override
  String get viewTemplates => 'Lihat';

  @override
  String get templatesTabEmptyHint =>
      'Atau simpan salah satu proyek Anda sebagai template';

  @override
  String get templateTag => 'Template';

  @override
  String editFailed(String reason) {
    return 'Tidak bisa dilakukan: $reason';
  }

  @override
  String get libraryLoadFailed => 'Proyek Anda tidak dapat dimuat';

  @override
  String get retry => 'Coba lagi';

  @override
  String studioTemplates(int count) {
    return '$count template';
  }

  @override
  String get templatesFilterEmpty => 'Belum ada';

  @override
  String get starterTitleCard => 'Kartu judul';

  @override
  String get starterStory => 'Story';

  @override
  String get starterCards => 'Kartu 3D';

  @override
  String get starterLowerThird => 'Lower third';

  @override
  String copyOf(String title) {
    return '$title (salinan)';
  }

  @override
  String get undo => 'Urungkan';

  @override
  String undoNamed(String action) {
    return 'Urungkan $action';
  }

  @override
  String get redo => 'Ulangi';

  @override
  String get previousFrame => 'Bingkai sebelumnya';

  @override
  String get nextFrame => 'Bingkai berikutnya';

  @override
  String get play => 'Putar';

  @override
  String get pause => 'Jeda';

  @override
  String get zoomIn => 'Perbesar';

  @override
  String get zoomOut => 'Perkecil';

  @override
  String get timelineAddMedia => 'Tambah media';

  @override
  String get timelineAddMusic => 'Tambah musik';

  @override
  String get timelineLabel => 'Linimasa';

  @override
  String get timelineHint =>
      'Ketuk klip untuk memilih, seret untuk menggeser waktu';

  @override
  String get canvasLabel => 'Kanvas';

  @override
  String get canvasHint =>
      'Ketuk lapisan untuk memilih, seret untuk memindahkan';

  @override
  String get edit => 'Edit';

  @override
  String get rotateAndScale => 'Putar dan skala';

  @override
  String get showThisPage => 'Tampilkan halaman ini';

  @override
  String get showEverySection => 'Tampilkan semua bagian';

  @override
  String get selectALayer => 'Pilih lapisan';

  @override
  String get scale => 'Skala';

  @override
  String get rotation => 'Rotasi';

  @override
  String get opacity => 'Opasitas';

  @override
  String get colour => 'Warna';

  @override
  String get styleCorners => 'Sudut';

  @override
  String get styleFont => 'Font';

  @override
  String get styleRegular => 'Reguler';

  @override
  String get styleBold => 'Tebal';

  @override
  String get alignLeft => 'Kiri';

  @override
  String get alignCentre => 'Tengah';

  @override
  String get alignRight => 'Kanan';

  @override
  String get alignJustify => 'Rata';

  @override
  String get styleSpacing => 'Spasi';

  @override
  String get styleLines => 'Baris';

  @override
  String get styleFill => 'Isi';

  @override
  String get fillNone => 'Tidak ada';

  @override
  String get fillSolid => 'Polos';

  @override
  String get fillLinear => 'Linear';

  @override
  String get fillRadial => 'Radial';

  @override
  String get fillSweep => 'Konis';

  @override
  String get gradientFrom => 'Dari';

  @override
  String get gradientTo => 'Ke';

  @override
  String get styleOutline => 'Garis tepi';

  @override
  String get strokeInside => 'Dalam';

  @override
  String get strokeCentre => 'Tengah';

  @override
  String get strokeOutside => 'Luar';

  @override
  String get styleDashed => 'Putus-putus';

  @override
  String get trimFrom => 'Potong dari';

  @override
  String get trimTo => 'Potong sampai';

  @override
  String get styleShadow => 'Bayangan';

  @override
  String get styleBlur => 'Buram';

  @override
  String get styleDistance => 'Jarak';

  @override
  String get styleGlow => 'Cahaya';

  @override
  String get styleRadius => 'Radius';

  @override
  String get styleStrength => 'Kekuatan';

  @override
  String get styleBorder => 'Tepian';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'Kedalaman';

  @override
  String get composeTiltX => 'Miring X';

  @override
  String get composeTiltY => 'Miring Y';

  @override
  String get cameraPerspective => 'Perspektif';

  @override
  String get cameraFlat => 'Datar';

  @override
  String get cameraLens => 'Lensa';

  @override
  String get cameraFog => 'Kabut';

  @override
  String get cameraFogFar => 'Kabut jauh';

  @override
  String get cameraDepthOfField => 'Kedalaman bidang';

  @override
  String get cameraFocus => 'Fokus';

  @override
  String get retimeOff => 'Mati';

  @override
  String get retimeStretch => 'Regangkan';

  @override
  String get retimeFreezeEnd => 'Bekukan akhir';

  @override
  String get retimeLoop => 'Ulang';

  @override
  String get retimeLoopToFit => 'Ulang sampai pas';

  @override
  String get retimePlayOnce => 'Sekali';

  @override
  String get groupPassThrough => 'Tembus';

  @override
  String get groupIsolated => 'Terpisah';

  @override
  String get groupFixedSize => 'Ukuran tetap';

  @override
  String get groupFillClip => 'Isi klip';

  @override
  String get groupShowBackground => 'Tampilkan latar';

  @override
  String get composeTiming => 'Waktu';

  @override
  String get composeSpeed => 'Kecepatan';

  @override
  String get clipReverse => 'Balik';

  @override
  String get clipLoop => 'Ulang';

  @override
  String get clipFreezeFrame => 'Bekukan bingkai';

  @override
  String get clipTimeRemap => 'Petakan ulang waktu';

  @override
  String get clipShows => 'Menampilkan';

  @override
  String get textAnimation => 'Animasi teks';

  @override
  String get addTextAnimation => 'Tambah animasi teks';

  @override
  String get textAnimator => 'Animator';

  @override
  String get animatorAmount => 'Jumlah';

  @override
  String get animatorTypewriter => 'Mesin tik';

  @override
  String get animatorFadeUp => 'Muncul naik';

  @override
  String get animatorPopWords => 'Kata muncul';

  @override
  String get animatorWave => 'Gelombang';

  @override
  String get animatorScramble => 'Acak';

  @override
  String get followLayer => 'Ikuti lapisan';

  @override
  String get none => 'Tidak ada';

  @override
  String get motionShake => 'Guncang';

  @override
  String get shakeTwist => 'Puntir';

  @override
  String get shakeSettle => 'Reda (dtk)';

  @override
  String get followPath => 'Ikuti jalur';

  @override
  String get followOrient => 'Berputar mengikuti jalur';

  @override
  String get followAlong => 'Posisi';

  @override
  String get morphInto => 'Ubah menjadi';

  @override
  String get morph => 'Perubahan';

  @override
  String get blendNormal => 'Normal';

  @override
  String get blendDarken => 'Gelapkan';

  @override
  String get blendMultiply => 'Kalikan';

  @override
  String get blendColorBurn => 'Color burn';

  @override
  String get blendLinearBurn => 'Linear burn';

  @override
  String get blendDarkerColor => 'Warna lebih gelap';

  @override
  String get blendLighten => 'Terangkan';

  @override
  String get blendScreen => 'Screen';

  @override
  String get blendColorDodge => 'Color dodge';

  @override
  String get blendLinearDodge => 'Linear dodge';

  @override
  String get blendLighterColor => 'Warna lebih terang';

  @override
  String get blendOverlay => 'Overlay';

  @override
  String get blendSoftLight => 'Cahaya lembut';

  @override
  String get blendHardLight => 'Cahaya keras';

  @override
  String get blendVividLight => 'Cahaya tajam';

  @override
  String get blendLinearLight => 'Cahaya linear';

  @override
  String get blendPinLight => 'Cahaya titik';

  @override
  String get blendHardMix => 'Campur keras';

  @override
  String get blendDifference => 'Selisih';

  @override
  String get blendExclusion => 'Eksklusi';

  @override
  String get blendSubtract => 'Kurangi';

  @override
  String get blendDivide => 'Bagi';

  @override
  String get blendHue => 'Rona';

  @override
  String get blendSaturation => 'Saturasi';

  @override
  String get blendColor => 'Warna';

  @override
  String get blendLuminosity => 'Luminositas';

  @override
  String get blendMask => 'Masker';

  @override
  String get blendCutout => 'Potongan';

  @override
  String get blendIntersect => 'Irisan';

  @override
  String get fxBlend => 'Campuran';

  @override
  String get fxClipToBelow => 'Potong ke lapisan di bawah';

  @override
  String fxEffectsCount(int n) {
    return 'EFEK · $n';
  }

  @override
  String get fxAddEffect => 'Tambah efek';

  @override
  String get fxTurnOff => 'Matikan';

  @override
  String get fxTurnOn => 'Nyalakan';

  @override
  String get fxMoveUp => 'Naikkan';

  @override
  String get fxMoveDown => 'Turunkan';

  @override
  String get fxFold => 'Lipat';

  @override
  String get fxShowSettings => 'Tampilkan pengaturan';

  @override
  String get addExpression => 'Tambah ekspresi';

  @override
  String get editExpression => 'Edit ekspresi';

  @override
  String get addKeyframe => 'Tambah keyframe';

  @override
  String get removeKeyframe => 'Hapus keyframe';

  @override
  String get fxChooseCube => 'Pilih file .cube';

  @override
  String get fxReplaceCube => 'Ganti file .cube';

  @override
  String fxSearchEffects(int n) {
    return 'Cari $n efek';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\npratinjau langsung';
  }

  @override
  String exprTitle(String label) {
    return 'Ekspresi · $label';
  }

  @override
  String get exprWiggle => 'Goyang';

  @override
  String get exprShake => 'Guncang';

  @override
  String get exprLoop => 'Ulang';

  @override
  String get exprPingPong => 'Ping-pong';

  @override
  String get exprSpin => 'Putar';

  @override
  String get exprPulse => 'Denyut';

  @override
  String get exprClamp => 'Batasi';

  @override
  String get exprApply => 'Terapkan';

  @override
  String get fontsTitle => 'Font';

  @override
  String get importFontFile => 'Impor file font';

  @override
  String get searchFonts => 'Cari font';

  @override
  String get fontsOnDevice => 'Di perangkat ini';

  @override
  String get fontBuiltIn => 'Bawaan';

  @override
  String get fontImported => 'Diimpor';

  @override
  String fontDownloadFailed(String family, String error) {
    return 'Tidak dapat mengunduh $family: $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return 'Tidak dapat mengimpor $name: $error';
  }

  @override
  String get shapesTitle => 'Bentuk';

  @override
  String get shapeFilled => 'Terisi';

  @override
  String get shapeRectangle => 'Persegi panjang';

  @override
  String get shapeRounded => 'Membulat';

  @override
  String get shapeEllipse => 'Elips';

  @override
  String get pickFromCanvas => 'Ambil dari kanvas';

  @override
  String get coloursInProject => 'Di proyek ini';

  @override
  String get coloursSaved => 'Tersimpan';

  @override
  String get saveColour => 'Simpan warna';

  @override
  String get resetValue => 'Atur ulang';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n dtk';
  }

  @override
  String get widthByHeight => 'L × T';

  @override
  String get widthShort => 'L';

  @override
  String get heightShort => 'T';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'fps';

  @override
  String get gifAsStill => 'GIF masuk sebagai gambar diam: frame pertama';

  @override
  String get renameLayer => 'Ganti nama lapisan';

  @override
  String get layerShow => 'Tampilkan lapisan';

  @override
  String get layerHide => 'Sembunyikan lapisan';

  @override
  String get layerReorder => 'Seret untuk mengurutkan';

  @override
  String get layersNewOnTop => 'Lapisan baru muncul di atas';

  @override
  String get previousKeyframe => 'Keyframe sebelumnya';

  @override
  String get nextKeyframe => 'Keyframe berikutnya';

  @override
  String get loopOn => 'Ulang aktif';

  @override
  String get loopOff => 'Ulang nonaktif';

  @override
  String get more => 'Lainnya';

  @override
  String get toolTransform => 'Transformasi';

  @override
  String get toolFill => 'Warna';

  @override
  String get toolOutline => 'Garis';

  @override
  String get toolBlend => 'Campur';

  @override
  String get toolLayer => 'Lapisan';

  @override
  String get bringForward => 'Maju satu';

  @override
  String get sendBackward => 'Mundur satu';

  @override
  String get bringToFront => 'Ke paling depan';

  @override
  String get sendToBack => 'Ke paling belakang';

  @override
  String get layerVisible => 'Tampilkan';

  @override
  String get fullScreen => 'Layar penuh';

  @override
  String get exitFullScreen => 'Keluar dari layar penuh';

  @override
  String get trMove => 'Pindah';

  @override
  String get trRotate => 'Putar';

  @override
  String get trSkew => 'Miring';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'Penggeser';

  @override
  String get trMovePad => 'Panel geser: seret untuk memindahkan lapisan';

  @override
  String get trMoveHint => 'Seret untuk memindah · 2 jari = halus';

  @override
  String get trSnap => 'Tempel';

  @override
  String get trSnap15 => 'Tempel 15°';

  @override
  String get trReset => 'Atur ulang';

  @override
  String get trFlat => 'Datar';

  @override
  String get trFit => 'Pas';

  @override
  String get trFill => 'Penuh';

  @override
  String get trFlip => 'Balik';

  @override
  String get trLink => 'Tautkan lebar dan tinggi';

  @override
  String get trSkewX => 'Miring X';

  @override
  String get trSkewY => 'Miring Y';

  @override
  String get trTiltPad =>
      'Panel kemiringan: seret untuk memiringkan lapisan dalam 3D';

  @override
  String get trTiltHint => '↔ Kemiringan Y · ↕ Kemiringan X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns putaran',
      one: '1 putaran',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'Pelandaian';

  @override
  String easeInto(int index, int count) {
    return 'Menuju keyframe $index dari $count';
  }

  @override
  String get easeNeedsTwo =>
      'Tambahkan keyframe kedua untuk membentuk gerak di antaranya.';

  @override
  String get easePlaySegment => 'Putar segmen ini';

  @override
  String get easeApplyAll => 'Terapkan ke semua keyframe';

  @override
  String get easeCopy => 'Salin pelandaian';

  @override
  String get easePaste => 'Tempel pelandaian';

  @override
  String get easeMirror => 'Cerminkan';

  @override
  String get easeCurve => 'Kurva';

  @override
  String get easeSpring => 'Pegas';

  @override
  String get easeSteps => 'Anak tangga';

  @override
  String get easeHold => 'Tahan';

  @override
  String get easeBounce => 'Pantul';

  @override
  String get easeElastic => 'Elastis';

  @override
  String get easeSwing => 'Ayun';

  @override
  String get easeWiggle => 'Goyang';

  @override
  String get easeLinear => 'Linear';

  @override
  String get easeIn => 'Masuk halus';

  @override
  String get easeOut => 'Keluar halus';

  @override
  String get easeInOut => 'Masuk-keluar halus';

  @override
  String get easeGraph => 'Kurva pelandaian: seret pegangan untuk mengubahnya';

  @override
  String get easeBounces => 'Pantulan';

  @override
  String get easeBounciness => 'Kepantulan';

  @override
  String get easeOscillations => 'Osilasi';

  @override
  String get easeDecay => 'Peredaman';

  @override
  String get easeAmplitude => 'Amplitudo';

  @override
  String get easeCycles => 'Siklus';

  @override
  String get easeSharpness => 'Ketajaman';

  @override
  String get easeFrequency => 'Frekuensi';

  @override
  String get easeMagnitude => 'Kekuatan';

  @override
  String get easeSeed => 'Seed';

  @override
  String get easeStepCount => 'Anak tangga';

  @override
  String get easeSmoothing => 'Kehalusan';

  @override
  String get psTitle => 'Pengaturan proyek';

  @override
  String get psApply => 'Terapkan';

  @override
  String get psReframe => 'Saat bingkai berubah, lapisan';

  @override
  String get psKeep => 'Pertahankan ukuran';

  @override
  String get psSwap => 'Tukar lebar dan tinggi';

  @override
  String psSummary(String length, int layers, String time) {
    return 'Durasi $length · $layers lapisan · diedit selama $time';
  }

  @override
  String psHours(int hours, int minutes) {
    return '$hours j $minutes mnt';
  }

  @override
  String psMinutes(int minutes) {
    return '$minutes mnt';
  }

  @override
  String get timelineFit => 'Pas';

  @override
  String get splitHere => 'Potong di sini';

  @override
  String get alignTop => 'Atas';

  @override
  String get alignMiddle => 'Tengah';

  @override
  String get alignBottom => 'Bawah';

  @override
  String get alignToCanvas => 'Ke kanvas';

  @override
  String get alignToSelection => 'Ke pilihan';

  @override
  String get distribute => 'Sebarkan';

  @override
  String get distributeVertically => 'Sebarkan vertikal';

  @override
  String selectedCount(int count) {
    return '$count dipilih';
  }

  @override
  String get selectAll => 'Pilih semua';

  @override
  String get copyLayers => 'Salin lapisan';

  @override
  String get lineUp => 'Urutkan dalam waktu';

  @override
  String get selectLayers => 'Pilih lapisan…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lapisan',
      one: '1 lapisan',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'dengan keyframe';

  @override
  String get pasteLayers => 'Tempel lapisan';

  @override
  String get atThePlayhead => 'di playhead';

  @override
  String get copyStyle => 'Salin gaya';

  @override
  String get pasteStyle => 'Tempel gaya';

  @override
  String get pasteStyleHint => 'isi, garis, bayangan';

  @override
  String get saveAsElement => 'Simpan sebagai elemen';

  @override
  String get saveAsElementHint => 'pakai di proyek mana pun';

  @override
  String savedAsElement(String name) {
    return '“$name” disimpan ke elemen Anda';
  }

  @override
  String get layersMenu => 'Menu lapisan';

  @override
  String get canvasTools => 'Zoom dan panduan kanvas';

  @override
  String get canvasGrid => 'Kisi';

  @override
  String get canvasSafeAreas => 'Area aman';

  @override
  String get timelineShowNames => 'Tampilkan nama lapisan';

  @override
  String get timelineHideNames => 'Sembunyikan nama lapisan';

  @override
  String get cutBefore => 'Potong sebelum';

  @override
  String get cutAfter => 'Potong sesudah';

  @override
  String get cutBeforeHint => 'Hapus bagian sebelum playhead';

  @override
  String get cutAfterHint => 'Hapus bagian sesudah playhead';

  @override
  String get splitThis => 'Bagi klip ini';

  @override
  String get splitEveryLayer => 'Bagi semua lapisan di sini';

  @override
  String get splitDone => 'Dibagi jadi 2';

  @override
  String splitDoneMany(int count) {
    return '$count klip dibagi';
  }

  @override
  String get splitOffClip => 'Playhead tidak berada di klip ini.';

  @override
  String get goToClip => 'Ke klip';

  @override
  String get inTime => 'Dalam waktu';

  @override
  String get alignStarts => 'Samakan awal';

  @override
  String get alignEnds => 'Samakan akhir';

  @override
  String get splitAllHere => 'Bagi semua di sini';

  @override
  String get tipsTitle => 'Cara timeline bergerak';

  @override
  String get tipsCard => 'Baru: timeline yang lebih mudah';

  @override
  String get tipsShow => 'Lihat caranya';

  @override
  String get gotIt => 'Mengerti';

  @override
  String get timelineTips => 'Tips timeline';

  @override
  String get tipTap => 'Ketuk klip';

  @override
  String get tipTapBody =>
      'Klip terpilih: pegangan oranye, gunting, dan bilah cepat muncul.';

  @override
  String get tipSlide => 'Geser klip terpilih';

  @override
  String get tipSlideBody =>
      'Pindahkan dalam waktu; geser ke atas atau bawah untuk pindah baris.';

  @override
  String get tipScroll => 'Geser di tempat lain';

  @override
  String get tipScrollBody =>
      'Menggulir timeline. Klip yang tidak dipilih tak pernah bergeser tanpa sengaja.';

  @override
  String get tipHold => 'Tekan lama lalu geser';

  @override
  String get tipHoldBody => 'Pilih klip apa pun dan pindahkan sekaligus.';

  @override
  String get tipSelect => 'Tekan lama lalu lepas';

  @override
  String get tipSelectBody =>
      'Mode pilih: centang klip lain, lalu pindahkan, potong, atau samakan bersama.';

  @override
  String get tipTrim => 'Tarik pegangan oranye';

  @override
  String get tipTrimBody =>
      'Pangkas klip; menampilkan waktu dan menempel ke playhead dan klip lain.';

  @override
  String get tipPinch => 'Cubit';

  @override
  String get tipPinchBody =>
      'Perbesar atau perkecil timeline. Pas menampilkan seluruh proyek.';

  @override
  String get tipRow => 'Tahan baris lalu geser';

  @override
  String get tipRowBody =>
      'Tahan bagian kosong baris, ikonnya, atau pegangan ≡, lalu geser seluruh lapisan ke atas atau bawah.';

  @override
  String get tipSplit => 'Ketuk gunting';

  @override
  String get tipSplitBody =>
      'Bagi klip terpilih di playhead. Kedua bagian tetap di baris itu.';

  @override
  String get layerMoved => 'Lapisan dipindah';

  @override
  String get shapeGroupRecent => 'Terbaru';

  @override
  String get shapeGroupBasic => 'Dasar';

  @override
  String get shapeGroupArrows => 'Garis & panah';

  @override
  String get shapeGroupCallouts => 'Balon teks';

  @override
  String get shapeGroupSymbols => 'Simbol';

  @override
  String get shapeGroupNature => 'Alam';

  @override
  String get shapeGroupObjects => 'Benda';

  @override
  String get shapeGroupPeople => 'Orang & tangan';

  @override
  String get shapeGroupDecor => 'Lencana & hiasan';

  @override
  String get shapeSearchHint => 'Cari bentuk: hati, panah, lencana…';

  @override
  String get shapeNoResults => 'Tidak ada bentuk yang cocok. Coba kata lain.';

  @override
  String shapeHandle(String param) {
    return 'Ubah bentuk: seret untuk mengubah $param';
  }

  @override
  String get changeShape => 'Ganti bentuk';

  @override
  String get toolShape => 'Bentuk';

  @override
  String get fxLookGlowUp => 'Kilau';

  @override
  String get fxLookGlitchWorld => 'Dunia Glitch';

  @override
  String get fxLookRetroWave => 'Gelombang Retro';

  @override
  String get fxLookMovieLooks => 'Gaya Film';

  @override
  String get fxLookFireSmoke => 'Api & Asap';

  @override
  String get fxLookGalaxyStars => 'Galaksi & Bintang';

  @override
  String get fxLookLensFlares => 'Kilau Lensa';

  @override
  String get fxLookKaleidoscope => 'Kaleidoskop';

  @override
  String get fxLookNorthernLights => 'Aurora';

  @override
  String get fxLookWaterRipples => 'Riak Air';

  @override
  String get fxLookLiquidFlow => 'Aliran Cair';

  @override
  String get fxLookHeatVision => 'Penglihatan Panas';

  @override
  String get fxLookMirrorSplit => 'Cermin Terbelah';

  @override
  String get fxLookPixelKingdom => 'Kerajaan Piksel';

  @override
  String get fxLookComicDots => 'Titik Komik';

  @override
  String get fxLookStainedGlass => 'Kaca Patri';

  @override
  String get fxLookGodRays => 'Sinar Cahaya';

  @override
  String get fxLookSpeedBlur => 'Blur Kecepatan';

  @override
  String get fxLookPrismLight => 'Cahaya Prisma';

  @override
  String get fxLookGlitterShine => 'Kilau Glitter';

  @override
  String get fxGroupBlur => 'Blur';

  @override
  String get fxGroupColor => 'Warna';

  @override
  String get fxGroupDistort => 'Distorsi';

  @override
  String get fxGroupGenerate => 'Buat';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'Gambar & Tepi';

  @override
  String get fxGroupStylize => 'Gaya & Cahaya';

  @override
  String get fxGroupTransform => 'Gerak & Guncang';

  @override
  String get fxGroupMatte => 'Matte & Opasitas';

  @override
  String get fxGroupText => 'Teks';

  @override
  String get fxGroupRepeat => 'Ulangi';

  @override
  String get fxGroupTime => 'Waktu';

  @override
  String get fxGroupTransition => 'Transisi';

  @override
  String get fxGroupOther => 'Lainnya';

  @override
  String get fxTabLooks => 'Gaya';

  @override
  String get fxTabCategories => 'Kategori';

  @override
  String get fxTabFavourites => 'Favorit';

  @override
  String get fxTabRecent => 'Terbaru';

  @override
  String get fxPopular => 'Populer';

  @override
  String get fxLooksHint => 'Gaya · ketuk untuk membuka';

  @override
  String get fxHeavy => 'Berat';

  @override
  String get fxFilterText => 'Untuk teks';

  @override
  String get fxFilterLight => 'Ringan saja';

  @override
  String get fxNoFavourites => 'Ketuk ★ pada efek untuk menyimpannya di sini.';

  @override
  String get fxNoRecent => 'Efek yang kamu tambahkan muncul di sini.';

  @override
  String get fxFavourite => 'Favorit';

  @override
  String fxResults(int n) {
    return '$n hasil';
  }

  @override
  String fxAlsoMatching(String words) {
    return 'juga: $words';
  }

  @override
  String get fxEssentials => 'Inti';

  @override
  String fxAllSettings(int n) {
    return 'Semua pengaturan · $n';
  }

  @override
  String get fxSolo => 'Solo (hanya ini)';

  @override
  String get fxCopyEffect => 'Salin efek';

  @override
  String get fxResetSettings => 'Atur ulang';

  @override
  String get fxPasteEffects => 'Tempel efek';
}
