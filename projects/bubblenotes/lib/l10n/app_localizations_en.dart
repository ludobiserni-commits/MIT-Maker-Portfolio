// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsTitle => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageDescription => 'Choose the language used by the app.';

  @override
  String get systemLanguage => 'System';

  @override
  String get italian => 'Italiano';

  @override
  String get english => 'English';

  @override
  String get appTheme => 'App theme';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get automatic => 'System';

  @override
  String get toolOrder => 'Tool list order';

  @override
  String get toolOrderAlphabeticalDescription =>
      'Sort tools alphabetically within each list.';

  @override
  String get toolOrderCustomDescription =>
      'Drag the handle to reorder tools or move them between lists.';

  @override
  String get toolOrderRecentDescription => 'Show recently used tools first.';

  @override
  String get alphabetical => 'Alphabetical';

  @override
  String get custom => 'Custom';

  @override
  String get lastUsed => 'Last used';

  @override
  String get resetToolLists => 'Restore default lists';

  @override
  String get toolListsRestored => 'Tool lists restored to their defaults.';

  @override
  String get multiTouchUndo => 'Multi-touch undo and redo';

  @override
  String get multiTouchUndoDescription =>
      'Two-finger tap = undo; three-finger tap = redo';

  @override
  String get recognizeShapes => 'Recognize shapes while drawing';

  @override
  String get recognizeShapesDescription =>
      'Turn long strokes into editable shapes';

  @override
  String get filledShapes => 'Filled shapes by default';

  @override
  String get filledShapesDescription => 'New shapes are filled when enabled';

  @override
  String get googleDrive => 'Google Drive';

  @override
  String get driveQuotaWarning =>
      'Warning: Drive storage is full or over quota';

  @override
  String get noAccountConnected => 'No account connected';

  @override
  String get signIn => 'Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String get saveToDrive => 'Save to Drive';

  @override
  String get restoreFromDrive => 'Restore from Drive';

  @override
  String get homeTitle => 'Bubble Notes';

  @override
  String get appSettings => 'App settings';

  @override
  String get appThemeTooltip => 'App theme';

  @override
  String get newDocument => 'New document';

  @override
  String get importBnote => 'Import .bnote';

  @override
  String get allFolders => 'All';

  @override
  String get emptyLibraryTitle => 'Your library is empty';

  @override
  String get emptyLibraryDescription =>
      'Create your first note to get started.';

  @override
  String get createFirstNote => 'Create your first note';

  @override
  String get deleteDocuments => 'Delete documents';

  @override
  String deleteCountConfirmation(int count) {
    return 'Delete $count documents? This cannot be undone.';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get create => 'Create';

  @override
  String get rename => 'Rename';

  @override
  String get folder => 'Folder';

  @override
  String get changeCover => 'Change cover';

  @override
  String get sharePdf => 'Share PDF';

  @override
  String get exportPptx => 'Export PPTX';

  @override
  String get shareBnote => 'Share .bnote';

  @override
  String get savePdfToFile => 'Save PDF to file';

  @override
  String get saveBnoteToFile => 'Save .bnote to file';

  @override
  String get saveBnoteToDrive => 'Save .bnote to Google Drive';

  @override
  String get moveToFolder => 'Move to folder';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get renameDocument => 'Rename document';

  @override
  String deleteDocumentConfirmation(String title) {
    return 'Delete \"$title\"? This cannot be undone.';
  }

  @override
  String get pdfPageOrder => 'PDF page order';

  @override
  String pageNumber(int number) {
    return 'Page $number';
  }

  @override
  String get export => 'Export';

  @override
  String get open => 'Open';

  @override
  String get download => 'Download';

  @override
  String device(int count) {
    return 'Device ($count)';
  }

  @override
  String googleDriveCount(int count) {
    return 'Google Drive ($count)';
  }

  @override
  String get newDocumentTitle => 'New document';

  @override
  String get title => 'Title';

  @override
  String get myNotes => 'My notes';

  @override
  String get cover => 'Cover';

  @override
  String get addCover => 'Add cover';

  @override
  String get documentBackgroundColor => 'Document background color';

  @override
  String get background => 'Background';

  @override
  String get white => 'White';

  @override
  String get grid => 'Grid';

  @override
  String get lines => 'Lines';

  @override
  String get dots => 'Dots';

  @override
  String get selectedImage => 'Image selected';

  @override
  String get selectedPdf => 'PDF selected';

  @override
  String get imagePdf => 'Image/PDF';

  @override
  String get paperSize => 'Paper size';

  @override
  String get unlimited => 'Infinite';

  @override
  String get portrait => 'Portrait';

  @override
  String get landscape => 'Landscape';

  @override
  String get infiniteCanvasDescription =>
      'Infinite canvas with a continuous grid for maps and freeform notes.';

  @override
  String paperDescription(String format, String dimensions, String points) {
    return '$format sheet ($dimensions · $points pt)';
  }

  @override
  String get cropCover => 'Crop cover';

  @override
  String get useCrop => 'Use crop';

  @override
  String get skip => 'Skip';

  @override
  String zoomValue(String value) {
    return 'Zoom $value';
  }

  @override
  String coordinateValue(String axis, String value) {
    return '$axis $value';
  }

  @override
  String get emptyDocumentList => 'No documents';

  @override
  String get emptyDocumentHint => 'Create your first note';

  @override
  String get driveFilesTitle =>
      '.bnote files in Google Drive (Bubble Notes folder)';

  @override
  String get refreshDrive => 'Refresh from Drive';

  @override
  String get noDriveFiles => 'No .bnote files found in Google Drive.';

  @override
  String get selectedImageBackground => 'Image selected';

  @override
  String get selectedPdfBackground => 'PDF selected';

  @override
  String get cropBackground => 'Crop background';

  @override
  String get cropCoverTitle => 'Crop cover';

  @override
  String get use => 'Use';

  @override
  String get crop => 'Crop';

  @override
  String get backgroundImagePdfHelp =>
      'Choose an image or PDF to use as the page background.';

  @override
  String get customColor => 'Custom page color';

  @override
  String get toolPreferences => 'Tool preferences';
}
