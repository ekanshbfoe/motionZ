import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_id.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('id'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'motionZ'**
  String get appTitle;

  /// No description provided for @newProject.
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get newProject;

  /// No description provided for @importPackage.
  ///
  /// In en, this message translates to:
  /// **'Import a project package'**
  String get importPackage;

  /// No description provided for @startFromTemplate.
  ///
  /// In en, this message translates to:
  /// **'Start from a template'**
  String get startFromTemplate;

  /// No description provided for @noProjects.
  ///
  /// In en, this message translates to:
  /// **'No projects yet'**
  String get noProjects;

  /// No description provided for @noProjectsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap “New project” to start.'**
  String get noProjectsHint;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @sharePackage.
  ///
  /// In en, this message translates to:
  /// **'Share as package'**
  String get sharePackage;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{title}”?'**
  String deleteTitle(String title);

  /// No description provided for @cannotUndo.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get cannotUndo;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @notAPackage.
  ///
  /// In en, this message translates to:
  /// **'That file is not a motionZ package'**
  String get notAPackage;

  /// No description provided for @packageFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not package the project: {error}'**
  String packageFailed(String error);

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @kindVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get kindVideo;

  /// No description provided for @kindGif.
  ///
  /// In en, this message translates to:
  /// **'GIF'**
  String get kindGif;

  /// No description provided for @kindWebp.
  ///
  /// In en, this message translates to:
  /// **'WebP'**
  String get kindWebp;

  /// No description provided for @kindImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get kindImage;

  /// No description provided for @kindFrames.
  ///
  /// In en, this message translates to:
  /// **'PNG frames'**
  String get kindFrames;

  /// No description provided for @kindAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get kindAudio;

  /// No description provided for @format.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get format;

  /// No description provided for @codec.
  ///
  /// In en, this message translates to:
  /// **'Codec'**
  String get codec;

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get quality;

  /// No description provided for @qualityStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get qualityStandard;

  /// No description provided for @qualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get qualityHigh;

  /// No description provided for @qualityMaster.
  ///
  /// In en, this message translates to:
  /// **'Master'**
  String get qualityMaster;

  /// No description provided for @tenBit.
  ///
  /// In en, this message translates to:
  /// **'10-bit (smoother gradients)'**
  String get tenBit;

  /// No description provided for @colours.
  ///
  /// In en, this message translates to:
  /// **'Colours'**
  String get colours;

  /// No description provided for @gifGlobal.
  ///
  /// In en, this message translates to:
  /// **'One palette for all frames (smaller)'**
  String get gifGlobal;

  /// No description provided for @gifDither.
  ///
  /// In en, this message translates to:
  /// **'Dither (smoother gradients)'**
  String get gifDither;

  /// No description provided for @loopForever.
  ///
  /// In en, this message translates to:
  /// **'Loop forever'**
  String get loopForever;

  /// No description provided for @imageAtPlayhead.
  ///
  /// In en, this message translates to:
  /// **'Image at the playhead'**
  String get imageAtPlayhead;

  /// No description provided for @audioFormat.
  ///
  /// In en, this message translates to:
  /// **'Audio format'**
  String get audioFormat;

  /// No description provided for @audioAac.
  ///
  /// In en, this message translates to:
  /// **'AAC (small)'**
  String get audioAac;

  /// No description provided for @audioFlac.
  ///
  /// In en, this message translates to:
  /// **'FLAC (lossless)'**
  String get audioFlac;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @projectSize.
  ///
  /// In en, this message translates to:
  /// **'Project ({width}×{height})'**
  String projectSize(int width, int height);

  /// No description provided for @frameRate.
  ///
  /// In en, this message translates to:
  /// **'Frame rate'**
  String get frameRate;

  /// No description provided for @projectRate.
  ///
  /// In en, this message translates to:
  /// **'Project ({fps})'**
  String projectRate(String fps);

  /// No description provided for @transparentBackground.
  ///
  /// In en, this message translates to:
  /// **'Transparent background'**
  String get transparentBackground;

  /// No description provided for @cannotExport.
  ///
  /// In en, this message translates to:
  /// **'This combination cannot be exported.'**
  String get cannotExport;

  /// No description provided for @estimate.
  ///
  /// In en, this message translates to:
  /// **'About {size} · about {time}'**
  String estimate(String size, String time);

  /// No description provided for @starting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get starting;

  /// No description provided for @frameOf.
  ///
  /// In en, this message translates to:
  /// **'Frame {done} of {total}'**
  String frameOf(int done, int total);

  /// No description provided for @exported.
  ///
  /// In en, this message translates to:
  /// **'Exported'**
  String get exported;

  /// No description provided for @exportedSummary.
  ///
  /// In en, this message translates to:
  /// **'Exported · {size} in {time}'**
  String exportedSummary(String size, String time);

  /// No description provided for @alreadyExported.
  ///
  /// In en, this message translates to:
  /// **'Already exported · {size}'**
  String alreadyExported(String size);

  /// No description provided for @saveToDevice.
  ///
  /// In en, this message translates to:
  /// **'Save to device'**
  String get saveToDevice;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @savedToDevice.
  ///
  /// In en, this message translates to:
  /// **'Saved to your device'**
  String get savedToDevice;

  /// No description provided for @couldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String couldNotSave(String error);

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @exportAnother.
  ///
  /// In en, this message translates to:
  /// **'Export another'**
  String get exportAnother;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'The export failed'**
  String get exportFailed;

  /// No description provided for @backToOptions.
  ///
  /// In en, this message translates to:
  /// **'Back to options'**
  String get backToOptions;

  /// No description provided for @interrupted.
  ///
  /// In en, this message translates to:
  /// **'An export was interrupted'**
  String get interrupted;

  /// No description provided for @interruptedHint.
  ///
  /// In en, this message translates to:
  /// **'Pick up where it stopped'**
  String get interruptedHint;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @exportingTitle.
  ///
  /// In en, this message translates to:
  /// **'Exporting {title}'**
  String exportingTitle(String title);

  /// No description provided for @exportedNotice.
  ///
  /// In en, this message translates to:
  /// **'{title} exported'**
  String exportedNotice(String title);

  /// No description provided for @previewQuality.
  ///
  /// In en, this message translates to:
  /// **'Preview quality'**
  String get previewQuality;

  /// No description provided for @previewAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get previewAuto;

  /// No description provided for @previewAutoHint.
  ///
  /// In en, this message translates to:
  /// **'Chosen for this phone'**
  String get previewAutoHint;

  /// No description provided for @previewSmooth.
  ///
  /// In en, this message translates to:
  /// **'Smooth'**
  String get previewSmooth;

  /// No description provided for @previewSmoothHint.
  ///
  /// In en, this message translates to:
  /// **'Lighter preview, steady playback'**
  String get previewSmoothHint;

  /// No description provided for @previewBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get previewBalanced;

  /// No description provided for @previewBalancedHint.
  ///
  /// In en, this message translates to:
  /// **'A middle ground'**
  String get previewBalancedHint;

  /// No description provided for @previewSharp.
  ///
  /// In en, this message translates to:
  /// **'Sharp'**
  String get previewSharp;

  /// No description provided for @previewSharpHint.
  ///
  /// In en, this message translates to:
  /// **'Full detail, may stutter'**
  String get previewSharpHint;

  /// No description provided for @previewNote.
  ///
  /// In en, this message translates to:
  /// **'Exports always use full quality.'**
  String get previewNote;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'Phone\'s language'**
  String get systemLanguage;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storageProxies.
  ///
  /// In en, this message translates to:
  /// **'Video previews'**
  String get storageProxies;

  /// No description provided for @storageThumbnails.
  ///
  /// In en, this message translates to:
  /// **'Thumbnails'**
  String get storageThumbnails;

  /// No description provided for @storageAudio.
  ///
  /// In en, this message translates to:
  /// **'Decoded audio'**
  String get storageAudio;

  /// No description provided for @storageExports.
  ///
  /// In en, this message translates to:
  /// **'Finished exports'**
  String get storageExports;

  /// No description provided for @storageIncoming.
  ///
  /// In en, this message translates to:
  /// **'Received files'**
  String get storageIncoming;

  /// No description provided for @storageNote.
  ///
  /// In en, this message translates to:
  /// **'All of these are rebuilt when needed.'**
  String get storageNote;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// No description provided for @shareDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Share diagnostics'**
  String get shareDiagnostics;

  /// No description provided for @diagnosticsNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing leaves your phone unless you share it.'**
  String get diagnosticsNote;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get licenses;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get navProjects;

  /// No description provided for @navTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get navTemplates;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming in this update'**
  String get comingSoon;

  /// No description provided for @quickStart.
  ///
  /// In en, this message translates to:
  /// **'Quick start'**
  String get quickStart;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @recentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your projects show up here'**
  String get recentEmpty;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} min ago'**
  String minutesAgo(int n);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}h ago'**
  String hoursAgo(int n);

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} days ago'**
  String daysAgo(int n);

  /// No description provided for @fps.
  ///
  /// In en, this message translates to:
  /// **'{n} fps'**
  String fps(int n);

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @importProject.
  ///
  /// In en, this message translates to:
  /// **'Import a project file'**
  String get importProject;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @renameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename project'**
  String get renameTitle;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @earlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get earlier;

  /// No description provided for @groups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get groups;

  /// No description provided for @elements.
  ///
  /// In en, this message translates to:
  /// **'Elements'**
  String get elements;

  /// No description provided for @sortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get sortRecent;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortLength.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get sortLength;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort: {order}'**
  String sortBy(String order);

  /// No description provided for @importShort.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importShort;

  /// No description provided for @searchProjects.
  ///
  /// In en, this message translates to:
  /// **'Search projects and groups'**
  String get searchProjects;

  /// No description provided for @noGroups.
  ///
  /// In en, this message translates to:
  /// **'No groups yet'**
  String get noGroups;

  /// No description provided for @noGroupsHint.
  ///
  /// In en, this message translates to:
  /// **'Group projects to keep clients, series or school work together.'**
  String get noGroupsHint;

  /// No description provided for @noElements.
  ///
  /// In en, this message translates to:
  /// **'No elements yet'**
  String get noElements;

  /// No description provided for @noElementsHint.
  ///
  /// In en, this message translates to:
  /// **'Elements are reusable pieces — a logo sting, a lower third — you insert into projects.'**
  String get noElementsHint;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get newGroup;

  /// No description provided for @projectsInGroup.
  ///
  /// In en, this message translates to:
  /// **'{n} projects'**
  String projectsInGroup(int n);

  /// No description provided for @newInGroup.
  ///
  /// In en, this message translates to:
  /// **'New in group'**
  String get newInGroup;

  /// No description provided for @moveToGroup.
  ///
  /// In en, this message translates to:
  /// **'Move to group'**
  String get moveToGroup;

  /// No description provided for @noGroup.
  ///
  /// In en, this message translates to:
  /// **'No group'**
  String get noGroup;

  /// No description provided for @renameGroup.
  ///
  /// In en, this message translates to:
  /// **'Rename group'**
  String get renameGroup;

  /// No description provided for @deleteGroup.
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get deleteGroup;

  /// No description provided for @deleteGroupTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the group “{name}”?'**
  String deleteGroupTitle(String name);

  /// No description provided for @deleteGroupBody.
  ///
  /// In en, this message translates to:
  /// **'Its projects stay; they just leave the group.'**
  String get deleteGroupBody;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get groupName;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Matches titles, group names and formats like 9:16.'**
  String get searchHint;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches “{query}”'**
  String noMatches(String query);

  /// No description provided for @newElement.
  ///
  /// In en, this message translates to:
  /// **'New element'**
  String get newElement;

  /// No description provided for @templatesHint.
  ///
  /// In en, this message translates to:
  /// **'Start from a ready-made project and make it yours.'**
  String get templatesHint;

  /// No description provided for @modeProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get modeProject;

  /// No description provided for @modeElement.
  ///
  /// In en, this message translates to:
  /// **'Element'**
  String get modeElement;

  /// No description provided for @frame.
  ///
  /// In en, this message translates to:
  /// **'Frame'**
  String get frame;

  /// No description provided for @resolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get resolution;

  /// No description provided for @background.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get background;

  /// No description provided for @saveToGroup.
  ///
  /// In en, this message translates to:
  /// **'Save to group'**
  String get saveToGroup;

  /// No description provided for @createProjectButton.
  ///
  /// In en, this message translates to:
  /// **'Create project'**
  String get createProjectButton;

  /// No description provided for @createElementButton.
  ///
  /// In en, this message translates to:
  /// **'Create element'**
  String get createElementButton;

  /// No description provided for @frameStory.
  ///
  /// In en, this message translates to:
  /// **'Story'**
  String get frameStory;

  /// No description provided for @frameVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get frameVideo;

  /// No description provided for @frameFeed.
  ///
  /// In en, this message translates to:
  /// **'Feed'**
  String get frameFeed;

  /// No description provided for @frameSquare.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get frameSquare;

  /// No description provided for @frameClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get frameClassic;

  /// No description provided for @frameCinema.
  ///
  /// In en, this message translates to:
  /// **'Cinema'**
  String get frameCinema;

  /// No description provided for @frameCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get frameCustom;

  /// No description provided for @untitledOn.
  ///
  /// In en, this message translates to:
  /// **'Untitled · {date}'**
  String untitledOn(String date);

  /// No description provided for @elementN.
  ///
  /// In en, this message translates to:
  /// **'Element {n}'**
  String elementN(int n);

  /// No description provided for @elementWhere.
  ///
  /// In en, this message translates to:
  /// **'Saved to Projects → Elements and the editor’s Add → My elements. Starts at 5 s.'**
  String get elementWhere;

  /// No description provided for @ratioLocked.
  ///
  /// In en, this message translates to:
  /// **'Ratio locked · {ratio}'**
  String ratioLocked(String ratio);

  /// No description provided for @ratioFree.
  ///
  /// In en, this message translates to:
  /// **'Free ratio'**
  String get ratioFree;

  /// No description provided for @evenMax.
  ///
  /// In en, this message translates to:
  /// **'Even numbers · max {max}'**
  String evenMax(int max);

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colorWhite;

  /// No description provided for @colorGrey.
  ///
  /// In en, this message translates to:
  /// **'Grey'**
  String get colorGrey;

  /// No description provided for @colorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get colorOrange;

  /// No description provided for @colorTransparent.
  ///
  /// In en, this message translates to:
  /// **'Transparent'**
  String get colorTransparent;

  /// No description provided for @colorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom colour'**
  String get colorCustom;

  /// No description provided for @customSize.
  ///
  /// In en, this message translates to:
  /// **'Custom · {width} × {height} px'**
  String customSize(int width, int height);

  /// No description provided for @pixels.
  ///
  /// In en, this message translates to:
  /// **'{width} × {height} px'**
  String pixels(int width, int height);

  /// No description provided for @lockRatio.
  ///
  /// In en, this message translates to:
  /// **'Lock the ratio'**
  String get lockRatio;

  /// No description provided for @swapOrientation.
  ///
  /// In en, this message translates to:
  /// **'Swap portrait and landscape'**
  String get swapOrientation;

  /// No description provided for @toGroup.
  ///
  /// In en, this message translates to:
  /// **'→ {group}'**
  String toGroup(String group);

  /// No description provided for @newGroupNamed.
  ///
  /// In en, this message translates to:
  /// **'→ {group} (new)'**
  String newGroupNamed(String group);

  /// No description provided for @width.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get width;

  /// No description provided for @height.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get height;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @swipeForMore.
  ///
  /// In en, this message translates to:
  /// **'swipe for more →'**
  String get swipeForMore;

  /// No description provided for @addMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get addMedia;

  /// No description provided for @addText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get addText;

  /// No description provided for @addShape.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get addShape;

  /// No description provided for @addAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get addAudio;

  /// No description provided for @addDraw.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get addDraw;

  /// No description provided for @addPen.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get addPen;

  /// No description provided for @addElements.
  ///
  /// In en, this message translates to:
  /// **'Elements'**
  String get addElements;

  /// No description provided for @addCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get addCamera;

  /// No description provided for @addNull.
  ///
  /// In en, this message translates to:
  /// **'Null'**
  String get addNull;

  /// No description provided for @addAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get addAdjustment;

  /// No description provided for @split.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get split;

  /// No description provided for @group.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get group;

  /// No description provided for @ungroup.
  ///
  /// In en, this message translates to:
  /// **'Ungroup'**
  String get ungroup;

  /// No description provided for @points.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get points;

  /// No description provided for @deselect.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get deselect;

  /// No description provided for @layersSelected.
  ///
  /// In en, this message translates to:
  /// **'{n} layers'**
  String layersSelected(int n);

  /// No description provided for @propTransform.
  ///
  /// In en, this message translates to:
  /// **'Transform & 3D'**
  String get propTransform;

  /// No description provided for @propFill.
  ///
  /// In en, this message translates to:
  /// **'Fill & Colour'**
  String get propFill;

  /// No description provided for @propOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline & Shadow'**
  String get propOutline;

  /// No description provided for @propText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get propText;

  /// No description provided for @propSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed & Volume'**
  String get propSpeed;

  /// No description provided for @propVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get propVolume;

  /// No description provided for @propCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get propCamera;

  /// No description provided for @propBlend.
  ///
  /// In en, this message translates to:
  /// **'Blend & Clip'**
  String get propBlend;

  /// No description provided for @propMotion.
  ///
  /// In en, this message translates to:
  /// **'Motion'**
  String get propMotion;

  /// No description provided for @propEffects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get propEffects;

  /// No description provided for @autoKey.
  ///
  /// In en, this message translates to:
  /// **'Auto-key'**
  String get autoKey;

  /// No description provided for @noElementsToInsert.
  ///
  /// In en, this message translates to:
  /// **'No elements yet. Make one from New project → Element.'**
  String get noElementsToInsert;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @penMode.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get penMode;

  /// No description provided for @penEditMode.
  ///
  /// In en, this message translates to:
  /// **'Pen · edit points'**
  String get penEditMode;

  /// No description provided for @drawMode.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get drawMode;

  /// No description provided for @penHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to add points, drag to curve, tap the first point to close.'**
  String get penHint;

  /// No description provided for @penEditHint.
  ///
  /// In en, this message translates to:
  /// **'Drag points and handles.'**
  String get penEditHint;

  /// No description provided for @undoPoint.
  ///
  /// In en, this message translates to:
  /// **'Remove last point'**
  String get undoPoint;

  /// No description provided for @precisionPad.
  ///
  /// In en, this message translates to:
  /// **'Slide here to nudge the last point'**
  String get precisionPad;

  /// No description provided for @brushSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get brushSize;

  /// No description provided for @brushPen.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get brushPen;

  /// No description provided for @brushBrush.
  ///
  /// In en, this message translates to:
  /// **'Brush'**
  String get brushBrush;

  /// No description provided for @brushMarker.
  ///
  /// In en, this message translates to:
  /// **'Marker'**
  String get brushMarker;

  /// No description provided for @brushEraser.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get brushEraser;

  /// No description provided for @textMode.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get textMode;

  /// No description provided for @defaultFont.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultFont;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get textSize;

  /// No description provided for @textColour.
  ///
  /// In en, this message translates to:
  /// **'Text colour'**
  String get textColour;

  /// No description provided for @alignment.
  ///
  /// In en, this message translates to:
  /// **'Alignment'**
  String get alignment;

  /// No description provided for @photosVideos.
  ///
  /// In en, this message translates to:
  /// **'Photos & videos'**
  String get photosVideos;

  /// No description provided for @photosVideosHint.
  ///
  /// In en, this message translates to:
  /// **'Your gallery, no extra permission'**
  String get photosVideosHint;

  /// No description provided for @filesSource.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesSource;

  /// No description provided for @filesHint.
  ///
  /// In en, this message translates to:
  /// **'ProRes, GIF, PNG sequences and other apps’ folders'**
  String get filesHint;

  /// No description provided for @mediaNote.
  ///
  /// In en, this message translates to:
  /// **'New media lands on its own track at the playhead.'**
  String get mediaNote;

  /// No description provided for @myElements.
  ///
  /// In en, this message translates to:
  /// **'My elements'**
  String get myElements;

  /// No description provided for @newElementHint.
  ///
  /// In en, this message translates to:
  /// **'Make one from New project → Element.'**
  String get newElementHint;

  /// No description provided for @kindFrame.
  ///
  /// In en, this message translates to:
  /// **'Frame'**
  String get kindFrame;

  /// No description provided for @kindPackage.
  ///
  /// In en, this message translates to:
  /// **'Package'**
  String get kindPackage;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// No description provided for @container.
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get container;

  /// No description provided for @encoder.
  ///
  /// In en, this message translates to:
  /// **'Encoder'**
  String get encoder;

  /// No description provided for @encoderAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get encoderAuto;

  /// No description provided for @encoderHardware.
  ///
  /// In en, this message translates to:
  /// **'Hardware'**
  String get encoderHardware;

  /// No description provided for @encoderSoftware.
  ///
  /// In en, this message translates to:
  /// **'Software'**
  String get encoderSoftware;

  /// No description provided for @needsWebm.
  ///
  /// In en, this message translates to:
  /// **'Needs WebM · VP9'**
  String get needsWebm;

  /// No description provided for @notOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'Not on this phone'**
  String get notOnThisPhone;

  /// No description provided for @aboutSize.
  ///
  /// In en, this message translates to:
  /// **'≈ {size}'**
  String aboutSize(String size);

  /// No description provided for @aboutTime.
  ///
  /// In en, this message translates to:
  /// **'≈ {time} to export'**
  String aboutTime(String time);

  /// No description provided for @freeSpace.
  ///
  /// In en, this message translates to:
  /// **'{size} free'**
  String freeSpace(String size);

  /// No description provided for @presets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get presets;

  /// No description provided for @lastUsed.
  ///
  /// In en, this message translates to:
  /// **'Last used'**
  String get lastUsed;

  /// No description provided for @saveCurrent.
  ///
  /// In en, this message translates to:
  /// **'Save current'**
  String get saveCurrent;

  /// No description provided for @presetName.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get presetName;

  /// No description provided for @exportKind.
  ///
  /// In en, this message translates to:
  /// **'Export {kind}'**
  String exportKind(String kind);

  /// No description provided for @exporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting'**
  String get exporting;

  /// No description provided for @frames.
  ///
  /// In en, this message translates to:
  /// **'frames'**
  String get frames;

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'speed'**
  String get speed;

  /// No description provided for @timeLeft.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get timeLeft;

  /// No description provided for @soFar.
  ///
  /// In en, this message translates to:
  /// **'so far'**
  String get soFar;

  /// No description provided for @stageRender.
  ///
  /// In en, this message translates to:
  /// **'Render'**
  String get stageRender;

  /// No description provided for @stageEncode.
  ///
  /// In en, this message translates to:
  /// **'Encode'**
  String get stageEncode;

  /// No description provided for @stageAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get stageAudio;

  /// No description provided for @stagePackage.
  ///
  /// In en, this message translates to:
  /// **'Package'**
  String get stagePackage;

  /// No description provided for @stageVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get stageVerify;

  /// No description provided for @leaveHint.
  ///
  /// In en, this message translates to:
  /// **'You can leave motionZ — it keeps going and tells you when it’s done.'**
  String get leaveHint;

  /// No description provided for @holdToCancel.
  ///
  /// In en, this message translates to:
  /// **'Hold to cancel'**
  String get holdToCancel;

  /// No description provided for @turbo.
  ///
  /// In en, this message translates to:
  /// **'Turbo'**
  String get turbo;

  /// No description provided for @turboHint.
  ///
  /// In en, this message translates to:
  /// **'Hides the live preview for the fastest export'**
  String get turboHint;

  /// No description provided for @doneTitle.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneTitle;

  /// No description provided for @exportedIn.
  ///
  /// In en, this message translates to:
  /// **'Exported in {time}'**
  String exportedIn(String time);

  /// No description provided for @exportAgainAs.
  ///
  /// In en, this message translates to:
  /// **'Export again as'**
  String get exportAgainAs;

  /// No description provided for @backToEditor.
  ///
  /// In en, this message translates to:
  /// **'Back to editor'**
  String get backToEditor;

  /// No description provided for @failedAt.
  ///
  /// In en, this message translates to:
  /// **'Stopped at {percent}%'**
  String failedAt(int percent);

  /// No description provided for @projectSafe.
  ///
  /// In en, this message translates to:
  /// **'Your project is safe — nothing was changed.'**
  String get projectSafe;

  /// No description provided for @fixSoftware.
  ///
  /// In en, this message translates to:
  /// **'Try the software encoder'**
  String get fixSoftware;

  /// No description provided for @fixSoftwareHint.
  ///
  /// In en, this message translates to:
  /// **'Slower, but works on every phone'**
  String get fixSoftwareHint;

  /// No description provided for @fixLower.
  ///
  /// In en, this message translates to:
  /// **'Lower to 1080p'**
  String get fixLower;

  /// No description provided for @fixLowerHint.
  ///
  /// In en, this message translates to:
  /// **'The same codec, fewer pixels'**
  String get fixLowerHint;

  /// No description provided for @fixH264.
  ///
  /// In en, this message translates to:
  /// **'Switch to H.264'**
  String get fixH264;

  /// No description provided for @fixH264Hint.
  ///
  /// In en, this message translates to:
  /// **'The most compatible codec'**
  String get fixH264Hint;

  /// No description provided for @fixFreeSpace.
  ///
  /// In en, this message translates to:
  /// **'Free up space'**
  String get fixFreeSpace;

  /// No description provided for @fixFreeSpaceHint.
  ///
  /// In en, this message translates to:
  /// **'Clear caches in Settings, then try again'**
  String get fixFreeSpaceHint;

  /// No description provided for @fixTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get fixTryAgain;

  /// No description provided for @fixTryAgainHint.
  ///
  /// In en, this message translates to:
  /// **'Same settings'**
  String get fixTryAgainHint;

  /// No description provided for @whyFailed.
  ///
  /// In en, this message translates to:
  /// **'Why it stopped'**
  String get whyFailed;

  /// No description provided for @tryThese.
  ///
  /// In en, this message translates to:
  /// **'Try one of these'**
  String get tryThese;

  /// No description provided for @defaultFormat.
  ///
  /// In en, this message translates to:
  /// **'Default format'**
  String get defaultFormat;

  /// No description provided for @saveDefault.
  ///
  /// In en, this message translates to:
  /// **'Save as default'**
  String get saveDefault;

  /// No description provided for @yourStudio.
  ///
  /// In en, this message translates to:
  /// **'Your studio'**
  String get yourStudio;

  /// No description provided for @studioCounts.
  ///
  /// In en, this message translates to:
  /// **'{projects} projects · {elements} elements'**
  String studioCounts(int projects, int elements);

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @keepEditorDark.
  ///
  /// In en, this message translates to:
  /// **'Keep the editor dark'**
  String get keepEditorDark;

  /// No description provided for @keepEditorDarkHint.
  ///
  /// In en, this message translates to:
  /// **'Colours on the canvas read truest on dark'**
  String get keepEditorDarkHint;

  /// No description provided for @reduceMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get reduceMotion;

  /// No description provided for @reduceMotionHint.
  ///
  /// In en, this message translates to:
  /// **'Fewer springs, no parallax'**
  String get reduceMotionHint;

  /// No description provided for @editorSection.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get editorSection;

  /// No description provided for @newProjects.
  ///
  /// In en, this message translates to:
  /// **'New projects'**
  String get newProjects;

  /// No description provided for @rememberLastUsed.
  ///
  /// In en, this message translates to:
  /// **'Start from the last format used'**
  String get rememberLastUsed;

  /// No description provided for @rememberLastUsedHint.
  ///
  /// In en, this message translates to:
  /// **'Otherwise the default format below'**
  String get rememberLastUsedHint;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @storageUsed.
  ///
  /// In en, this message translates to:
  /// **'{size} of caches'**
  String storageUsed(String size);

  /// No description provided for @help.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// No description provided for @sendFeedback.
  ///
  /// In en, this message translates to:
  /// **'Send feedback'**
  String get sendFeedback;

  /// No description provided for @sendFeedbackHint.
  ///
  /// In en, this message translates to:
  /// **'Ideas, bugs, anything'**
  String get sendFeedbackHint;

  /// No description provided for @privacyTerms.
  ///
  /// In en, this message translates to:
  /// **'Privacy & terms'**
  String get privacyTerms;

  /// No description provided for @privacyTermsHint.
  ///
  /// In en, this message translates to:
  /// **'Short version: your projects never leave your phone'**
  String get privacyTermsHint;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @terms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get terms;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'DRAFT'**
  String get draft;

  /// No description provided for @followUs.
  ///
  /// In en, this message translates to:
  /// **'Follow us'**
  String get followUs;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @replayIntro.
  ///
  /// In en, this message translates to:
  /// **'Replay the intro'**
  String get replayIntro;

  /// No description provided for @feedbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Feedback'**
  String get feedbackTitle;

  /// No description provided for @feedbackKind.
  ///
  /// In en, this message translates to:
  /// **'What is it about?'**
  String get feedbackKind;

  /// No description provided for @feedbackIdea.
  ///
  /// In en, this message translates to:
  /// **'Idea'**
  String get feedbackIdea;

  /// No description provided for @feedbackBug.
  ///
  /// In en, this message translates to:
  /// **'Bug'**
  String get feedbackBug;

  /// No description provided for @feedbackOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get feedbackOther;

  /// No description provided for @feedbackHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us what happened or what you would like…'**
  String get feedbackHint;

  /// No description provided for @includeDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Include device details'**
  String get includeDiagnostics;

  /// No description provided for @includeDiagnosticsHint.
  ///
  /// In en, this message translates to:
  /// **'Android version, GPU and memory — no projects or media'**
  String get includeDiagnosticsHint;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @noEmailApp.
  ///
  /// In en, this message translates to:
  /// **'No email app found'**
  String get noEmailApp;

  /// No description provided for @privacySummary.
  ///
  /// In en, this message translates to:
  /// **'motionZ works offline. No account, no ads, no tracking. Your projects, media and exports stay on this device unless you share them.'**
  String get privacySummary;

  /// No description provided for @introTitle.
  ///
  /// In en, this message translates to:
  /// **'Motion, made on your phone'**
  String get introTitle;

  /// No description provided for @introBody.
  ///
  /// In en, this message translates to:
  /// **'Keyframes, effects, text and 4K export — a whole motion studio in your pocket. Flick the tools around.'**
  String get introBody;

  /// No description provided for @introStart.
  ///
  /// In en, this message translates to:
  /// **'Start creating'**
  String get introStart;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// No description provided for @toolKeyframes.
  ///
  /// In en, this message translates to:
  /// **'Keyframes'**
  String get toolKeyframes;

  /// No description provided for @toolEffects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get toolEffects;

  /// No description provided for @toolMasks.
  ///
  /// In en, this message translates to:
  /// **'Masks'**
  String get toolMasks;

  /// No description provided for @toolExport4k.
  ///
  /// In en, this message translates to:
  /// **'4K export'**
  String get toolExport4k;

  /// No description provided for @toolCurves.
  ///
  /// In en, this message translates to:
  /// **'Curves'**
  String get toolCurves;

  /// No description provided for @toolScripting.
  ///
  /// In en, this message translates to:
  /// **'Scripting'**
  String get toolScripting;

  /// No description provided for @interfaceScale.
  ///
  /// In en, this message translates to:
  /// **'Interface scale'**
  String get interfaceScale;

  /// No description provided for @interfaceScaleHint.
  ///
  /// In en, this message translates to:
  /// **'Make everything bigger or smaller. Let go to apply.'**
  String get interfaceScaleHint;

  /// No description provided for @interfaceScaleReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get interfaceScaleReset;

  /// No description provided for @yourTemplates.
  ///
  /// In en, this message translates to:
  /// **'Your templates'**
  String get yourTemplates;

  /// No description provided for @yourTemplatesHint.
  ///
  /// In en, this message translates to:
  /// **'Projects you imported or saved. Tap one to start a new project from it.'**
  String get yourTemplatesHint;

  /// No description provided for @noTemplates.
  ///
  /// In en, this message translates to:
  /// **'No templates yet'**
  String get noTemplates;

  /// No description provided for @noTemplatesHint.
  ///
  /// In en, this message translates to:
  /// **'Import a .mzp file someone shared with you, or save one of your projects as a template from its ••• menu.'**
  String get noTemplatesHint;

  /// No description provided for @importMzp.
  ///
  /// In en, this message translates to:
  /// **'Import .mzp'**
  String get importMzp;

  /// No description provided for @importMzpHint.
  ///
  /// In en, this message translates to:
  /// **'motionZ files only'**
  String get importMzpHint;

  /// No description provided for @uploadXml.
  ///
  /// In en, this message translates to:
  /// **'Upload XML file'**
  String get uploadXml;

  /// No description provided for @uploadXmlHint.
  ///
  /// In en, this message translates to:
  /// **'Converts to .mzp'**
  String get uploadXmlHint;

  /// No description provided for @comingSoonBadge.
  ///
  /// In en, this message translates to:
  /// **'SOON'**
  String get comingSoonBadge;

  /// No description provided for @xmlComingSoon.
  ///
  /// In en, this message translates to:
  /// **'XML import is coming soon'**
  String get xmlComingSoon;

  /// No description provided for @templatesAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get templatesAll;

  /// No description provided for @templatesImported.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get templatesImported;

  /// No description provided for @templatesSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get templatesSaved;

  /// No description provided for @recentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get recentlyAdded;

  /// No description provided for @templateImportedWhen.
  ///
  /// In en, this message translates to:
  /// **'Imported · {when}'**
  String templateImportedWhen(String when);

  /// No description provided for @templateSavedFrom.
  ///
  /// In en, this message translates to:
  /// **'Saved · from {title}'**
  String templateSavedFrom(String title);

  /// No description provided for @templateSavedWhen.
  ///
  /// In en, this message translates to:
  /// **'Saved · {when}'**
  String templateSavedWhen(String when);

  /// No description provided for @templateAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} added to your templates'**
  String templateAdded(String name);

  /// No description provided for @useTemplate.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get useTemplate;

  /// No description provided for @notMzpTitle.
  ///
  /// In en, this message translates to:
  /// **'Not a motionZ file'**
  String get notMzpTitle;

  /// No description provided for @notMzpBody.
  ///
  /// In en, this message translates to:
  /// **'“{name}” isn’t a .mzp package, so it can’t be imported. Only .mzp files exported from motionZ work here.'**
  String notMzpBody(String name);

  /// No description provided for @chooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another'**
  String get chooseAnother;

  /// No description provided for @newProjectFromTemplate.
  ///
  /// In en, this message translates to:
  /// **'Start new project from it'**
  String get newProjectFromTemplate;

  /// No description provided for @shareMzp.
  ///
  /// In en, this message translates to:
  /// **'Share .mzp file'**
  String get shareMzp;

  /// No description provided for @removeFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Remove from library'**
  String get removeFromLibrary;

  /// No description provided for @removeFromLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Projects you made from it stay as they are'**
  String get removeFromLibraryHint;

  /// No description provided for @removeTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove “{name}” from your templates?'**
  String removeTemplateTitle(String name);

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @saveAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'Save as template'**
  String get saveAsTemplate;

  /// No description provided for @savedAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'{name} saved to your templates'**
  String savedAsTemplate(String name);

  /// No description provided for @starters.
  ///
  /// In en, this message translates to:
  /// **'Starters'**
  String get starters;

  /// No description provided for @searchTemplates.
  ///
  /// In en, this message translates to:
  /// **'Search templates'**
  String get searchTemplates;

  /// No description provided for @viewTemplates.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewTemplates;

  /// No description provided for @templatesTabEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Or save one of your projects as a template'**
  String get templatesTabEmptyHint;

  /// No description provided for @templateTag.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get templateTag;

  /// No description provided for @editFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t do that: {reason}'**
  String editFailed(String reason);

  /// No description provided for @libraryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your projects'**
  String get libraryLoadFailed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @studioTemplates.
  ///
  /// In en, this message translates to:
  /// **'{count} templates'**
  String studioTemplates(int count);

  /// No description provided for @templatesFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'None here yet'**
  String get templatesFilterEmpty;

  /// No description provided for @starterTitleCard.
  ///
  /// In en, this message translates to:
  /// **'Title card'**
  String get starterTitleCard;

  /// No description provided for @starterStory.
  ///
  /// In en, this message translates to:
  /// **'Story'**
  String get starterStory;

  /// No description provided for @starterCards.
  ///
  /// In en, this message translates to:
  /// **'3D cards'**
  String get starterCards;

  /// No description provided for @starterLowerThird.
  ///
  /// In en, this message translates to:
  /// **'Lower third'**
  String get starterLowerThird;

  /// No description provided for @copyOf.
  ///
  /// In en, this message translates to:
  /// **'{title} copy'**
  String copyOf(String title);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// Undo tooltip naming the last action, e.g. “Undo Move”. The action name comes from the engine.
  ///
  /// In en, this message translates to:
  /// **'Undo {action}'**
  String undoNamed(String action);

  /// No description provided for @redo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get redo;

  /// No description provided for @previousFrame.
  ///
  /// In en, this message translates to:
  /// **'Previous frame'**
  String get previousFrame;

  /// No description provided for @nextFrame.
  ///
  /// In en, this message translates to:
  /// **'Next frame'**
  String get nextFrame;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @timelineAddMedia.
  ///
  /// In en, this message translates to:
  /// **'Add media'**
  String get timelineAddMedia;

  /// No description provided for @timelineAddMusic.
  ///
  /// In en, this message translates to:
  /// **'Add music'**
  String get timelineAddMusic;

  /// No description provided for @timelineLabel.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timelineLabel;

  /// No description provided for @timelineHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a clip to select it, drag to scrub'**
  String get timelineHint;

  /// No description provided for @canvasLabel.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get canvasLabel;

  /// No description provided for @canvasHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a layer to select it, drag to move it'**
  String get canvasHint;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @rotateAndScale.
  ///
  /// In en, this message translates to:
  /// **'Rotate and scale'**
  String get rotateAndScale;

  /// No description provided for @showThisPage.
  ///
  /// In en, this message translates to:
  /// **'Show this page'**
  String get showThisPage;

  /// No description provided for @showEverySection.
  ///
  /// In en, this message translates to:
  /// **'Show every section'**
  String get showEverySection;

  /// No description provided for @selectALayer.
  ///
  /// In en, this message translates to:
  /// **'Select a layer'**
  String get selectALayer;

  /// No description provided for @scale.
  ///
  /// In en, this message translates to:
  /// **'Scale'**
  String get scale;

  /// No description provided for @rotation.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get rotation;

  /// No description provided for @opacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get opacity;

  /// No description provided for @colour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get colour;

  /// No description provided for @styleCorners.
  ///
  /// In en, this message translates to:
  /// **'Corners'**
  String get styleCorners;

  /// No description provided for @styleFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get styleFont;

  /// No description provided for @styleRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get styleRegular;

  /// No description provided for @styleBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get styleBold;

  /// No description provided for @alignLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get alignLeft;

  /// No description provided for @alignCentre.
  ///
  /// In en, this message translates to:
  /// **'Centre'**
  String get alignCentre;

  /// No description provided for @alignRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get alignRight;

  /// No description provided for @alignJustify.
  ///
  /// In en, this message translates to:
  /// **'Justify'**
  String get alignJustify;

  /// No description provided for @styleSpacing.
  ///
  /// In en, this message translates to:
  /// **'Spacing'**
  String get styleSpacing;

  /// No description provided for @styleLines.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get styleLines;

  /// No description provided for @styleFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get styleFill;

  /// No description provided for @fillNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get fillNone;

  /// No description provided for @fillSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get fillSolid;

  /// No description provided for @fillLinear.
  ///
  /// In en, this message translates to:
  /// **'Linear'**
  String get fillLinear;

  /// No description provided for @fillRadial.
  ///
  /// In en, this message translates to:
  /// **'Radial'**
  String get fillRadial;

  /// No description provided for @fillSweep.
  ///
  /// In en, this message translates to:
  /// **'Sweep'**
  String get fillSweep;

  /// No description provided for @gradientFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get gradientFrom;

  /// No description provided for @gradientTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get gradientTo;

  /// No description provided for @styleOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get styleOutline;

  /// No description provided for @strokeInside.
  ///
  /// In en, this message translates to:
  /// **'Inside'**
  String get strokeInside;

  /// No description provided for @strokeCentre.
  ///
  /// In en, this message translates to:
  /// **'Centre'**
  String get strokeCentre;

  /// No description provided for @strokeOutside.
  ///
  /// In en, this message translates to:
  /// **'Outside'**
  String get strokeOutside;

  /// No description provided for @styleDashed.
  ///
  /// In en, this message translates to:
  /// **'Dashed'**
  String get styleDashed;

  /// No description provided for @trimFrom.
  ///
  /// In en, this message translates to:
  /// **'Trim from'**
  String get trimFrom;

  /// No description provided for @trimTo.
  ///
  /// In en, this message translates to:
  /// **'Trim to'**
  String get trimTo;

  /// No description provided for @styleShadow.
  ///
  /// In en, this message translates to:
  /// **'Shadow'**
  String get styleShadow;

  /// No description provided for @styleBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get styleBlur;

  /// No description provided for @styleDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get styleDistance;

  /// No description provided for @styleGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow'**
  String get styleGlow;

  /// No description provided for @styleRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get styleRadius;

  /// No description provided for @styleStrength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get styleStrength;

  /// No description provided for @styleBorder.
  ///
  /// In en, this message translates to:
  /// **'Border'**
  String get styleBorder;

  /// No description provided for @composeThreeD.
  ///
  /// In en, this message translates to:
  /// **'3D'**
  String get composeThreeD;

  /// No description provided for @composeDepth.
  ///
  /// In en, this message translates to:
  /// **'Depth'**
  String get composeDepth;

  /// No description provided for @composeTiltX.
  ///
  /// In en, this message translates to:
  /// **'Tilt X'**
  String get composeTiltX;

  /// No description provided for @composeTiltY.
  ///
  /// In en, this message translates to:
  /// **'Tilt Y'**
  String get composeTiltY;

  /// No description provided for @cameraPerspective.
  ///
  /// In en, this message translates to:
  /// **'Perspective'**
  String get cameraPerspective;

  /// No description provided for @cameraFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get cameraFlat;

  /// No description provided for @cameraLens.
  ///
  /// In en, this message translates to:
  /// **'Lens'**
  String get cameraLens;

  /// No description provided for @cameraFog.
  ///
  /// In en, this message translates to:
  /// **'Fog'**
  String get cameraFog;

  /// No description provided for @cameraFogFar.
  ///
  /// In en, this message translates to:
  /// **'Fog far'**
  String get cameraFogFar;

  /// No description provided for @cameraDepthOfField.
  ///
  /// In en, this message translates to:
  /// **'Depth of field'**
  String get cameraDepthOfField;

  /// No description provided for @cameraFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get cameraFocus;

  /// No description provided for @retimeOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get retimeOff;

  /// No description provided for @retimeStretch.
  ///
  /// In en, this message translates to:
  /// **'Stretch'**
  String get retimeStretch;

  /// No description provided for @retimeFreezeEnd.
  ///
  /// In en, this message translates to:
  /// **'Freeze end'**
  String get retimeFreezeEnd;

  /// No description provided for @retimeLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop'**
  String get retimeLoop;

  /// No description provided for @retimeLoopToFit.
  ///
  /// In en, this message translates to:
  /// **'Loop to fit'**
  String get retimeLoopToFit;

  /// No description provided for @retimePlayOnce.
  ///
  /// In en, this message translates to:
  /// **'Play once'**
  String get retimePlayOnce;

  /// No description provided for @groupPassThrough.
  ///
  /// In en, this message translates to:
  /// **'Pass-through'**
  String get groupPassThrough;

  /// No description provided for @groupIsolated.
  ///
  /// In en, this message translates to:
  /// **'Isolated'**
  String get groupIsolated;

  /// No description provided for @groupFixedSize.
  ///
  /// In en, this message translates to:
  /// **'Fixed size'**
  String get groupFixedSize;

  /// No description provided for @groupFillClip.
  ///
  /// In en, this message translates to:
  /// **'Fill clip'**
  String get groupFillClip;

  /// No description provided for @groupShowBackground.
  ///
  /// In en, this message translates to:
  /// **'Show background'**
  String get groupShowBackground;

  /// No description provided for @composeTiming.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get composeTiming;

  /// No description provided for @composeSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get composeSpeed;

  /// No description provided for @clipReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get clipReverse;

  /// No description provided for @clipLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop'**
  String get clipLoop;

  /// No description provided for @clipFreezeFrame.
  ///
  /// In en, this message translates to:
  /// **'Freeze frame'**
  String get clipFreezeFrame;

  /// No description provided for @clipTimeRemap.
  ///
  /// In en, this message translates to:
  /// **'Time remap'**
  String get clipTimeRemap;

  /// No description provided for @clipShows.
  ///
  /// In en, this message translates to:
  /// **'Shows'**
  String get clipShows;

  /// No description provided for @textAnimation.
  ///
  /// In en, this message translates to:
  /// **'Text animation'**
  String get textAnimation;

  /// No description provided for @addTextAnimation.
  ///
  /// In en, this message translates to:
  /// **'Add text animation'**
  String get addTextAnimation;

  /// No description provided for @textAnimator.
  ///
  /// In en, this message translates to:
  /// **'Animator'**
  String get textAnimator;

  /// No description provided for @animatorAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get animatorAmount;

  /// No description provided for @animatorTypewriter.
  ///
  /// In en, this message translates to:
  /// **'Typewriter'**
  String get animatorTypewriter;

  /// No description provided for @animatorFadeUp.
  ///
  /// In en, this message translates to:
  /// **'Fade up'**
  String get animatorFadeUp;

  /// No description provided for @animatorPopWords.
  ///
  /// In en, this message translates to:
  /// **'Pop words'**
  String get animatorPopWords;

  /// No description provided for @animatorWave.
  ///
  /// In en, this message translates to:
  /// **'Wave'**
  String get animatorWave;

  /// No description provided for @animatorScramble.
  ///
  /// In en, this message translates to:
  /// **'Scramble'**
  String get animatorScramble;

  /// No description provided for @followLayer.
  ///
  /// In en, this message translates to:
  /// **'Follow layer'**
  String get followLayer;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @motionShake.
  ///
  /// In en, this message translates to:
  /// **'Shake'**
  String get motionShake;

  /// No description provided for @shakeTwist.
  ///
  /// In en, this message translates to:
  /// **'Twist'**
  String get shakeTwist;

  /// No description provided for @shakeSettle.
  ///
  /// In en, this message translates to:
  /// **'Settle (s)'**
  String get shakeSettle;

  /// No description provided for @followPath.
  ///
  /// In en, this message translates to:
  /// **'Follow path'**
  String get followPath;

  /// No description provided for @followOrient.
  ///
  /// In en, this message translates to:
  /// **'Turn with the path'**
  String get followOrient;

  /// No description provided for @followAlong.
  ///
  /// In en, this message translates to:
  /// **'Along'**
  String get followAlong;

  /// No description provided for @morphInto.
  ///
  /// In en, this message translates to:
  /// **'Morph into'**
  String get morphInto;

  /// No description provided for @morph.
  ///
  /// In en, this message translates to:
  /// **'Morph'**
  String get morph;

  /// No description provided for @blendNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get blendNormal;

  /// No description provided for @blendDarken.
  ///
  /// In en, this message translates to:
  /// **'Darken'**
  String get blendDarken;

  /// No description provided for @blendMultiply.
  ///
  /// In en, this message translates to:
  /// **'Multiply'**
  String get blendMultiply;

  /// No description provided for @blendColorBurn.
  ///
  /// In en, this message translates to:
  /// **'Color burn'**
  String get blendColorBurn;

  /// No description provided for @blendLinearBurn.
  ///
  /// In en, this message translates to:
  /// **'Linear burn'**
  String get blendLinearBurn;

  /// No description provided for @blendDarkerColor.
  ///
  /// In en, this message translates to:
  /// **'Darker color'**
  String get blendDarkerColor;

  /// No description provided for @blendLighten.
  ///
  /// In en, this message translates to:
  /// **'Lighten'**
  String get blendLighten;

  /// No description provided for @blendScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get blendScreen;

  /// No description provided for @blendColorDodge.
  ///
  /// In en, this message translates to:
  /// **'Color dodge'**
  String get blendColorDodge;

  /// No description provided for @blendLinearDodge.
  ///
  /// In en, this message translates to:
  /// **'Linear dodge'**
  String get blendLinearDodge;

  /// No description provided for @blendLighterColor.
  ///
  /// In en, this message translates to:
  /// **'Lighter color'**
  String get blendLighterColor;

  /// No description provided for @blendOverlay.
  ///
  /// In en, this message translates to:
  /// **'Overlay'**
  String get blendOverlay;

  /// No description provided for @blendSoftLight.
  ///
  /// In en, this message translates to:
  /// **'Soft light'**
  String get blendSoftLight;

  /// No description provided for @blendHardLight.
  ///
  /// In en, this message translates to:
  /// **'Hard light'**
  String get blendHardLight;

  /// No description provided for @blendVividLight.
  ///
  /// In en, this message translates to:
  /// **'Vivid light'**
  String get blendVividLight;

  /// No description provided for @blendLinearLight.
  ///
  /// In en, this message translates to:
  /// **'Linear light'**
  String get blendLinearLight;

  /// No description provided for @blendPinLight.
  ///
  /// In en, this message translates to:
  /// **'Pin light'**
  String get blendPinLight;

  /// No description provided for @blendHardMix.
  ///
  /// In en, this message translates to:
  /// **'Hard mix'**
  String get blendHardMix;

  /// No description provided for @blendDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get blendDifference;

  /// No description provided for @blendExclusion.
  ///
  /// In en, this message translates to:
  /// **'Exclusion'**
  String get blendExclusion;

  /// No description provided for @blendSubtract.
  ///
  /// In en, this message translates to:
  /// **'Subtract'**
  String get blendSubtract;

  /// No description provided for @blendDivide.
  ///
  /// In en, this message translates to:
  /// **'Divide'**
  String get blendDivide;

  /// No description provided for @blendHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get blendHue;

  /// No description provided for @blendSaturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get blendSaturation;

  /// No description provided for @blendColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get blendColor;

  /// No description provided for @blendLuminosity.
  ///
  /// In en, this message translates to:
  /// **'Luminosity'**
  String get blendLuminosity;

  /// No description provided for @blendMask.
  ///
  /// In en, this message translates to:
  /// **'Mask'**
  String get blendMask;

  /// No description provided for @blendCutout.
  ///
  /// In en, this message translates to:
  /// **'Cutout'**
  String get blendCutout;

  /// No description provided for @blendIntersect.
  ///
  /// In en, this message translates to:
  /// **'Intersect'**
  String get blendIntersect;

  /// No description provided for @fxBlend.
  ///
  /// In en, this message translates to:
  /// **'Blend'**
  String get fxBlend;

  /// No description provided for @fxClipToBelow.
  ///
  /// In en, this message translates to:
  /// **'Clip to layer below'**
  String get fxClipToBelow;

  /// Header of the effect stack with the number of effects on the layer.
  ///
  /// In en, this message translates to:
  /// **'EFFECTS · {n}'**
  String fxEffectsCount(int n);

  /// No description provided for @fxAddEffect.
  ///
  /// In en, this message translates to:
  /// **'Add effect'**
  String get fxAddEffect;

  /// No description provided for @fxTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get fxTurnOff;

  /// No description provided for @fxTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get fxTurnOn;

  /// No description provided for @fxMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get fxMoveUp;

  /// No description provided for @fxMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get fxMoveDown;

  /// No description provided for @fxFold.
  ///
  /// In en, this message translates to:
  /// **'Fold'**
  String get fxFold;

  /// No description provided for @fxShowSettings.
  ///
  /// In en, this message translates to:
  /// **'Show settings'**
  String get fxShowSettings;

  /// No description provided for @addExpression.
  ///
  /// In en, this message translates to:
  /// **'Add expression'**
  String get addExpression;

  /// No description provided for @editExpression.
  ///
  /// In en, this message translates to:
  /// **'Edit expression'**
  String get editExpression;

  /// No description provided for @addKeyframe.
  ///
  /// In en, this message translates to:
  /// **'Add keyframe'**
  String get addKeyframe;

  /// No description provided for @removeKeyframe.
  ///
  /// In en, this message translates to:
  /// **'Remove keyframe'**
  String get removeKeyframe;

  /// No description provided for @fxChooseCube.
  ///
  /// In en, this message translates to:
  /// **'Choose .cube file'**
  String get fxChooseCube;

  /// No description provided for @fxReplaceCube.
  ///
  /// In en, this message translates to:
  /// **'Replace .cube file'**
  String get fxReplaceCube;

  /// Placeholder of the effect browser's search field; n is the size of the effect library.
  ///
  /// In en, this message translates to:
  /// **'Search {n} effects'**
  String fxSearchEffects(int n);

  /// Two-line footer of the effect browser while an effect is shown on the canvas: the effect's name, then a note that it is a live preview.
  ///
  /// In en, this message translates to:
  /// **'{name}\npreviewing live'**
  String fxPreviewingLive(String name);

  /// Title of the expression sheet; label is the property being scripted.
  ///
  /// In en, this message translates to:
  /// **'Expression · {label}'**
  String exprTitle(String label);

  /// No description provided for @exprWiggle.
  ///
  /// In en, this message translates to:
  /// **'Wiggle'**
  String get exprWiggle;

  /// No description provided for @exprShake.
  ///
  /// In en, this message translates to:
  /// **'Shake'**
  String get exprShake;

  /// No description provided for @exprLoop.
  ///
  /// In en, this message translates to:
  /// **'Loop'**
  String get exprLoop;

  /// No description provided for @exprPingPong.
  ///
  /// In en, this message translates to:
  /// **'Ping-pong'**
  String get exprPingPong;

  /// No description provided for @exprSpin.
  ///
  /// In en, this message translates to:
  /// **'Spin'**
  String get exprSpin;

  /// No description provided for @exprPulse.
  ///
  /// In en, this message translates to:
  /// **'Pulse'**
  String get exprPulse;

  /// No description provided for @exprClamp.
  ///
  /// In en, this message translates to:
  /// **'Clamp'**
  String get exprClamp;

  /// No description provided for @exprApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get exprApply;

  /// No description provided for @fontsTitle.
  ///
  /// In en, this message translates to:
  /// **'Fonts'**
  String get fontsTitle;

  /// No description provided for @importFontFile.
  ///
  /// In en, this message translates to:
  /// **'Import a font file'**
  String get importFontFile;

  /// No description provided for @searchFonts.
  ///
  /// In en, this message translates to:
  /// **'Search fonts'**
  String get searchFonts;

  /// No description provided for @fontsOnDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get fontsOnDevice;

  /// No description provided for @fontBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built in'**
  String get fontBuiltIn;

  /// No description provided for @fontImported.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get fontImported;

  /// No description provided for @fontDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download {family}: {error}'**
  String fontDownloadFailed(String family, String error);

  /// No description provided for @fontImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import {name}: {error}'**
  String fontImportFailed(String name, String error);

  /// No description provided for @shapesTitle.
  ///
  /// In en, this message translates to:
  /// **'Shapes'**
  String get shapesTitle;

  /// No description provided for @shapeFilled.
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get shapeFilled;

  /// No description provided for @shapeRectangle.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get shapeRectangle;

  /// No description provided for @shapeRounded.
  ///
  /// In en, this message translates to:
  /// **'Rounded'**
  String get shapeRounded;

  /// No description provided for @shapeEllipse.
  ///
  /// In en, this message translates to:
  /// **'Ellipse'**
  String get shapeEllipse;

  /// No description provided for @pickFromCanvas.
  ///
  /// In en, this message translates to:
  /// **'Pick from the canvas'**
  String get pickFromCanvas;

  /// No description provided for @coloursInProject.
  ///
  /// In en, this message translates to:
  /// **'In this project'**
  String get coloursInProject;

  /// No description provided for @coloursSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get coloursSaved;

  /// No description provided for @saveColour.
  ///
  /// In en, this message translates to:
  /// **'Save colour'**
  String get saveColour;

  /// No description provided for @resetValue.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetValue;

  /// A frame size in pixels without a unit, e.g. “1080 × 1920”.
  ///
  /// In en, this message translates to:
  /// **'{width} × {height}'**
  String dimensions(int width, int height);

  /// A short length in seconds, e.g. “5 s” for a new element.
  ///
  /// In en, this message translates to:
  /// **'{n} s'**
  String durationSeconds(int n);

  /// No description provided for @widthByHeight.
  ///
  /// In en, this message translates to:
  /// **'W × H'**
  String get widthByHeight;

  /// No description provided for @widthShort.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get widthShort;

  /// No description provided for @heightShort.
  ///
  /// In en, this message translates to:
  /// **'H'**
  String get heightShort;

  /// No description provided for @unitPx.
  ///
  /// In en, this message translates to:
  /// **'px'**
  String get unitPx;

  /// No description provided for @unitFps.
  ///
  /// In en, this message translates to:
  /// **'fps'**
  String get unitFps;

  /// No description provided for @gifAsStill.
  ///
  /// In en, this message translates to:
  /// **'GIFs come in as a still image: the first frame'**
  String get gifAsStill;

  /// No description provided for @renameLayer.
  ///
  /// In en, this message translates to:
  /// **'Rename layer'**
  String get renameLayer;

  /// No description provided for @layerShow.
  ///
  /// In en, this message translates to:
  /// **'Show layer'**
  String get layerShow;

  /// No description provided for @layerHide.
  ///
  /// In en, this message translates to:
  /// **'Hide layer'**
  String get layerHide;

  /// No description provided for @layerReorder.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get layerReorder;

  /// No description provided for @layersNewOnTop.
  ///
  /// In en, this message translates to:
  /// **'New layers appear on top'**
  String get layersNewOnTop;

  /// No description provided for @previousKeyframe.
  ///
  /// In en, this message translates to:
  /// **'Previous keyframe'**
  String get previousKeyframe;

  /// No description provided for @nextKeyframe.
  ///
  /// In en, this message translates to:
  /// **'Next keyframe'**
  String get nextKeyframe;

  /// No description provided for @loopOn.
  ///
  /// In en, this message translates to:
  /// **'Loop on'**
  String get loopOn;

  /// No description provided for @loopOff.
  ///
  /// In en, this message translates to:
  /// **'Loop off'**
  String get loopOff;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @toolTransform.
  ///
  /// In en, this message translates to:
  /// **'Transform'**
  String get toolTransform;

  /// No description provided for @toolFill.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get toolFill;

  /// No description provided for @toolOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get toolOutline;

  /// No description provided for @toolBlend.
  ///
  /// In en, this message translates to:
  /// **'Blend'**
  String get toolBlend;

  /// No description provided for @toolLayer.
  ///
  /// In en, this message translates to:
  /// **'Layer'**
  String get toolLayer;

  /// No description provided for @bringForward.
  ///
  /// In en, this message translates to:
  /// **'Bring forward'**
  String get bringForward;

  /// No description provided for @sendBackward.
  ///
  /// In en, this message translates to:
  /// **'Send backward'**
  String get sendBackward;

  /// No description provided for @bringToFront.
  ///
  /// In en, this message translates to:
  /// **'Bring to front'**
  String get bringToFront;

  /// No description provided for @sendToBack.
  ///
  /// In en, this message translates to:
  /// **'Send to back'**
  String get sendToBack;

  /// No description provided for @layerVisible.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get layerVisible;

  /// No description provided for @fullScreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get fullScreen;

  /// No description provided for @exitFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get exitFullScreen;

  /// No description provided for @trMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get trMove;

  /// No description provided for @trRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get trRotate;

  /// No description provided for @trSkew.
  ///
  /// In en, this message translates to:
  /// **'Skew'**
  String get trSkew;

  /// No description provided for @tr3d.
  ///
  /// In en, this message translates to:
  /// **'3D'**
  String get tr3d;

  /// No description provided for @trSliders.
  ///
  /// In en, this message translates to:
  /// **'Sliders'**
  String get trSliders;

  /// No description provided for @trMovePad.
  ///
  /// In en, this message translates to:
  /// **'Move pad: drag to move the layer'**
  String get trMovePad;

  /// No description provided for @trMoveHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to move · 2 fingers = fine'**
  String get trMoveHint;

  /// No description provided for @trSnap.
  ///
  /// In en, this message translates to:
  /// **'Snap'**
  String get trSnap;

  /// No description provided for @trSnap15.
  ///
  /// In en, this message translates to:
  /// **'Snap 15°'**
  String get trSnap15;

  /// No description provided for @trReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get trReset;

  /// No description provided for @trFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get trFlat;

  /// No description provided for @trFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get trFit;

  /// No description provided for @trFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get trFill;

  /// No description provided for @trFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get trFlip;

  /// No description provided for @trLink.
  ///
  /// In en, this message translates to:
  /// **'Keep width and height linked'**
  String get trLink;

  /// No description provided for @trSkewX.
  ///
  /// In en, this message translates to:
  /// **'Skew X'**
  String get trSkewX;

  /// No description provided for @trSkewY.
  ///
  /// In en, this message translates to:
  /// **'Skew Y'**
  String get trSkewY;

  /// No description provided for @trTiltPad.
  ///
  /// In en, this message translates to:
  /// **'Tilt pad: drag to tilt the layer in 3D'**
  String get trTiltPad;

  /// No description provided for @trTiltHint.
  ///
  /// In en, this message translates to:
  /// **'↔ Tilt Y · ↕ Tilt X'**
  String get trTiltHint;

  /// A rotation of one or more whole turns plus the rest, e.g. 1 turn + 45°
  ///
  /// In en, this message translates to:
  /// **'{turns, plural, =1{1 turn} other{{turns} turns}} + {rest}°'**
  String trTurns(int turns, int rest);

  /// No description provided for @easeButton.
  ///
  /// In en, this message translates to:
  /// **'Ease'**
  String get easeButton;

  /// Which keyframe's incoming easing is being edited
  ///
  /// In en, this message translates to:
  /// **'Into keyframe {index} of {count}'**
  String easeInto(int index, int count);

  /// No description provided for @easeNeedsTwo.
  ///
  /// In en, this message translates to:
  /// **'Add a second keyframe to shape how the value travels between them.'**
  String get easeNeedsTwo;

  /// No description provided for @easePlaySegment.
  ///
  /// In en, this message translates to:
  /// **'Play this segment'**
  String get easePlaySegment;

  /// No description provided for @easeApplyAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all keyframes'**
  String get easeApplyAll;

  /// No description provided for @easeCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy easing'**
  String get easeCopy;

  /// No description provided for @easePaste.
  ///
  /// In en, this message translates to:
  /// **'Paste easing'**
  String get easePaste;

  /// No description provided for @easeMirror.
  ///
  /// In en, this message translates to:
  /// **'Mirror'**
  String get easeMirror;

  /// No description provided for @easeCurve.
  ///
  /// In en, this message translates to:
  /// **'Curve'**
  String get easeCurve;

  /// No description provided for @easeSpring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get easeSpring;

  /// No description provided for @easeSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get easeSteps;

  /// No description provided for @easeHold.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get easeHold;

  /// No description provided for @easeBounce.
  ///
  /// In en, this message translates to:
  /// **'Bounce'**
  String get easeBounce;

  /// No description provided for @easeElastic.
  ///
  /// In en, this message translates to:
  /// **'Elastic'**
  String get easeElastic;

  /// No description provided for @easeSwing.
  ///
  /// In en, this message translates to:
  /// **'Swing'**
  String get easeSwing;

  /// No description provided for @easeWiggle.
  ///
  /// In en, this message translates to:
  /// **'Wiggle'**
  String get easeWiggle;

  /// No description provided for @easeLinear.
  ///
  /// In en, this message translates to:
  /// **'Linear'**
  String get easeLinear;

  /// No description provided for @easeIn.
  ///
  /// In en, this message translates to:
  /// **'Ease in'**
  String get easeIn;

  /// No description provided for @easeOut.
  ///
  /// In en, this message translates to:
  /// **'Ease out'**
  String get easeOut;

  /// No description provided for @easeInOut.
  ///
  /// In en, this message translates to:
  /// **'Ease in-out'**
  String get easeInOut;

  /// No description provided for @easeGraph.
  ///
  /// In en, this message translates to:
  /// **'Easing curve: drag the handles to reshape it'**
  String get easeGraph;

  /// No description provided for @easeBounces.
  ///
  /// In en, this message translates to:
  /// **'Bounces'**
  String get easeBounces;

  /// No description provided for @easeBounciness.
  ///
  /// In en, this message translates to:
  /// **'Bounciness'**
  String get easeBounciness;

  /// No description provided for @easeOscillations.
  ///
  /// In en, this message translates to:
  /// **'Oscillations'**
  String get easeOscillations;

  /// No description provided for @easeDecay.
  ///
  /// In en, this message translates to:
  /// **'Decay'**
  String get easeDecay;

  /// No description provided for @easeAmplitude.
  ///
  /// In en, this message translates to:
  /// **'Amplitude'**
  String get easeAmplitude;

  /// No description provided for @easeCycles.
  ///
  /// In en, this message translates to:
  /// **'Cycles'**
  String get easeCycles;

  /// No description provided for @easeSharpness.
  ///
  /// In en, this message translates to:
  /// **'Sharpness'**
  String get easeSharpness;

  /// No description provided for @easeFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get easeFrequency;

  /// No description provided for @easeMagnitude.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get easeMagnitude;

  /// No description provided for @easeSeed.
  ///
  /// In en, this message translates to:
  /// **'Seed'**
  String get easeSeed;

  /// No description provided for @easeStepCount.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get easeStepCount;

  /// No description provided for @easeSmoothing.
  ///
  /// In en, this message translates to:
  /// **'Smoothing'**
  String get easeSmoothing;

  /// No description provided for @psTitle.
  ///
  /// In en, this message translates to:
  /// **'Project settings'**
  String get psTitle;

  /// No description provided for @psApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get psApply;

  /// No description provided for @psReframe.
  ///
  /// In en, this message translates to:
  /// **'When the frame changes, layers'**
  String get psReframe;

  /// No description provided for @psKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep size'**
  String get psKeep;

  /// No description provided for @psSwap.
  ///
  /// In en, this message translates to:
  /// **'Swap width and height'**
  String get psSwap;

  /// No description provided for @psSummary.
  ///
  /// In en, this message translates to:
  /// **'Length {length} · {layers} layers · edited for {time}'**
  String psSummary(String length, int layers, String time);

  /// No description provided for @psHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String psHours(int hours, int minutes);

  /// No description provided for @psMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String psMinutes(int minutes);

  /// No description provided for @timelineFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get timelineFit;

  /// No description provided for @splitHere.
  ///
  /// In en, this message translates to:
  /// **'Split here'**
  String get splitHere;

  /// No description provided for @alignTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get alignTop;

  /// No description provided for @alignMiddle.
  ///
  /// In en, this message translates to:
  /// **'Middle'**
  String get alignMiddle;

  /// No description provided for @alignBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get alignBottom;

  /// No description provided for @alignToCanvas.
  ///
  /// In en, this message translates to:
  /// **'To canvas'**
  String get alignToCanvas;

  /// No description provided for @alignToSelection.
  ///
  /// In en, this message translates to:
  /// **'To selection'**
  String get alignToSelection;

  /// No description provided for @distribute.
  ///
  /// In en, this message translates to:
  /// **'Distribute'**
  String get distribute;

  /// No description provided for @distributeVertically.
  ///
  /// In en, this message translates to:
  /// **'Distribute vertically'**
  String get distributeVertically;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @copyLayers.
  ///
  /// In en, this message translates to:
  /// **'Copy layers'**
  String get copyLayers;

  /// No description provided for @lineUp.
  ///
  /// In en, this message translates to:
  /// **'Line up in time'**
  String get lineUp;

  /// No description provided for @selectLayers.
  ///
  /// In en, this message translates to:
  /// **'Select layers…'**
  String get selectLayers;

  /// No description provided for @layerCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 layer} other{{count} layers}}'**
  String layerCount(int count);

  /// No description provided for @withKeyframes.
  ///
  /// In en, this message translates to:
  /// **'with keyframes'**
  String get withKeyframes;

  /// No description provided for @pasteLayers.
  ///
  /// In en, this message translates to:
  /// **'Paste layers'**
  String get pasteLayers;

  /// No description provided for @atThePlayhead.
  ///
  /// In en, this message translates to:
  /// **'at the playhead'**
  String get atThePlayhead;

  /// No description provided for @copyStyle.
  ///
  /// In en, this message translates to:
  /// **'Copy style'**
  String get copyStyle;

  /// No description provided for @pasteStyle.
  ///
  /// In en, this message translates to:
  /// **'Paste style'**
  String get pasteStyle;

  /// No description provided for @pasteStyleHint.
  ///
  /// In en, this message translates to:
  /// **'fill, outline, shadow'**
  String get pasteStyleHint;

  /// No description provided for @saveAsElement.
  ///
  /// In en, this message translates to:
  /// **'Save as element'**
  String get saveAsElement;

  /// No description provided for @saveAsElementHint.
  ///
  /// In en, this message translates to:
  /// **'reuse in any project'**
  String get saveAsElementHint;

  /// No description provided for @savedAsElement.
  ///
  /// In en, this message translates to:
  /// **'Saved “{name}” to your elements'**
  String savedAsElement(String name);

  /// No description provided for @layersMenu.
  ///
  /// In en, this message translates to:
  /// **'Layers menu'**
  String get layersMenu;

  /// No description provided for @canvasTools.
  ///
  /// In en, this message translates to:
  /// **'Canvas zoom and guides'**
  String get canvasTools;

  /// No description provided for @canvasGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get canvasGrid;

  /// No description provided for @canvasSafeAreas.
  ///
  /// In en, this message translates to:
  /// **'Safe areas'**
  String get canvasSafeAreas;

  /// No description provided for @timelineShowNames.
  ///
  /// In en, this message translates to:
  /// **'Show layer names'**
  String get timelineShowNames;

  /// No description provided for @timelineHideNames.
  ///
  /// In en, this message translates to:
  /// **'Hide layer names'**
  String get timelineHideNames;

  /// No description provided for @cutBefore.
  ///
  /// In en, this message translates to:
  /// **'Cut before'**
  String get cutBefore;

  /// No description provided for @cutAfter.
  ///
  /// In en, this message translates to:
  /// **'Cut after'**
  String get cutAfter;

  /// No description provided for @cutBeforeHint.
  ///
  /// In en, this message translates to:
  /// **'Delete the part before the playhead'**
  String get cutBeforeHint;

  /// No description provided for @cutAfterHint.
  ///
  /// In en, this message translates to:
  /// **'Delete the part after the playhead'**
  String get cutAfterHint;

  /// No description provided for @splitThis.
  ///
  /// In en, this message translates to:
  /// **'Split this clip'**
  String get splitThis;

  /// No description provided for @splitEveryLayer.
  ///
  /// In en, this message translates to:
  /// **'Split every layer here'**
  String get splitEveryLayer;

  /// No description provided for @splitDone.
  ///
  /// In en, this message translates to:
  /// **'Split in 2'**
  String get splitDone;

  /// No description provided for @splitDoneMany.
  ///
  /// In en, this message translates to:
  /// **'Split {count} clips'**
  String splitDoneMany(int count);

  /// No description provided for @splitOffClip.
  ///
  /// In en, this message translates to:
  /// **'The playhead isn\'t on this clip.'**
  String get splitOffClip;

  /// No description provided for @goToClip.
  ///
  /// In en, this message translates to:
  /// **'Go to clip'**
  String get goToClip;

  /// No description provided for @inTime.
  ///
  /// In en, this message translates to:
  /// **'In time'**
  String get inTime;

  /// No description provided for @alignStarts.
  ///
  /// In en, this message translates to:
  /// **'Line up starts'**
  String get alignStarts;

  /// No description provided for @alignEnds.
  ///
  /// In en, this message translates to:
  /// **'Line up ends'**
  String get alignEnds;

  /// No description provided for @splitAllHere.
  ///
  /// In en, this message translates to:
  /// **'Split all here'**
  String get splitAllHere;

  /// No description provided for @tipsTitle.
  ///
  /// In en, this message translates to:
  /// **'How the timeline moves'**
  String get tipsTitle;

  /// No description provided for @tipsCard.
  ///
  /// In en, this message translates to:
  /// **'New: an easier timeline'**
  String get tipsCard;

  /// No description provided for @tipsShow.
  ///
  /// In en, this message translates to:
  /// **'See how'**
  String get tipsShow;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @timelineTips.
  ///
  /// In en, this message translates to:
  /// **'Timeline tips'**
  String get timelineTips;

  /// No description provided for @tipTap.
  ///
  /// In en, this message translates to:
  /// **'Tap a clip'**
  String get tipTap;

  /// No description provided for @tipTapBody.
  ///
  /// In en, this message translates to:
  /// **'Pick it: orange handles, scissors and the quick bar appear.'**
  String get tipTapBody;

  /// No description provided for @tipSlide.
  ///
  /// In en, this message translates to:
  /// **'Slide a picked clip'**
  String get tipSlide;

  /// No description provided for @tipSlideBody.
  ///
  /// In en, this message translates to:
  /// **'Move it in time; slide up or down to put it on another row.'**
  String get tipSlideBody;

  /// No description provided for @tipScroll.
  ///
  /// In en, this message translates to:
  /// **'Slide anywhere else'**
  String get tipScroll;

  /// No description provided for @tipScrollBody.
  ///
  /// In en, this message translates to:
  /// **'Scroll the timeline. A clip that is not picked never moves by accident.'**
  String get tipScrollBody;

  /// No description provided for @tipHold.
  ///
  /// In en, this message translates to:
  /// **'Long-press and slide'**
  String get tipHold;

  /// No description provided for @tipHoldBody.
  ///
  /// In en, this message translates to:
  /// **'Pick any clip and move it in one go.'**
  String get tipHoldBody;

  /// No description provided for @tipSelect.
  ///
  /// In en, this message translates to:
  /// **'Long-press and let go'**
  String get tipSelect;

  /// No description provided for @tipSelectBody.
  ///
  /// In en, this message translates to:
  /// **'Select mode: tick more clips, then move, cut or line them up together.'**
  String get tipSelectBody;

  /// No description provided for @tipTrim.
  ///
  /// In en, this message translates to:
  /// **'Drag an orange handle'**
  String get tipTrim;

  /// No description provided for @tipTrimBody.
  ///
  /// In en, this message translates to:
  /// **'Trim the clip; it shows the time and snaps to the playhead and other clips.'**
  String get tipTrimBody;

  /// No description provided for @tipPinch.
  ///
  /// In en, this message translates to:
  /// **'Pinch'**
  String get tipPinch;

  /// No description provided for @tipPinchBody.
  ///
  /// In en, this message translates to:
  /// **'Zoom the timeline in or out. Fit shows the whole project.'**
  String get tipPinchBody;

  /// No description provided for @tipRow.
  ///
  /// In en, this message translates to:
  /// **'Hold a row and slide'**
  String get tipRow;

  /// No description provided for @tipRowBody.
  ///
  /// In en, this message translates to:
  /// **'Hold an empty part of a row, its icon or the ≡ grip, then slide the whole layer up or down.'**
  String get tipRowBody;

  /// No description provided for @tipSplit.
  ///
  /// In en, this message translates to:
  /// **'Tap the scissors'**
  String get tipSplit;

  /// No description provided for @tipSplitBody.
  ///
  /// In en, this message translates to:
  /// **'Split the picked clip at the playhead. Both halves stay on the row.'**
  String get tipSplitBody;

  /// No description provided for @layerMoved.
  ///
  /// In en, this message translates to:
  /// **'Layer moved'**
  String get layerMoved;

  /// No description provided for @shapeGroupRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get shapeGroupRecent;

  /// No description provided for @shapeGroupBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get shapeGroupBasic;

  /// No description provided for @shapeGroupArrows.
  ///
  /// In en, this message translates to:
  /// **'Lines & arrows'**
  String get shapeGroupArrows;

  /// No description provided for @shapeGroupCallouts.
  ///
  /// In en, this message translates to:
  /// **'Callouts'**
  String get shapeGroupCallouts;

  /// No description provided for @shapeGroupSymbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols'**
  String get shapeGroupSymbols;

  /// No description provided for @shapeGroupNature.
  ///
  /// In en, this message translates to:
  /// **'Nature'**
  String get shapeGroupNature;

  /// No description provided for @shapeGroupObjects.
  ///
  /// In en, this message translates to:
  /// **'Objects'**
  String get shapeGroupObjects;

  /// No description provided for @shapeGroupPeople.
  ///
  /// In en, this message translates to:
  /// **'People & hands'**
  String get shapeGroupPeople;

  /// No description provided for @shapeGroupDecor.
  ///
  /// In en, this message translates to:
  /// **'Badges & decor'**
  String get shapeGroupDecor;

  /// No description provided for @shapeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search shapes: heart, arrow, badge…'**
  String get shapeSearchHint;

  /// No description provided for @shapeNoResults.
  ///
  /// In en, this message translates to:
  /// **'No shapes match. Try another word.'**
  String get shapeNoResults;

  /// No description provided for @shapeHandle.
  ///
  /// In en, this message translates to:
  /// **'Reshape: drag to change {param}'**
  String shapeHandle(String param);

  /// No description provided for @changeShape.
  ///
  /// In en, this message translates to:
  /// **'Change shape'**
  String get changeShape;

  /// No description provided for @toolShape.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get toolShape;

  /// No description provided for @fxLookGlowUp.
  ///
  /// In en, this message translates to:
  /// **'Glow Up'**
  String get fxLookGlowUp;

  /// No description provided for @fxLookGlitchWorld.
  ///
  /// In en, this message translates to:
  /// **'Glitch World'**
  String get fxLookGlitchWorld;

  /// No description provided for @fxLookRetroWave.
  ///
  /// In en, this message translates to:
  /// **'Retro Wave'**
  String get fxLookRetroWave;

  /// No description provided for @fxLookMovieLooks.
  ///
  /// In en, this message translates to:
  /// **'Movie Looks'**
  String get fxLookMovieLooks;

  /// No description provided for @fxLookFireSmoke.
  ///
  /// In en, this message translates to:
  /// **'Fire & Smoke'**
  String get fxLookFireSmoke;

  /// No description provided for @fxLookGalaxyStars.
  ///
  /// In en, this message translates to:
  /// **'Galaxy & Stars'**
  String get fxLookGalaxyStars;

  /// No description provided for @fxLookLensFlares.
  ///
  /// In en, this message translates to:
  /// **'Lens Flares'**
  String get fxLookLensFlares;

  /// No description provided for @fxLookKaleidoscope.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope'**
  String get fxLookKaleidoscope;

  /// No description provided for @fxLookNorthernLights.
  ///
  /// In en, this message translates to:
  /// **'Northern Lights'**
  String get fxLookNorthernLights;

  /// No description provided for @fxLookWaterRipples.
  ///
  /// In en, this message translates to:
  /// **'Water Ripples'**
  String get fxLookWaterRipples;

  /// No description provided for @fxLookLiquidFlow.
  ///
  /// In en, this message translates to:
  /// **'Liquid Flow'**
  String get fxLookLiquidFlow;

  /// No description provided for @fxLookHeatVision.
  ///
  /// In en, this message translates to:
  /// **'Heat Vision'**
  String get fxLookHeatVision;

  /// No description provided for @fxLookMirrorSplit.
  ///
  /// In en, this message translates to:
  /// **'Mirror Split'**
  String get fxLookMirrorSplit;

  /// No description provided for @fxLookPixelKingdom.
  ///
  /// In en, this message translates to:
  /// **'Pixel Kingdom'**
  String get fxLookPixelKingdom;

  /// No description provided for @fxLookComicDots.
  ///
  /// In en, this message translates to:
  /// **'Comic Dots'**
  String get fxLookComicDots;

  /// No description provided for @fxLookStainedGlass.
  ///
  /// In en, this message translates to:
  /// **'Stained Glass'**
  String get fxLookStainedGlass;

  /// No description provided for @fxLookGodRays.
  ///
  /// In en, this message translates to:
  /// **'God Rays'**
  String get fxLookGodRays;

  /// No description provided for @fxLookSpeedBlur.
  ///
  /// In en, this message translates to:
  /// **'Speed Blur'**
  String get fxLookSpeedBlur;

  /// No description provided for @fxLookPrismLight.
  ///
  /// In en, this message translates to:
  /// **'Prism Light'**
  String get fxLookPrismLight;

  /// No description provided for @fxLookGlitterShine.
  ///
  /// In en, this message translates to:
  /// **'Glitter Shine'**
  String get fxLookGlitterShine;

  /// No description provided for @fxGroupBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get fxGroupBlur;

  /// No description provided for @fxGroupColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get fxGroupColor;

  /// No description provided for @fxGroupDistort.
  ///
  /// In en, this message translates to:
  /// **'Distort'**
  String get fxGroupDistort;

  /// No description provided for @fxGroupGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get fxGroupGenerate;

  /// No description provided for @fxGroup3d.
  ///
  /// In en, this message translates to:
  /// **'3D'**
  String get fxGroup3d;

  /// No description provided for @fxGroupDrawing.
  ///
  /// In en, this message translates to:
  /// **'Drawing & edges'**
  String get fxGroupDrawing;

  /// No description provided for @fxGroupStylize.
  ///
  /// In en, this message translates to:
  /// **'Stylize & light'**
  String get fxGroupStylize;

  /// No description provided for @fxGroupTransform.
  ///
  /// In en, this message translates to:
  /// **'Move & shake'**
  String get fxGroupTransform;

  /// No description provided for @fxGroupMatte.
  ///
  /// In en, this message translates to:
  /// **'Matte & opacity'**
  String get fxGroupMatte;

  /// No description provided for @fxGroupText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get fxGroupText;

  /// No description provided for @fxGroupRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get fxGroupRepeat;

  /// No description provided for @fxGroupTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get fxGroupTime;

  /// No description provided for @fxGroupTransition.
  ///
  /// In en, this message translates to:
  /// **'Transition'**
  String get fxGroupTransition;

  /// No description provided for @fxGroupOther.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get fxGroupOther;

  /// No description provided for @fxTabLooks.
  ///
  /// In en, this message translates to:
  /// **'Looks'**
  String get fxTabLooks;

  /// No description provided for @fxTabCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get fxTabCategories;

  /// No description provided for @fxTabFavourites.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get fxTabFavourites;

  /// No description provided for @fxTabRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get fxTabRecent;

  /// No description provided for @fxPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get fxPopular;

  /// No description provided for @fxLooksHint.
  ///
  /// In en, this message translates to:
  /// **'Looks · tap to open'**
  String get fxLooksHint;

  /// No description provided for @fxHeavy.
  ///
  /// In en, this message translates to:
  /// **'Heavy'**
  String get fxHeavy;

  /// No description provided for @fxFilterText.
  ///
  /// In en, this message translates to:
  /// **'Works on text'**
  String get fxFilterText;

  /// No description provided for @fxFilterLight.
  ///
  /// In en, this message translates to:
  /// **'Light only'**
  String get fxFilterLight;

  /// No description provided for @fxNoFavourites.
  ///
  /// In en, this message translates to:
  /// **'Tap ★ on an effect to keep it here.'**
  String get fxNoFavourites;

  /// No description provided for @fxNoRecent.
  ///
  /// In en, this message translates to:
  /// **'Effects you add show up here.'**
  String get fxNoRecent;

  /// No description provided for @fxFavourite.
  ///
  /// In en, this message translates to:
  /// **'Favourite'**
  String get fxFavourite;

  /// No description provided for @fxResults.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 result} other{{n} results}}'**
  String fxResults(int n);

  /// No description provided for @fxAlsoMatching.
  ///
  /// In en, this message translates to:
  /// **'also matching {words}'**
  String fxAlsoMatching(String words);

  /// No description provided for @fxEssentials.
  ///
  /// In en, this message translates to:
  /// **'Essentials'**
  String get fxEssentials;

  /// No description provided for @fxAllSettings.
  ///
  /// In en, this message translates to:
  /// **'All settings · {n}'**
  String fxAllSettings(int n);

  /// No description provided for @fxSolo.
  ///
  /// In en, this message translates to:
  /// **'Solo (only this)'**
  String get fxSolo;

  /// No description provided for @fxCopyEffect.
  ///
  /// In en, this message translates to:
  /// **'Copy effect'**
  String get fxCopyEffect;

  /// No description provided for @fxResetSettings.
  ///
  /// In en, this message translates to:
  /// **'Reset settings'**
  String get fxResetSettings;

  /// No description provided for @fxPasteEffects.
  ///
  /// In en, this message translates to:
  /// **'Paste effects'**
  String get fxPasteEffects;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'id',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'id':
      return AppLocalizationsId();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
