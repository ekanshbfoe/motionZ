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
