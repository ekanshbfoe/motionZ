// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'motionZ';

  @override
  String get newProject => 'नया प्रोजेक्ट';

  @override
  String get importPackage => 'प्रोजेक्ट पैकेज इंपोर्ट करें';

  @override
  String get startFromTemplate => 'टेम्पलेट से शुरू करें';

  @override
  String get noProjects => 'अभी कोई प्रोजेक्ट नहीं';

  @override
  String get noProjectsHint => 'शुरू करने के लिए “नया प्रोजेक्ट” पर टैप करें।';

  @override
  String get duplicate => 'डुप्लिकेट';

  @override
  String get sharePackage => 'पैकेज के रूप में शेयर करें';

  @override
  String get delete => 'मिटाएँ';

  @override
  String deleteTitle(String title) {
    return '“$title” मिटाएँ?';
  }

  @override
  String get cannotUndo => 'इसे पूर्ववत नहीं किया जा सकता।';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get notAPackage => 'यह फ़ाइल motionZ पैकेज नहीं है';

  @override
  String packageFailed(String error) {
    return 'प्रोजेक्ट पैक नहीं हो सका: $error';
  }

  @override
  String get settings => 'सेटिंग';

  @override
  String get export => 'एक्सपोर्ट';

  @override
  String get kindVideo => 'वीडियो';

  @override
  String get kindGif => 'GIF';

  @override
  String get kindWebp => 'WebP';

  @override
  String get kindImage => 'इमेज';

  @override
  String get kindFrames => 'PNG फ़्रेम';

  @override
  String get kindAudio => 'ऑडियो';

  @override
  String get format => 'फ़ॉर्मैट';

  @override
  String get codec => 'कोडेक';

  @override
  String get quality => 'क्वालिटी';

  @override
  String get qualityStandard => 'सामान्य';

  @override
  String get qualityHigh => 'ऊँची';

  @override
  String get qualityMaster => 'मास्टर';

  @override
  String get tenBit => '10-बिट (ज़्यादा स्मूद ग्रेडिएंट)';

  @override
  String get colours => 'रंग';

  @override
  String get gifGlobal => 'सभी फ़्रेम के लिए एक पैलेट (छोटी फ़ाइल)';

  @override
  String get gifDither => 'डिदरिंग (ज़्यादा स्मूद ग्रेडिएंट)';

  @override
  String get loopForever => 'लगातार दोहराएँ';

  @override
  String get imageAtPlayhead => 'प्लेहेड पर इमेज';

  @override
  String get audioFormat => 'ऑडियो फ़ॉर्मैट';

  @override
  String get audioAac => 'AAC (छोटी)';

  @override
  String get audioFlac => 'FLAC (लॉसलेस)';

  @override
  String get size => 'साइज़';

  @override
  String projectSize(int width, int height) {
    return 'प्रोजेक्ट ($width×$height)';
  }

  @override
  String get frameRate => 'फ़्रेम रेट';

  @override
  String projectRate(String fps) {
    return 'प्रोजेक्ट ($fps)';
  }

  @override
  String get transparentBackground => 'पारदर्शी बैकग्राउंड';

  @override
  String get cannotExport => 'यह कॉम्बिनेशन एक्सपोर्ट नहीं हो सकता।';

  @override
  String estimate(String size, String time) {
    return 'लगभग $size · लगभग $time';
  }

  @override
  String get starting => 'शुरू हो रहा है…';

  @override
  String frameOf(int done, int total) {
    return 'फ़्रेम $done / $total';
  }

  @override
  String get exported => 'एक्सपोर्ट हो गया';

  @override
  String exportedSummary(String size, String time) {
    return 'एक्सपोर्ट हो गया · $time में $size';
  }

  @override
  String alreadyExported(String size) {
    return 'पहले से एक्सपोर्ट किया हुआ · $size';
  }

  @override
  String get saveToDevice => 'डिवाइस में सेव करें';

  @override
  String get saved => 'सेव हो गया';

  @override
  String get savedToDevice => 'आपके डिवाइस में सेव हो गया';

  @override
  String couldNotSave(String error) {
    return 'सेव नहीं हो सका: $error';
  }

  @override
  String get share => 'शेयर करें';

  @override
  String get exportAnother => 'फिर से एक्सपोर्ट करें';

  @override
  String get exportFailed => 'एक्सपोर्ट नहीं हो सका';

  @override
  String get backToOptions => 'विकल्पों पर वापस';

  @override
  String get interrupted => 'एक एक्सपोर्ट बीच में रुक गया था';

  @override
  String get interruptedHint => 'जहाँ रुका था वहीं से जारी रखें';

  @override
  String get resume => 'जारी रखें';

  @override
  String exportingTitle(String title) {
    return '$title एक्सपोर्ट हो रहा है';
  }

  @override
  String exportedNotice(String title) {
    return '$title एक्सपोर्ट हो गया';
  }

  @override
  String get previewQuality => 'प्रीव्यू क्वालिटी';

  @override
  String get previewAuto => 'अपने-आप';

  @override
  String get previewAutoHint => 'इस फ़ोन के लिए चुनी गई';

  @override
  String get previewSmooth => 'स्मूद';

  @override
  String get previewSmoothHint => 'हल्का प्रीव्यू, बिना रुके प्लेबैक';

  @override
  String get previewBalanced => 'संतुलित';

  @override
  String get previewBalancedHint => 'बीच का रास्ता';

  @override
  String get previewSharp => 'साफ़';

  @override
  String get previewSharpHint => 'पूरी डिटेल, अटक सकता है';

  @override
  String get previewNote => 'एक्सपोर्ट हमेशा पूरी क्वालिटी में होते हैं।';

  @override
  String get language => 'भाषा';

  @override
  String get systemLanguage => 'फ़ोन की भाषा';

  @override
  String get storage => 'स्टोरेज';

  @override
  String get storageProxies => 'वीडियो प्रीव्यू';

  @override
  String get storageThumbnails => 'थंबनेल';

  @override
  String get storageAudio => 'डिकोड किया गया ऑडियो';

  @override
  String get storageExports => 'पूरे हुए एक्सपोर्ट';

  @override
  String get storageIncoming => 'मिली हुई फ़ाइलें';

  @override
  String get storageNote => 'ज़रूरत पड़ने पर ये सब फिर से बन जाते हैं।';

  @override
  String get clear => 'साफ़ करें';

  @override
  String get diagnostics => 'डायग्नोस्टिक्स';

  @override
  String get shareDiagnostics => 'डायग्नोस्टिक्स शेयर करें';

  @override
  String get diagnosticsNote =>
      'आप शेयर न करें तो कुछ भी आपके फ़ोन से बाहर नहीं जाता।';

  @override
  String get about => 'जानकारी';

  @override
  String get licenses => 'ओपन-सोर्स लाइसेंस';

  @override
  String get navHome => 'होम';

  @override
  String get navProjects => 'प्रोजेक्ट';

  @override
  String get navTemplates => 'टेम्पलेट';

  @override
  String get comingSoon => 'इस अपडेट में आ रहा है';

  @override
  String get quickStart => 'झटपट शुरू करें';

  @override
  String get recent => 'हाल के';

  @override
  String get viewAll => 'सभी देखें';

  @override
  String get recentEmpty => 'आपके प्रोजेक्ट यहाँ दिखेंगे';

  @override
  String get justNow => 'अभी-अभी';

  @override
  String minutesAgo(int n) {
    return '$n मिनट पहले';
  }

  @override
  String hoursAgo(int n) {
    return '$n घंटे पहले';
  }

  @override
  String get yesterday => 'कल';

  @override
  String daysAgo(int n) {
    return '$n दिन पहले';
  }

  @override
  String fps(int n) {
    return '$n fps';
  }

  @override
  String get search => 'खोजें';

  @override
  String get importProject => 'प्रोजेक्ट फ़ाइल इंपोर्ट करें';

  @override
  String get rename => 'नाम बदलें';

  @override
  String get open => 'खोलें';

  @override
  String get renameTitle => 'प्रोजेक्ट का नाम बदलें';

  @override
  String get name => 'नाम';

  @override
  String get save => 'सेव करें';

  @override
  String get today => 'आज';

  @override
  String get thisWeek => 'इस हफ़्ते';

  @override
  String get earlier => 'पहले';

  @override
  String get groups => 'ग्रुप';

  @override
  String get elements => 'एलिमेंट';

  @override
  String get sortRecent => 'हाल के';

  @override
  String get sortName => 'नाम';

  @override
  String get sortLength => 'अवधि';

  @override
  String sortBy(String order) {
    return 'क्रम: $order';
  }

  @override
  String get importShort => 'इंपोर्ट';

  @override
  String get searchProjects => 'प्रोजेक्ट और ग्रुप खोजें';

  @override
  String get noGroups => 'अभी कोई ग्रुप नहीं';

  @override
  String get noGroupsHint =>
      'क्लाइंट, सीरीज़ या स्कूल के काम को साथ रखने के लिए प्रोजेक्ट को ग्रुप करें।';

  @override
  String get noElements => 'अभी कोई एलिमेंट नहीं';

  @override
  String get noElementsHint =>
      'एलिमेंट दोबारा इस्तेमाल होने वाले हिस्से हैं — जैसे लोगो स्टिंग, लोअर थर्ड — जिन्हें आप प्रोजेक्ट में डालते हैं।';

  @override
  String get newGroup => 'नया ग्रुप';

  @override
  String projectsInGroup(int n) {
    return '$n प्रोजेक्ट';
  }

  @override
  String get newInGroup => 'ग्रुप में नया';

  @override
  String get moveToGroup => 'ग्रुप में ले जाएँ';

  @override
  String get noGroup => 'कोई ग्रुप नहीं';

  @override
  String get renameGroup => 'ग्रुप का नाम बदलें';

  @override
  String get deleteGroup => 'ग्रुप मिटाएँ';

  @override
  String deleteGroupTitle(String name) {
    return 'ग्रुप “$name” मिटाएँ?';
  }

  @override
  String get deleteGroupBody =>
      'इसके प्रोजेक्ट बने रहेंगे; बस ग्रुप से बाहर हो जाएँगे।';

  @override
  String get groupName => 'ग्रुप का नाम';

  @override
  String get all => 'सभी';

  @override
  String get searchHint =>
      'टाइटल, ग्रुप के नाम और 9:16 जैसे फ़ॉर्मैट से मिलान करता है।';

  @override
  String noMatches(String query) {
    return '“$query” से कुछ नहीं मिला';
  }

  @override
  String get newElement => 'नया एलिमेंट';

  @override
  String get templatesHint => 'तैयार प्रोजेक्ट से शुरू करें और उसे अपना बनाएँ।';

  @override
  String get modeProject => 'प्रोजेक्ट';

  @override
  String get modeElement => 'एलिमेंट';

  @override
  String get frame => 'फ़्रेम';

  @override
  String get resolution => 'रेज़ोल्यूशन';

  @override
  String get background => 'बैकग्राउंड';

  @override
  String get saveToGroup => 'ग्रुप में सेव करें';

  @override
  String get createProjectButton => 'प्रोजेक्ट बनाएँ';

  @override
  String get createElementButton => 'एलिमेंट बनाएँ';

  @override
  String get frameStory => 'स्टोरी';

  @override
  String get frameVideo => 'वीडियो';

  @override
  String get frameFeed => 'फ़ीड';

  @override
  String get frameSquare => 'स्क्वेयर';

  @override
  String get frameClassic => 'क्लासिक';

  @override
  String get frameCinema => 'सिनेमा';

  @override
  String get frameCustom => 'कस्टम';

  @override
  String untitledOn(String date) {
    return 'बिना नाम · $date';
  }

  @override
  String elementN(int n) {
    return 'एलिमेंट $n';
  }

  @override
  String get elementWhere =>
      'प्रोजेक्ट → एलिमेंट और एडिटर में जोड़ें → मेरे एलिमेंट में सेव होता है। 5 सेकंड से शुरू होता है।';

  @override
  String ratioLocked(String ratio) {
    return 'अनुपात लॉक · $ratio';
  }

  @override
  String get ratioFree => 'मुक्त अनुपात';

  @override
  String evenMax(int max) {
    return 'सम संख्याएँ · अधिकतम $max';
  }

  @override
  String get colorBlack => 'काला';

  @override
  String get colorWhite => 'सफ़ेद';

  @override
  String get colorGrey => 'स्लेटी';

  @override
  String get colorOrange => 'नारंगी';

  @override
  String get colorTransparent => 'पारदर्शी';

  @override
  String get colorCustom => 'कस्टम रंग';

  @override
  String customSize(int width, int height) {
    return 'कस्टम · $width × $height px';
  }

  @override
  String pixels(int width, int height) {
    return '$width × $height px';
  }

  @override
  String get lockRatio => 'अनुपात लॉक करें';

  @override
  String get swapOrientation => 'पोर्ट्रेट और लैंडस्केप बदलें';

  @override
  String toGroup(String group) {
    return '→ $group';
  }

  @override
  String newGroupNamed(String group) {
    return '→ $group (नया)';
  }

  @override
  String get width => 'चौड़ाई';

  @override
  String get height => 'ऊँचाई';

  @override
  String get add => 'जोड़ें';

  @override
  String get swipeForMore => 'और देखने के लिए स्वाइप करें →';

  @override
  String get addMedia => 'मीडिया';

  @override
  String get addText => 'टेक्स्ट';

  @override
  String get addShape => 'आकृति';

  @override
  String get addAudio => 'ऑडियो';

  @override
  String get addDraw => 'ड्रॉ';

  @override
  String get addPen => 'पेन';

  @override
  String get addElements => 'एलिमेंट';

  @override
  String get addCamera => 'कैमरा';

  @override
  String get addNull => 'नल';

  @override
  String get addAdjustment => 'एडजस्टमेंट';

  @override
  String get split => 'स्प्लिट';

  @override
  String get group => 'ग्रुप करें';

  @override
  String get ungroup => 'ग्रुप हटाएँ';

  @override
  String get points => 'पॉइंट';

  @override
  String get deselect => 'चयन हटाएँ';

  @override
  String layersSelected(int n) {
    return '$n लेयर';
  }

  @override
  String get propTransform => 'ट्रांसफ़ॉर्म और 3D';

  @override
  String get propFill => 'फ़िल और रंग';

  @override
  String get propOutline => 'आउटलाइन और शैडो';

  @override
  String get propText => 'टेक्स्ट';

  @override
  String get propSpeed => 'स्पीड और वॉल्यूम';

  @override
  String get propVolume => 'वॉल्यूम';

  @override
  String get propCamera => 'कैमरा';

  @override
  String get propBlend => 'ब्लेंड और क्लिप';

  @override
  String get propMotion => 'मोशन';

  @override
  String get propEffects => 'इफ़ेक्ट';

  @override
  String get autoKey => 'ऑटो-की';

  @override
  String get noElementsToInsert =>
      'अभी कोई एलिमेंट नहीं। नया प्रोजेक्ट → एलिमेंट से बनाएँ।';

  @override
  String get done => 'हो गया';

  @override
  String get penMode => 'पेन';

  @override
  String get penEditMode => 'पेन · पॉइंट एडिट करें';

  @override
  String get drawMode => 'ड्रॉ';

  @override
  String get penHint =>
      'पॉइंट जोड़ने के लिए टैप करें, कर्व के लिए खींचें, बंद करने के लिए पहले पॉइंट पर टैप करें।';

  @override
  String get penEditHint => 'पॉइंट और हैंडल खींचें।';

  @override
  String get undoPoint => 'आख़िरी पॉइंट हटाएँ';

  @override
  String get precisionPad =>
      'आख़िरी पॉइंट को थोड़ा खिसकाने के लिए यहाँ स्लाइड करें';

  @override
  String get brushSize => 'साइज़';

  @override
  String get brushPen => 'पेन';

  @override
  String get brushBrush => 'ब्रश';

  @override
  String get brushMarker => 'मार्कर';

  @override
  String get brushEraser => 'इरेज़र';

  @override
  String get textMode => 'टेक्स्ट';

  @override
  String get defaultFont => 'डिफ़ॉल्ट';

  @override
  String get textSize => 'साइज़';

  @override
  String get textColour => 'टेक्स्ट का रंग';

  @override
  String get alignment => 'अलाइनमेंट';

  @override
  String get photosVideos => 'फ़ोटो और वीडियो';

  @override
  String get photosVideosHint => 'आपकी गैलरी, कोई अतिरिक्त अनुमति नहीं';

  @override
  String get filesSource => 'फ़ाइलें';

  @override
  String get filesHint => 'ProRes, GIF, PNG सीक्वेंस और दूसरे ऐप्स के फ़ोल्डर';

  @override
  String get mediaNote => 'नया मीडिया प्लेहेड पर अपने अलग ट्रैक पर आता है।';

  @override
  String get myElements => 'मेरे एलिमेंट';

  @override
  String get newElementHint => 'नया प्रोजेक्ट → एलिमेंट से बनाएँ।';

  @override
  String get kindFrame => 'फ़्रेम';

  @override
  String get kindPackage => 'पैकेज';

  @override
  String get advanced => 'एडवांस्ड';

  @override
  String get container => 'कंटेनर';

  @override
  String get encoder => 'एनकोडर';

  @override
  String get encoderAuto => 'अपने-आप';

  @override
  String get encoderHardware => 'हार्डवेयर';

  @override
  String get encoderSoftware => 'सॉफ़्टवेयर';

  @override
  String get needsWebm => 'WebM · VP9 ज़रूरी';

  @override
  String get notOnThisPhone => 'इस फ़ोन पर उपलब्ध नहीं';

  @override
  String aboutSize(String size) {
    return '≈ $size';
  }

  @override
  String aboutTime(String time) {
    return 'एक्सपोर्ट में ≈ $time';
  }

  @override
  String freeSpace(String size) {
    return '$size खाली';
  }

  @override
  String get presets => 'प्रीसेट';

  @override
  String get lastUsed => 'पिछली बार इस्तेमाल किया';

  @override
  String get saveCurrent => 'मौजूदा सेव करें';

  @override
  String get presetName => 'प्रीसेट का नाम';

  @override
  String exportKind(String kind) {
    return '$kind एक्सपोर्ट करें';
  }

  @override
  String get exporting => 'एक्सपोर्ट हो रहा है';

  @override
  String get frames => 'फ़्रेम';

  @override
  String get speed => 'स्पीड';

  @override
  String get timeLeft => 'बाकी';

  @override
  String get soFar => 'अब तक';

  @override
  String get stageRender => 'रेंडर';

  @override
  String get stageEncode => 'एनकोड';

  @override
  String get stageAudio => 'ऑडियो';

  @override
  String get stagePackage => 'पैकेज';

  @override
  String get stageVerify => 'जाँच';

  @override
  String get leaveHint =>
      'आप motionZ से बाहर जा सकते हैं — एक्सपोर्ट चलता रहेगा और पूरा होने पर आपको बताया जाएगा।';

  @override
  String get holdToCancel => 'रद्द करने के लिए दबाकर रखें';

  @override
  String get turbo => 'टर्बो';

  @override
  String get turboHint =>
      'सबसे तेज़ एक्सपोर्ट के लिए लाइव प्रीव्यू छिपा देता है';

  @override
  String get doneTitle => 'हो गया';

  @override
  String exportedIn(String time) {
    return '$time में एक्सपोर्ट हुआ';
  }

  @override
  String get exportAgainAs => 'इस रूप में फिर एक्सपोर्ट करें';

  @override
  String get backToEditor => 'एडिटर पर वापस';

  @override
  String failedAt(int percent) {
    return '$percent% पर रुक गया';
  }

  @override
  String get projectSafe => 'आपका प्रोजेक्ट सुरक्षित है — कुछ भी नहीं बदला।';

  @override
  String get fixSoftware => 'सॉफ़्टवेयर एनकोडर आज़माएँ';

  @override
  String get fixSoftwareHint => 'धीमा, पर हर फ़ोन पर चलता है';

  @override
  String get fixLower => '1080p पर घटाएँ';

  @override
  String get fixLowerHint => 'वही कोडेक, कम पिक्सेल';

  @override
  String get fixH264 => 'H.264 पर जाएँ';

  @override
  String get fixH264Hint => 'सबसे ज़्यादा चलने वाला कोडेक';

  @override
  String get fixFreeSpace => 'जगह खाली करें';

  @override
  String get fixFreeSpaceHint =>
      'सेटिंग में कैश साफ़ करें, फिर दोबारा कोशिश करें';

  @override
  String get fixTryAgain => 'फिर कोशिश करें';

  @override
  String get fixTryAgainHint => 'वही सेटिंग';

  @override
  String get whyFailed => 'क्यों रुका';

  @override
  String get tryThese => 'इनमें से कोई आज़माएँ';

  @override
  String get defaultFormat => 'डिफ़ॉल्ट फ़ॉर्मैट';

  @override
  String get saveDefault => 'डिफ़ॉल्ट के रूप में सेव करें';

  @override
  String get yourStudio => 'आपका स्टूडियो';

  @override
  String studioCounts(int projects, int elements) {
    return '$projects प्रोजेक्ट · $elements एलिमेंट';
  }

  @override
  String get appearance => 'दिखावट';

  @override
  String get themeSystem => 'सिस्टम';

  @override
  String get themeDark => 'डार्क';

  @override
  String get themeLight => 'लाइट';

  @override
  String get keepEditorDark => 'एडिटर डार्क रखें';

  @override
  String get keepEditorDarkHint => 'कैनवस पर रंग डार्क में सबसे सही दिखते हैं';

  @override
  String get reduceMotion => 'मोशन कम करें';

  @override
  String get reduceMotionHint => 'कम उछाल, कोई पैरालैक्स नहीं';

  @override
  String get editorSection => 'एडिटर';

  @override
  String get newProjects => 'नए प्रोजेक्ट';

  @override
  String get rememberLastUsed => 'पिछली बार के फ़ॉर्मैट से शुरू करें';

  @override
  String get rememberLastUsedHint => 'वरना नीचे दिया डिफ़ॉल्ट फ़ॉर्मैट';

  @override
  String get clearAll => 'सब साफ़ करें';

  @override
  String storageUsed(String size) {
    return '$size कैश';
  }

  @override
  String get help => 'मदद';

  @override
  String get sendFeedback => 'फ़ीडबैक भेजें';

  @override
  String get sendFeedbackHint => 'आइडिया, बग, कुछ भी';

  @override
  String get privacyTerms => 'प्राइवेसी और शर्तें';

  @override
  String get privacyTermsHint =>
      'संक्षेप में: आपके प्रोजेक्ट कभी आपके फ़ोन से बाहर नहीं जाते';

  @override
  String get privacy => 'प्राइवेसी';

  @override
  String get terms => 'शर्तें';

  @override
  String get draft => 'ड्राफ़्ट';

  @override
  String get followUs => 'हमें फ़ॉलो करें';

  @override
  String version(String version) {
    return 'वर्शन $version';
  }

  @override
  String get replayIntro => 'इंट्रो फिर से देखें';

  @override
  String get feedbackTitle => 'फ़ीडबैक';

  @override
  String get feedbackKind => 'यह किस बारे में है?';

  @override
  String get feedbackIdea => 'आइडिया';

  @override
  String get feedbackBug => 'बग';

  @override
  String get feedbackOther => 'अन्य';

  @override
  String get feedbackHint => 'बताएँ क्या हुआ या आप क्या चाहते हैं…';

  @override
  String get includeDiagnostics => 'डिवाइस की जानकारी शामिल करें';

  @override
  String get includeDiagnosticsHint =>
      'Android वर्शन, GPU और मेमोरी — कोई प्रोजेक्ट या मीडिया नहीं';

  @override
  String get send => 'भेजें';

  @override
  String get noEmailApp => 'कोई ईमेल ऐप नहीं मिला';

  @override
  String get privacySummary =>
      'motionZ ऑफ़लाइन काम करता है। कोई अकाउंट नहीं, कोई विज्ञापन नहीं, कोई ट्रैकिंग नहीं। आपके प्रोजेक्ट, मीडिया और एक्सपोर्ट इसी डिवाइस पर रहते हैं, जब तक आप उन्हें शेयर न करें।';

  @override
  String get introTitle => 'मोशन, आपके फ़ोन पर';

  @override
  String get introBody =>
      'कीफ़्रेम, इफ़ेक्ट, टेक्स्ट और 4K एक्सपोर्ट — आपकी जेब में पूरा मोशन स्टूडियो। टूल्स को इधर-उधर घुमाकर देखें।';

  @override
  String get introStart => 'बनाना शुरू करें';

  @override
  String get introSkip => 'छोड़ें';

  @override
  String get toolKeyframes => 'कीफ़्रेम';

  @override
  String get toolEffects => 'इफ़ेक्ट';

  @override
  String get toolMasks => 'मास्क';

  @override
  String get toolExport4k => '4K एक्सपोर्ट';

  @override
  String get toolCurves => 'कर्व';

  @override
  String get toolScripting => 'स्क्रिप्टिंग';

  @override
  String get interfaceScale => 'इंटरफ़ेस का आकार';

  @override
  String get interfaceScaleHint =>
      'सब कुछ बड़ा या छोटा करें। लागू करने के लिए छोड़ें।';

  @override
  String get interfaceScaleReset => 'रीसेट करें';

  @override
  String get yourTemplates => 'आपके टेम्पलेट';

  @override
  String get yourTemplatesHint =>
      'आपके इंपोर्ट या सेव किए गए प्रोजेक्ट। किसी पर टैप करके उससे नया प्रोजेक्ट शुरू करें।';

  @override
  String get noTemplates => 'अभी कोई टेम्पलेट नहीं';

  @override
  String get noTemplatesHint =>
      'किसी की शेयर की गई .mzp फ़ाइल इंपोर्ट करें, या अपने किसी प्रोजेक्ट को उसके ••• मेनू से टेम्पलेट के रूप में सेव करें।';

  @override
  String get importMzp => '.mzp इंपोर्ट करें';

  @override
  String get importMzpHint => 'सिर्फ़ motionZ फ़ाइलें';

  @override
  String get uploadXml => 'XML फ़ाइल अपलोड करें';

  @override
  String get uploadXmlHint => '.mzp में बदल जाती है';

  @override
  String get comingSoonBadge => 'जल्द';

  @override
  String get xmlComingSoon => 'XML इंपोर्ट जल्द आ रहा है';

  @override
  String get templatesAll => 'सभी';

  @override
  String get templatesImported => 'इंपोर्ट किए';

  @override
  String get templatesSaved => 'सेव किए';

  @override
  String get recentlyAdded => 'हाल ही में जोड़े गए';

  @override
  String templateImportedWhen(String when) {
    return 'इंपोर्ट किया · $when';
  }

  @override
  String templateSavedFrom(String title) {
    return 'सेव किया · $title से';
  }

  @override
  String templateSavedWhen(String when) {
    return 'सेव किया · $when';
  }

  @override
  String templateAdded(String name) {
    return '$name आपके टेम्पलेट में जोड़ा गया';
  }

  @override
  String get useTemplate => 'इस्तेमाल करें';

  @override
  String get notMzpTitle => 'यह motionZ फ़ाइल नहीं है';

  @override
  String notMzpBody(String name) {
    return '“$name” .mzp पैकेज नहीं है, इसलिए इसे इंपोर्ट नहीं किया जा सकता। यहाँ सिर्फ़ motionZ से एक्सपोर्ट की गई .mzp फ़ाइलें काम करती हैं।';
  }

  @override
  String get chooseAnother => 'दूसरी चुनें';

  @override
  String get newProjectFromTemplate => 'इससे नया प्रोजेक्ट शुरू करें';

  @override
  String get shareMzp => '.mzp फ़ाइल शेयर करें';

  @override
  String get removeFromLibrary => 'लाइब्रेरी से हटाएँ';

  @override
  String get removeFromLibraryHint =>
      'इससे बनाए गए प्रोजेक्ट जैसे हैं वैसे ही रहेंगे';

  @override
  String removeTemplateTitle(String name) {
    return '“$name” को अपने टेम्पलेट से हटाएँ?';
  }

  @override
  String get remove => 'हटाएँ';

  @override
  String get saveAsTemplate => 'टेम्पलेट के रूप में सेव करें';

  @override
  String savedAsTemplate(String name) {
    return '$name आपके टेम्पलेट में सेव हुआ';
  }

  @override
  String get starters => 'शुरुआती';

  @override
  String get searchTemplates => 'टेम्पलेट खोजें';

  @override
  String get viewTemplates => 'देखें';

  @override
  String get templatesTabEmptyHint =>
      'या अपने किसी प्रोजेक्ट को टेम्पलेट के रूप में सेव करें';

  @override
  String get templateTag => 'टेम्पलेट';

  @override
  String editFailed(String reason) {
    return 'यह नहीं हो सका: $reason';
  }

  @override
  String get libraryLoadFailed => 'आपके प्रोजेक्ट लोड नहीं हो सके';

  @override
  String get retry => 'फिर से कोशिश करें';

  @override
  String studioTemplates(int count) {
    return '$count टेम्पलेट';
  }

  @override
  String get templatesFilterEmpty => 'यहाँ अभी कोई नहीं';

  @override
  String get starterTitleCard => 'टाइटल कार्ड';

  @override
  String get starterStory => 'स्टोरी';

  @override
  String get starterCards => '3D कार्ड';

  @override
  String get starterLowerThird => 'लोअर थर्ड';

  @override
  String copyOf(String title) {
    return '$title (कॉपी)';
  }

  @override
  String get undo => 'पूर्ववत करें';

  @override
  String undoNamed(String action) {
    return '$action पूर्ववत करें';
  }

  @override
  String get redo => 'फिर से करें';

  @override
  String get previousFrame => 'पिछला फ़्रेम';

  @override
  String get nextFrame => 'अगला फ़्रेम';

  @override
  String get play => 'चलाएँ';

  @override
  String get pause => 'रोकें';

  @override
  String get zoomIn => 'ज़ूम इन';

  @override
  String get zoomOut => 'ज़ूम आउट';

  @override
  String get timelineAddMedia => 'मीडिया जोड़ें';

  @override
  String get timelineAddMusic => 'संगीत जोड़ें';

  @override
  String get timelineLabel => 'टाइमलाइन';

  @override
  String get timelineHint =>
      'चुनने के लिए क्लिप पर टैप करें, स्क्रब करने के लिए खींचें';

  @override
  String get canvasLabel => 'कैनवास';

  @override
  String get canvasHint =>
      'चुनने के लिए लेयर पर टैप करें, हिलाने के लिए खींचें';

  @override
  String get edit => 'एडिट करें';

  @override
  String get rotateAndScale => 'घुमाएँ और स्केल करें';

  @override
  String get showThisPage => 'यह पेज दिखाएँ';

  @override
  String get showEverySection => 'सभी सेक्शन दिखाएँ';

  @override
  String get selectALayer => 'एक लेयर चुनें';

  @override
  String get scale => 'स्केल';

  @override
  String get rotation => 'रोटेशन';

  @override
  String get opacity => 'अपारदर्शिता';

  @override
  String get colour => 'रंग';

  @override
  String get styleCorners => 'कोने';

  @override
  String get styleFont => 'फ़ॉन्ट';

  @override
  String get styleRegular => 'रेगुलर';

  @override
  String get styleBold => 'बोल्ड';

  @override
  String get alignLeft => 'बाएँ';

  @override
  String get alignCentre => 'बीच';

  @override
  String get alignRight => 'दाएँ';

  @override
  String get alignJustify => 'जस्टिफ़ाई';

  @override
  String get styleSpacing => 'स्पेसिंग';

  @override
  String get styleLines => 'लाइनें';

  @override
  String get styleFill => 'फ़िल';

  @override
  String get fillNone => 'कोई नहीं';

  @override
  String get fillSolid => 'सॉलिड';

  @override
  String get fillLinear => 'लीनियर';

  @override
  String get fillRadial => 'रेडियल';

  @override
  String get fillSweep => 'स्वीप';

  @override
  String get gradientFrom => 'से';

  @override
  String get gradientTo => 'तक';

  @override
  String get styleOutline => 'आउटलाइन';

  @override
  String get strokeInside => 'अंदर';

  @override
  String get strokeCentre => 'बीच';

  @override
  String get strokeOutside => 'बाहर';

  @override
  String get styleDashed => 'डैश वाली';

  @override
  String get trimFrom => 'ट्रिम शुरू';

  @override
  String get trimTo => 'ट्रिम अंत';

  @override
  String get styleShadow => 'शैडो';

  @override
  String get styleBlur => 'ब्लर';

  @override
  String get styleDistance => 'दूरी';

  @override
  String get styleGlow => 'ग्लो';

  @override
  String get styleRadius => 'रेडियस';

  @override
  String get styleStrength => 'तीव्रता';

  @override
  String get styleBorder => 'बॉर्डर';

  @override
  String get composeThreeD => '3D';

  @override
  String get composeDepth => 'गहराई';

  @override
  String get composeTiltX => 'झुकाव X';

  @override
  String get composeTiltY => 'झुकाव Y';

  @override
  String get cameraPerspective => 'पर्सपेक्टिव';

  @override
  String get cameraFlat => 'फ़्लैट';

  @override
  String get cameraLens => 'लेंस';

  @override
  String get cameraFog => 'कोहरा';

  @override
  String get cameraFogFar => 'कोहरे की दूरी';

  @override
  String get cameraDepthOfField => 'डेप्थ ऑफ़ फ़ील्ड';

  @override
  String get cameraFocus => 'फ़ोकस';

  @override
  String get retimeOff => 'बंद';

  @override
  String get retimeStretch => 'खींचें';

  @override
  String get retimeFreezeEnd => 'अंत फ़्रीज़';

  @override
  String get retimeLoop => 'लूप';

  @override
  String get retimeLoopToFit => 'फ़िट होने तक लूप';

  @override
  String get retimePlayOnce => 'एक बार';

  @override
  String get groupPassThrough => 'पास-थ्रू';

  @override
  String get groupIsolated => 'अलग';

  @override
  String get groupFixedSize => 'तय साइज़';

  @override
  String get groupFillClip => 'क्लिप भरें';

  @override
  String get groupShowBackground => 'बैकग्राउंड दिखाएँ';

  @override
  String get composeTiming => 'टाइमिंग';

  @override
  String get composeSpeed => 'स्पीड';

  @override
  String get clipReverse => 'रिवर्स';

  @override
  String get clipLoop => 'लूप';

  @override
  String get clipFreezeFrame => 'फ़्रीज़ फ़्रेम';

  @override
  String get clipTimeRemap => 'टाइम रीमैप';

  @override
  String get clipShows => 'दिखाता है';

  @override
  String get textAnimation => 'टेक्स्ट एनिमेशन';

  @override
  String get addTextAnimation => 'टेक्स्ट एनिमेशन जोड़ें';

  @override
  String get textAnimator => 'एनिमेटर';

  @override
  String get animatorAmount => 'मात्रा';

  @override
  String get animatorTypewriter => 'टाइपराइटर';

  @override
  String get animatorFadeUp => 'ऊपर फ़ेड';

  @override
  String get animatorPopWords => 'शब्द पॉप';

  @override
  String get animatorWave => 'लहर';

  @override
  String get animatorScramble => 'स्क्रैम्बल';

  @override
  String get followLayer => 'लेयर फ़ॉलो करें';

  @override
  String get none => 'कोई नहीं';

  @override
  String get motionShake => 'शेक';

  @override
  String get shakeTwist => 'ट्विस्ट';

  @override
  String get shakeSettle => 'शांत (से.)';

  @override
  String get followPath => 'पाथ फ़ॉलो करें';

  @override
  String get followOrient => 'पाथ के साथ घूमे';

  @override
  String get followAlong => 'स्थिति';

  @override
  String get morphInto => 'इसमें मॉर्फ़ करें';

  @override
  String get morph => 'मॉर्फ़';

  @override
  String get blendNormal => 'सामान्य';

  @override
  String get blendDarken => 'डार्कन';

  @override
  String get blendMultiply => 'मल्टीप्लाई';

  @override
  String get blendColorBurn => 'कलर बर्न';

  @override
  String get blendLinearBurn => 'लीनियर बर्न';

  @override
  String get blendDarkerColor => 'गहरा रंग';

  @override
  String get blendLighten => 'लाइटन';

  @override
  String get blendScreen => 'स्क्रीन';

  @override
  String get blendColorDodge => 'कलर डॉज';

  @override
  String get blendLinearDodge => 'लीनियर डॉज';

  @override
  String get blendLighterColor => 'हल्का रंग';

  @override
  String get blendOverlay => 'ओवरले';

  @override
  String get blendSoftLight => 'सॉफ़्ट लाइट';

  @override
  String get blendHardLight => 'हार्ड लाइट';

  @override
  String get blendVividLight => 'विविड लाइट';

  @override
  String get blendLinearLight => 'लीनियर लाइट';

  @override
  String get blendPinLight => 'पिन लाइट';

  @override
  String get blendHardMix => 'हार्ड मिक्स';

  @override
  String get blendDifference => 'डिफ़रेंस';

  @override
  String get blendExclusion => 'एक्सक्लूज़न';

  @override
  String get blendSubtract => 'घटाएँ';

  @override
  String get blendDivide => 'भाग दें';

  @override
  String get blendHue => 'ह्यू';

  @override
  String get blendSaturation => 'सैचुरेशन';

  @override
  String get blendColor => 'रंग';

  @override
  String get blendLuminosity => 'ल्यूमिनॉसिटी';

  @override
  String get blendMask => 'मास्क';

  @override
  String get blendCutout => 'कटआउट';

  @override
  String get blendIntersect => 'इंटरसेक्ट';

  @override
  String get fxBlend => 'ब्लेंड';

  @override
  String get fxClipToBelow => 'नीचे की लेयर पर क्लिप करें';

  @override
  String fxEffectsCount(int n) {
    return 'इफ़ेक्ट · $n';
  }

  @override
  String get fxAddEffect => 'इफ़ेक्ट जोड़ें';

  @override
  String get fxTurnOff => 'बंद करें';

  @override
  String get fxTurnOn => 'चालू करें';

  @override
  String get fxMoveUp => 'ऊपर ले जाएँ';

  @override
  String get fxMoveDown => 'नीचे ले जाएँ';

  @override
  String get fxFold => 'समेटें';

  @override
  String get fxShowSettings => 'सेटिंग दिखाएँ';

  @override
  String get addExpression => 'एक्सप्रेशन जोड़ें';

  @override
  String get editExpression => 'एक्सप्रेशन एडिट करें';

  @override
  String get addKeyframe => 'कीफ़्रेम जोड़ें';

  @override
  String get removeKeyframe => 'कीफ़्रेम हटाएँ';

  @override
  String get fxChooseCube => '.cube फ़ाइल चुनें';

  @override
  String get fxReplaceCube => '.cube फ़ाइल बदलें';

  @override
  String fxSearchEffects(int n) {
    return '$n इफ़ेक्ट खोजें';
  }

  @override
  String fxPreviewingLive(String name) {
    return '$name\nलाइव प्रीव्यू';
  }

  @override
  String exprTitle(String label) {
    return 'एक्सप्रेशन · $label';
  }

  @override
  String get exprWiggle => 'विगल';

  @override
  String get exprShake => 'शेक';

  @override
  String get exprLoop => 'लूप';

  @override
  String get exprPingPong => 'पिंग-पॉन्ग';

  @override
  String get exprSpin => 'स्पिन';

  @override
  String get exprPulse => 'पल्स';

  @override
  String get exprClamp => 'क्लैंप';

  @override
  String get exprApply => 'लागू करें';

  @override
  String get fontsTitle => 'फ़ॉन्ट';

  @override
  String get importFontFile => 'फ़ॉन्ट फ़ाइल इंपोर्ट करें';

  @override
  String get searchFonts => 'फ़ॉन्ट खोजें';

  @override
  String get fontsOnDevice => 'इस डिवाइस पर';

  @override
  String get fontBuiltIn => 'बिल्ट-इन';

  @override
  String get fontImported => 'इंपोर्ट किया';

  @override
  String fontDownloadFailed(String family, String error) {
    return '$family डाउनलोड नहीं हो सका: $error';
  }

  @override
  String fontImportFailed(String name, String error) {
    return '$name इंपोर्ट नहीं हो सका: $error';
  }

  @override
  String get shapesTitle => 'आकृतियाँ';

  @override
  String get shapeFilled => 'भरी हुई';

  @override
  String get shapeRectangle => 'आयत';

  @override
  String get shapeRounded => 'गोल कोने';

  @override
  String get shapeEllipse => 'अंडाकार';

  @override
  String get pickFromCanvas => 'कैनवास से चुनें';

  @override
  String get coloursInProject => 'इस प्रोजेक्ट में';

  @override
  String get coloursSaved => 'सेव किए';

  @override
  String get saveColour => 'रंग सेव करें';

  @override
  String get resetValue => 'रीसेट';

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String durationSeconds(int n) {
    return '$n से.';
  }

  @override
  String get widthByHeight => 'चौ × ऊँ';

  @override
  String get widthShort => 'चौ';

  @override
  String get heightShort => 'ऊँ';

  @override
  String get unitPx => 'px';

  @override
  String get unitFps => 'fps';

  @override
  String get gifAsStill => 'GIF स्थिर इमेज के रूप में आता है: पहला फ़्रेम';

  @override
  String get renameLayer => 'लेयर का नाम बदलें';

  @override
  String get layerShow => 'लेयर दिखाएँ';

  @override
  String get layerHide => 'लेयर छिपाएँ';

  @override
  String get layerReorder => 'क्रम बदलने के लिए खींचें';

  @override
  String get layersNewOnTop => 'नई लेयर सबसे ऊपर आती हैं';

  @override
  String get previousKeyframe => 'पिछला कीफ़्रेम';

  @override
  String get nextKeyframe => 'अगला कीफ़्रेम';

  @override
  String get loopOn => 'लूप चालू';

  @override
  String get loopOff => 'लूप बंद';

  @override
  String get more => 'और';

  @override
  String get toolTransform => 'ट्रांसफ़ॉर्म';

  @override
  String get toolFill => 'रंग';

  @override
  String get toolOutline => 'आउटलाइन';

  @override
  String get toolBlend => 'ब्लेंड';

  @override
  String get toolLayer => 'लेयर';

  @override
  String get bringForward => 'आगे लाएँ';

  @override
  String get sendBackward => 'पीछे भेजें';

  @override
  String get bringToFront => 'सबसे आगे लाएँ';

  @override
  String get sendToBack => 'सबसे पीछे भेजें';

  @override
  String get layerVisible => 'दिखाएँ';

  @override
  String get fullScreen => 'पूरी स्क्रीन';

  @override
  String get exitFullScreen => 'पूरी स्क्रीन से बाहर निकलें';

  @override
  String get trMove => 'खिसकाएँ';

  @override
  String get trRotate => 'घुमाएँ';

  @override
  String get trSkew => 'तिरछा';

  @override
  String get tr3d => '3D';

  @override
  String get trSliders => 'स्लाइडर';

  @override
  String get trMovePad => 'मूव पैड: लेयर खिसकाने के लिए खींचें';

  @override
  String get trMoveHint => 'खिसकाने के लिए खींचें · 2 उँगलियाँ = बारीक';

  @override
  String get trSnap => 'स्नैप';

  @override
  String get trSnap15 => '15° स्नैप';

  @override
  String get trReset => 'रीसेट';

  @override
  String get trFlat => 'सपाट';

  @override
  String get trFit => 'फ़िट';

  @override
  String get trFill => 'भरें';

  @override
  String get trFlip => 'पलटें';

  @override
  String get trLink => 'चौड़ाई और ऊँचाई जुड़ी रखें';

  @override
  String get trSkewX => 'तिरछा X';

  @override
  String get trSkewY => 'तिरछा Y';

  @override
  String get trTiltPad => 'टिल्ट पैड: लेयर को 3D में झुकाने के लिए खींचें';

  @override
  String get trTiltHint => '↔ झुकाव Y · ↕ झुकाव X';

  @override
  String trTurns(int turns, int rest) {
    String _temp0 = intl.Intl.pluralLogic(
      turns,
      locale: localeName,
      other: '$turns चक्कर',
      one: '1 चक्कर',
    );
    return '$_temp0 + $rest°';
  }

  @override
  String get easeButton => 'ईज़िंग';

  @override
  String easeInto(int index, int count) {
    return 'कीफ़्रेम $index / $count तक';
  }

  @override
  String get easeNeedsTwo =>
      'बीच की चाल को आकार देने के लिए दूसरा कीफ़्रेम जोड़ें।';

  @override
  String get easePlaySegment => 'यह हिस्सा चलाएँ';

  @override
  String get easeApplyAll => 'सभी कीफ़्रेम पर लागू करें';

  @override
  String get easeCopy => 'ईज़िंग कॉपी करें';

  @override
  String get easePaste => 'ईज़िंग पेस्ट करें';

  @override
  String get easeMirror => 'उलटें';

  @override
  String get easeCurve => 'कर्व';

  @override
  String get easeSpring => 'स्प्रिंग';

  @override
  String get easeSteps => 'सीढ़ियाँ';

  @override
  String get easeHold => 'रोकें';

  @override
  String get easeBounce => 'उछाल';

  @override
  String get easeElastic => 'लचीला';

  @override
  String get easeSwing => 'झूला';

  @override
  String get easeWiggle => 'कंपन';

  @override
  String get easeLinear => 'सीधा';

  @override
  String get easeIn => 'धीमी शुरुआत';

  @override
  String get easeOut => 'धीमा अंत';

  @override
  String get easeInOut => 'धीमी शुरुआत और अंत';

  @override
  String get easeGraph => 'ईज़िंग कर्व: बदलने के लिए हैंडल खींचें';

  @override
  String get easeBounces => 'उछाल';

  @override
  String get easeBounciness => 'उछाल की ताक़त';

  @override
  String get easeOscillations => 'दोलन';

  @override
  String get easeDecay => 'क्षय';

  @override
  String get easeAmplitude => 'आयाम';

  @override
  String get easeCycles => 'चक्र';

  @override
  String get easeSharpness => 'तीखापन';

  @override
  String get easeFrequency => 'आवृत्ति';

  @override
  String get easeMagnitude => 'ताक़त';

  @override
  String get easeSeed => 'सीड';

  @override
  String get easeStepCount => 'सीढ़ियाँ';

  @override
  String get easeSmoothing => 'चिकनापन';

  @override
  String get psTitle => 'प्रोजेक्ट सेटिंग्स';

  @override
  String get psApply => 'लागू करें';

  @override
  String get psReframe => 'फ़्रेम बदलने पर लेयर';

  @override
  String get psKeep => 'आकार रखें';

  @override
  String get psSwap => 'चौड़ाई और ऊँचाई बदलें';

  @override
  String psSummary(String length, int layers, String time) {
    return 'अवधि $length · $layers लेयर · $time संपादित';
  }

  @override
  String psHours(int hours, int minutes) {
    return '$hours घं $minutes मि';
  }

  @override
  String psMinutes(int minutes) {
    return '$minutes मि';
  }

  @override
  String get timelineFit => 'फ़िट';

  @override
  String get splitHere => 'यहाँ काटें';

  @override
  String get alignTop => 'ऊपर';

  @override
  String get alignMiddle => 'बीच';

  @override
  String get alignBottom => 'नीचे';

  @override
  String get alignToCanvas => 'कैनवास से';

  @override
  String get alignToSelection => 'चयन से';

  @override
  String get distribute => 'बराबर फैलाएँ';

  @override
  String get distributeVertically => 'लंबवत फैलाएँ';

  @override
  String selectedCount(int count) {
    return '$count चुने गए';
  }

  @override
  String get selectAll => 'सभी चुनें';

  @override
  String get copyLayers => 'लेयर कॉपी करें';

  @override
  String get lineUp => 'समय में क्रम से लगाएँ';

  @override
  String get selectLayers => 'लेयर चुनें…';

  @override
  String layerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count लेयर',
      one: '1 लेयर',
    );
    return '$_temp0';
  }

  @override
  String get withKeyframes => 'कीफ़्रेम सहित';

  @override
  String get pasteLayers => 'लेयर पेस्ट करें';

  @override
  String get atThePlayhead => 'प्लेहेड पर';

  @override
  String get copyStyle => 'स्टाइल कॉपी करें';

  @override
  String get pasteStyle => 'स्टाइल पेस्ट करें';

  @override
  String get pasteStyleHint => 'फ़िल, आउटलाइन, छाया';

  @override
  String get saveAsElement => 'एलिमेंट के रूप में सहेजें';

  @override
  String get saveAsElementHint => 'किसी भी प्रोजेक्ट में उपयोग करें';

  @override
  String savedAsElement(String name) {
    return '“$name” आपके एलिमेंट में सहेजा गया';
  }

  @override
  String get layersMenu => 'लेयर मेनू';

  @override
  String get canvasTools => 'कैनवास ज़ूम और गाइड';

  @override
  String get canvasGrid => 'ग्रिड';

  @override
  String get canvasSafeAreas => 'सुरक्षित क्षेत्र';

  @override
  String get timelineShowNames => 'लेयर के नाम दिखाएँ';

  @override
  String get timelineHideNames => 'लेयर के नाम छिपाएँ';

  @override
  String get cutBefore => 'पहले काटें';

  @override
  String get cutAfter => 'बाद में काटें';

  @override
  String get cutBeforeHint => 'प्लेहेड से पहले का हिस्सा हटाएँ';

  @override
  String get cutAfterHint => 'प्लेहेड के बाद का हिस्सा हटाएँ';

  @override
  String get splitThis => 'यह क्लिप बाँटें';

  @override
  String get splitEveryLayer => 'यहाँ हर लेयर बाँटें';

  @override
  String get splitDone => '2 में बँटा';

  @override
  String splitDoneMany(int count) {
    return '$count क्लिप बँटे';
  }

  @override
  String get splitOffClip => 'प्लेहेड इस क्लिप पर नहीं है।';

  @override
  String get goToClip => 'क्लिप पर जाएँ';

  @override
  String get inTime => 'समय में';

  @override
  String get alignStarts => 'शुरुआत मिलाएँ';

  @override
  String get alignEnds => 'अंत मिलाएँ';

  @override
  String get splitAllHere => 'यहाँ सब बाँटें';

  @override
  String get tipsTitle => 'टाइमलाइन कैसे चलती है';

  @override
  String get tipsCard => 'नया: आसान टाइमलाइन';

  @override
  String get tipsShow => 'देखें कैसे';

  @override
  String get gotIt => 'समझ गया';

  @override
  String get timelineTips => 'टाइमलाइन टिप्स';

  @override
  String get tipTap => 'क्लिप पर टैप करें';

  @override
  String get tipTapBody =>
      'चुन लिया: नारंगी हैंडल, कैंची और क्विक बार दिखते हैं।';

  @override
  String get tipSlide => 'चुनी क्लिप खिसकाएँ';

  @override
  String get tipSlideBody =>
      'समय में खिसकाएँ; ऊपर या नीचे खिसकाकर दूसरी पंक्ति में रखें।';

  @override
  String get tipScroll => 'कहीं और खिसकाएँ';

  @override
  String get tipScrollBody =>
      'टाइमलाइन स्क्रॉल होती है। बिना चुनी क्लिप गलती से नहीं हिलती।';

  @override
  String get tipHold => 'देर तक दबाएँ और खिसकाएँ';

  @override
  String get tipHoldBody => 'कोई भी क्लिप चुनें और एक ही बार में खिसकाएँ।';

  @override
  String get tipSelect => 'देर तक दबाएँ और छोड़ें';

  @override
  String get tipSelectBody =>
      'चुनने का मोड: और क्लिप पर टिक करें, फिर साथ में खिसकाएँ, काटें या मिलाएँ।';

  @override
  String get tipTrim => 'नारंगी हैंडल खींचें';

  @override
  String get tipTrimBody =>
      'क्लिप छोटी करें; समय दिखता है और प्लेहेड व दूसरी क्लिप से चिपकता है।';

  @override
  String get tipPinch => 'पिंच करें';

  @override
  String get tipPinchBody =>
      'टाइमलाइन ज़ूम करें। फ़िट पूरा प्रोजेक्ट दिखाता है।';

  @override
  String get tipRow => 'पंक्ति दबाकर खिसकाएँ';

  @override
  String get tipRowBody =>
      'पंक्ति का खाली हिस्सा, उसका आइकन या ≡ ग्रिप दबाकर रखें, फिर पूरी लेयर ऊपर या नीचे खिसकाएँ।';

  @override
  String get tipSplit => 'कैंची पर टैप करें';

  @override
  String get tipSplitBody =>
      'चुनी क्लिप को प्लेहेड पर बाँटें। दोनों हिस्से उसी पंक्ति में रहते हैं।';

  @override
  String get layerMoved => 'लेयर खिसकाई गई';

  @override
  String get shapeGroupRecent => 'हाल के';

  @override
  String get shapeGroupBasic => 'बुनियादी';

  @override
  String get shapeGroupArrows => 'रेखाएँ और तीर';

  @override
  String get shapeGroupCallouts => 'बोली के बुलबुले';

  @override
  String get shapeGroupSymbols => 'प्रतीक';

  @override
  String get shapeGroupNature => 'प्रकृति';

  @override
  String get shapeGroupObjects => 'चीज़ें';

  @override
  String get shapeGroupPeople => 'लोग और हाथ';

  @override
  String get shapeGroupDecor => 'बैज और सजावट';

  @override
  String get shapeSearchHint => 'आकार खोजें: दिल, तीर, बैज…';

  @override
  String get shapeNoResults => 'कोई आकार नहीं मिला। दूसरा शब्द आज़माएँ।';

  @override
  String shapeHandle(String param) {
    return 'आकार बदलें: $param बदलने के लिए खींचें';
  }

  @override
  String get changeShape => 'आकार बदलें';

  @override
  String get toolShape => 'आकार';

  @override
  String get fxLookGlowUp => 'ग्लो अप';

  @override
  String get fxLookGlitchWorld => 'ग्लिच वर्ल्ड';

  @override
  String get fxLookRetroWave => 'रेट्रो वेव';

  @override
  String get fxLookMovieLooks => 'फ़िल्मी लुक';

  @override
  String get fxLookFireSmoke => 'आग और धुआँ';

  @override
  String get fxLookGalaxyStars => 'आकाशगंगा और तारे';

  @override
  String get fxLookLensFlares => 'लेंस फ़्लेयर';

  @override
  String get fxLookKaleidoscope => 'बहुरूपदर्शी';

  @override
  String get fxLookNorthernLights => 'उत्तरी रोशनी';

  @override
  String get fxLookWaterRipples => 'पानी की लहरें';

  @override
  String get fxLookLiquidFlow => 'तरल प्रवाह';

  @override
  String get fxLookHeatVision => 'हीट विज़न';

  @override
  String get fxLookMirrorSplit => 'मिरर स्प्लिट';

  @override
  String get fxLookPixelKingdom => 'पिक्सेल किंगडम';

  @override
  String get fxLookComicDots => 'कॉमिक डॉट्स';

  @override
  String get fxLookStainedGlass => 'रंगीन कांच';

  @override
  String get fxLookGodRays => 'प्रकाश किरणें';

  @override
  String get fxLookSpeedBlur => 'स्पीड ब्लर';

  @override
  String get fxLookPrismLight => 'प्रिज़्म लाइट';

  @override
  String get fxLookGlitterShine => 'ग्लिटर शाइन';

  @override
  String get fxGroupBlur => 'ब्लर';

  @override
  String get fxGroupColor => 'रंग';

  @override
  String get fxGroupDistort => 'विकृति';

  @override
  String get fxGroupGenerate => 'जनरेट';

  @override
  String get fxGroup3d => '3D';

  @override
  String get fxGroupDrawing => 'ड्रॉइंग और किनारे';

  @override
  String get fxGroupStylize => 'स्टाइल और रोशनी';

  @override
  String get fxGroupTransform => 'हिलाना और झटका';

  @override
  String get fxGroupMatte => 'मैट और अपारदर्शिता';

  @override
  String get fxGroupText => 'टेक्स्ट';

  @override
  String get fxGroupRepeat => 'दोहराएँ';

  @override
  String get fxGroupTime => 'समय';

  @override
  String get fxGroupTransition => 'ट्रांज़िशन';

  @override
  String get fxGroupOther => 'और';

  @override
  String get fxTabLooks => 'लुक';

  @override
  String get fxTabCategories => 'श्रेणियाँ';

  @override
  String get fxTabFavourites => 'पसंदीदा';

  @override
  String get fxTabRecent => 'हाल के';

  @override
  String get fxPopular => 'लोकप्रिय';

  @override
  String get fxLooksHint => 'लुक · खोलने के लिए टैप करें';

  @override
  String get fxHeavy => 'भारी';

  @override
  String get fxFilterText => 'टेक्स्ट पर';

  @override
  String get fxFilterLight => 'केवल हल्के';

  @override
  String get fxNoFavourites => 'किसी इफ़ेक्ट पर ★ टैप करके उसे यहाँ रखें।';

  @override
  String get fxNoRecent => 'जोड़े गए इफ़ेक्ट यहाँ दिखते हैं।';

  @override
  String get fxFavourite => 'पसंदीदा';

  @override
  String fxResults(int n) {
    return '$n परिणाम';
  }

  @override
  String fxAlsoMatching(String words) {
    return 'यह भी: $words';
  }

  @override
  String get fxEssentials => 'ज़रूरी';

  @override
  String fxAllSettings(int n) {
    return 'सभी सेटिंग्स · $n';
  }

  @override
  String get fxSolo => 'सोलो (सिर्फ़ यह)';

  @override
  String get fxCopyEffect => 'इफ़ेक्ट कॉपी करें';

  @override
  String get fxResetSettings => 'सेटिंग्स रीसेट करें';

  @override
  String get fxPasteEffects => 'इफ़ेक्ट पेस्ट करें';
}
