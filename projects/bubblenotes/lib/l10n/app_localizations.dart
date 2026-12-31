import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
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
    Locale('en'),
    Locale('it'),
  ];

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the language used by the app.'**
  String get languageDescription;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemLanguage;

  /// No description provided for @italian.
  ///
  /// In en, this message translates to:
  /// **'Italiano'**
  String get italian;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @appTheme.
  ///
  /// In en, this message translates to:
  /// **'App theme'**
  String get appTheme;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @automatic.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get automatic;

  /// No description provided for @toolOrder.
  ///
  /// In en, this message translates to:
  /// **'Tool list order'**
  String get toolOrder;

  /// No description provided for @toolOrderAlphabeticalDescription.
  ///
  /// In en, this message translates to:
  /// **'Sort tools alphabetically within each list.'**
  String get toolOrderAlphabeticalDescription;

  /// No description provided for @toolOrderCustomDescription.
  ///
  /// In en, this message translates to:
  /// **'Drag the handle to reorder tools or move them between lists.'**
  String get toolOrderCustomDescription;

  /// No description provided for @toolOrderRecentDescription.
  ///
  /// In en, this message translates to:
  /// **'Show recently used tools first.'**
  String get toolOrderRecentDescription;

  /// No description provided for @alphabetical.
  ///
  /// In en, this message translates to:
  /// **'Alphabetical'**
  String get alphabetical;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @lastUsed.
  ///
  /// In en, this message translates to:
  /// **'Last used'**
  String get lastUsed;

  /// No description provided for @resetToolLists.
  ///
  /// In en, this message translates to:
  /// **'Restore default lists'**
  String get resetToolLists;

  /// No description provided for @toolListsRestored.
  ///
  /// In en, this message translates to:
  /// **'Tool lists restored to their defaults.'**
  String get toolListsRestored;

  /// No description provided for @multiTouchUndo.
  ///
  /// In en, this message translates to:
  /// **'Multi-touch undo and redo'**
  String get multiTouchUndo;

  /// No description provided for @multiTouchUndoDescription.
  ///
  /// In en, this message translates to:
  /// **'Two-finger tap = undo; three-finger tap = redo'**
  String get multiTouchUndoDescription;

  /// No description provided for @recognizeShapes.
  ///
  /// In en, this message translates to:
  /// **'Recognize shapes while drawing'**
  String get recognizeShapes;

  /// No description provided for @recognizeShapesDescription.
  ///
  /// In en, this message translates to:
  /// **'Turn long strokes into editable shapes'**
  String get recognizeShapesDescription;

  /// No description provided for @filledShapes.
  ///
  /// In en, this message translates to:
  /// **'Filled shapes by default'**
  String get filledShapes;

  /// No description provided for @filledShapesDescription.
  ///
  /// In en, this message translates to:
  /// **'New shapes are filled when enabled'**
  String get filledShapesDescription;

  /// No description provided for @googleDrive.
  ///
  /// In en, this message translates to:
  /// **'Google Drive'**
  String get googleDrive;

  /// No description provided for @driveQuotaWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning: Drive storage is full or over quota'**
  String get driveQuotaWarning;

  /// No description provided for @noAccountConnected.
  ///
  /// In en, this message translates to:
  /// **'No account connected'**
  String get noAccountConnected;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @saveToDrive.
  ///
  /// In en, this message translates to:
  /// **'Save to Drive'**
  String get saveToDrive;

  /// No description provided for @restoreFromDrive.
  ///
  /// In en, this message translates to:
  /// **'Restore from Drive'**
  String get restoreFromDrive;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Bubble Notes'**
  String get homeTitle;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettings;

  /// No description provided for @appThemeTooltip.
  ///
  /// In en, this message translates to:
  /// **'App theme'**
  String get appThemeTooltip;

  /// No description provided for @newDocument.
  ///
  /// In en, this message translates to:
  /// **'New document'**
  String get newDocument;

  /// No description provided for @importBnote.
  ///
  /// In en, this message translates to:
  /// **'Import .bnote'**
  String get importBnote;

  /// No description provided for @allFolders.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allFolders;

  /// No description provided for @emptyLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your library is empty'**
  String get emptyLibraryTitle;

  /// No description provided for @emptyLibraryDescription.
  ///
  /// In en, this message translates to:
  /// **'Create your first note to get started.'**
  String get emptyLibraryDescription;

  /// No description provided for @createFirstNote.
  ///
  /// In en, this message translates to:
  /// **'Create your first note'**
  String get createFirstNote;

  /// No description provided for @deleteDocuments.
  ///
  /// In en, this message translates to:
  /// **'Delete documents'**
  String get deleteDocuments;

  /// No description provided for @deleteCountConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} documents? This cannot be undone.'**
  String deleteCountConfirmation(int count);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @folder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folder;

  /// No description provided for @changeCover.
  ///
  /// In en, this message translates to:
  /// **'Change cover'**
  String get changeCover;

  /// No description provided for @sharePdf.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get sharePdf;

  /// No description provided for @exportPptx.
  ///
  /// In en, this message translates to:
  /// **'Export PPTX'**
  String get exportPptx;

  /// No description provided for @shareBnote.
  ///
  /// In en, this message translates to:
  /// **'Share .bnote'**
  String get shareBnote;

  /// No description provided for @savePdfToFile.
  ///
  /// In en, this message translates to:
  /// **'Save PDF to file'**
  String get savePdfToFile;

  /// No description provided for @saveBnoteToFile.
  ///
  /// In en, this message translates to:
  /// **'Save .bnote to file'**
  String get saveBnoteToFile;

  /// No description provided for @saveBnoteToDrive.
  ///
  /// In en, this message translates to:
  /// **'Save .bnote to Google Drive'**
  String get saveBnoteToDrive;

  /// No description provided for @moveToFolder.
  ///
  /// In en, this message translates to:
  /// **'Move to folder'**
  String get moveToFolder;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @renameDocument.
  ///
  /// In en, this message translates to:
  /// **'Rename document'**
  String get renameDocument;

  /// No description provided for @deleteDocumentConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"? This cannot be undone.'**
  String deleteDocumentConfirmation(String title);

  /// No description provided for @pdfPageOrder.
  ///
  /// In en, this message translates to:
  /// **'PDF page order'**
  String get pdfPageOrder;

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String pageNumber(int number);

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @device.
  ///
  /// In en, this message translates to:
  /// **'Device ({count})'**
  String device(int count);

  /// No description provided for @googleDriveCount.
  ///
  /// In en, this message translates to:
  /// **'Google Drive ({count})'**
  String googleDriveCount(int count);

  /// No description provided for @newDocumentTitle.
  ///
  /// In en, this message translates to:
  /// **'New document'**
  String get newDocumentTitle;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @myNotes.
  ///
  /// In en, this message translates to:
  /// **'My notes'**
  String get myNotes;

  /// No description provided for @cover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get cover;

  /// No description provided for @addCover.
  ///
  /// In en, this message translates to:
  /// **'Add cover'**
  String get addCover;

  /// No description provided for @documentBackgroundColor.
  ///
  /// In en, this message translates to:
  /// **'Document background color'**
  String get documentBackgroundColor;

  /// No description provided for @background.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get background;

  /// No description provided for @white.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get white;

  /// No description provided for @grid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get grid;

  /// No description provided for @lines.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get lines;

  /// No description provided for @dots.
  ///
  /// In en, this message translates to:
  /// **'Dots'**
  String get dots;

  /// No description provided for @selectedImage.
  ///
  /// In en, this message translates to:
  /// **'Image selected'**
  String get selectedImage;

  /// No description provided for @selectedPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF selected'**
  String get selectedPdf;

  /// No description provided for @imagePdf.
  ///
  /// In en, this message translates to:
  /// **'Image/PDF'**
  String get imagePdf;

  /// No description provided for @paperSize.
  ///
  /// In en, this message translates to:
  /// **'Paper size'**
  String get paperSize;

  /// No description provided for @unlimited.
  ///
  /// In en, this message translates to:
  /// **'Infinite'**
  String get unlimited;

  /// No description provided for @portrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get portrait;

  /// No description provided for @landscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get landscape;

  /// No description provided for @infiniteCanvasDescription.
  ///
  /// In en, this message translates to:
  /// **'Infinite canvas with a continuous grid for maps and freeform notes.'**
  String get infiniteCanvasDescription;

  /// No description provided for @paperDescription.
  ///
  /// In en, this message translates to:
  /// **'{format} sheet ({dimensions} · {points} pt)'**
  String paperDescription(String format, String dimensions, String points);

  /// No description provided for @cropCover.
  ///
  /// In en, this message translates to:
  /// **'Crop cover'**
  String get cropCover;

  /// No description provided for @useCrop.
  ///
  /// In en, this message translates to:
  /// **'Use crop'**
  String get useCrop;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @zoomValue.
  ///
  /// In en, this message translates to:
  /// **'Zoom {value}'**
  String zoomValue(String value);

  /// No description provided for @coordinateValue.
  ///
  /// In en, this message translates to:
  /// **'{axis} {value}'**
  String coordinateValue(String axis, String value);

  /// No description provided for @emptyDocumentList.
  ///
  /// In en, this message translates to:
  /// **'No documents'**
  String get emptyDocumentList;

  /// No description provided for @emptyDocumentHint.
  ///
  /// In en, this message translates to:
  /// **'Create your first note'**
  String get emptyDocumentHint;

  /// No description provided for @driveFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'.bnote files in Google Drive (Bubble Notes folder)'**
  String get driveFilesTitle;

  /// No description provided for @refreshDrive.
  ///
  /// In en, this message translates to:
  /// **'Refresh from Drive'**
  String get refreshDrive;

  /// No description provided for @noDriveFiles.
  ///
  /// In en, this message translates to:
  /// **'No .bnote files found in Google Drive.'**
  String get noDriveFiles;

  /// No description provided for @selectedImageBackground.
  ///
  /// In en, this message translates to:
  /// **'Image selected'**
  String get selectedImageBackground;

  /// No description provided for @selectedPdfBackground.
  ///
  /// In en, this message translates to:
  /// **'PDF selected'**
  String get selectedPdfBackground;

  /// No description provided for @cropBackground.
  ///
  /// In en, this message translates to:
  /// **'Crop background'**
  String get cropBackground;

  /// No description provided for @cropCoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Crop cover'**
  String get cropCoverTitle;

  /// No description provided for @use.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get use;

  /// No description provided for @crop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get crop;

  /// No description provided for @backgroundImagePdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose an image or PDF to use as the page background.'**
  String get backgroundImagePdfHelp;

  /// No description provided for @customColor.
  ///
  /// In en, this message translates to:
  /// **'Custom page color'**
  String get customColor;

  /// No description provided for @toolPreferences.
  ///
  /// In en, this message translates to:
  /// **'Tool preferences'**
  String get toolPreferences;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
