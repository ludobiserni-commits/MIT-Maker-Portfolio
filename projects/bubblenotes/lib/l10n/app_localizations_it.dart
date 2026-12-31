// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get settingsTitle => 'Impostazioni';

  @override
  String get language => 'Lingua';

  @override
  String get languageDescription => 'Scegli la lingua usata dall\'app.';

  @override
  String get systemLanguage => 'Sistema';

  @override
  String get italian => 'Italiano';

  @override
  String get english => 'English';

  @override
  String get appTheme => 'Tema applicazione';

  @override
  String get light => 'Chiaro';

  @override
  String get dark => 'Scuro';

  @override
  String get automatic => 'Automatico';

  @override
  String get toolOrder => 'Ordine strumenti nelle liste';

  @override
  String get toolOrderAlphabeticalDescription =>
      'Ordina gli strumenti in ogni lista in ordine alfabetico.';

  @override
  String get toolOrderCustomDescription =>
      'Trascina il puntino per riordinare gli strumenti o spostarli tra le liste.';

  @override
  String get toolOrderRecentDescription =>
      'Mostra prima gli strumenti usati di recente.';

  @override
  String get alphabetical => 'Alfabetico';

  @override
  String get custom => 'Personalizzato';

  @override
  String get lastUsed => 'Usati di recente';

  @override
  String get resetToolLists => 'Ripristina liste predefinite';

  @override
  String get toolListsRestored =>
      'Liste strumenti ripristinate ai valori predefiniti.';

  @override
  String get multiTouchUndo => 'Annulla e ripeti con tocchi multipli';

  @override
  String get multiTouchUndoDescription =>
      'Tocco con 2 dita = annulla; con 3 dita = ripeti';

  @override
  String get recognizeShapes => 'Riconosci le forme mentre scrivi';

  @override
  String get recognizeShapesDescription =>
      'Trasforma i tratti lunghi in forme modificabili';

  @override
  String get filledShapes => 'Forme piene predefinite';

  @override
  String get filledShapesDescription => 'Se attivo, le nuove forme sono piene';

  @override
  String get googleDrive => 'Google Drive';

  @override
  String get driveQuotaWarning =>
      'Attenzione: spazio Drive pieno o quota superata';

  @override
  String get noAccountConnected => 'Nessun account collegato';

  @override
  String get signIn => 'Accedi';

  @override
  String get signOut => 'Esci';

  @override
  String get saveToDrive => 'Salva su Drive';

  @override
  String get restoreFromDrive => 'Ripristina da Drive';

  @override
  String get homeTitle => 'Bubble Notes';

  @override
  String get appSettings => 'Impostazioni app';

  @override
  String get appThemeTooltip => 'Tema app';

  @override
  String get newDocument => 'Nuovo documento';

  @override
  String get importBnote => 'Importa .bnote';

  @override
  String get allFolders => 'Tutte';

  @override
  String get emptyLibraryTitle => 'La libreria è vuota';

  @override
  String get emptyLibraryDescription => 'Crea la tua prima nota per iniziare.';

  @override
  String get createFirstNote => 'Crea la tua prima nota';

  @override
  String get deleteDocuments => 'Elimina documenti';

  @override
  String deleteCountConfirmation(int count) {
    return 'Eliminare $count documenti? L\'azione non è reversibile.';
  }

  @override
  String get cancel => 'Annulla';

  @override
  String get delete => 'Elimina';

  @override
  String get save => 'Salva';

  @override
  String get create => 'Crea';

  @override
  String get rename => 'Rinomina';

  @override
  String get folder => 'Cartella';

  @override
  String get changeCover => 'Cambia cover';

  @override
  String get sharePdf => 'Condividi PDF';

  @override
  String get exportPptx => 'Esporta PPTX';

  @override
  String get shareBnote => 'Condividi .bnote';

  @override
  String get savePdfToFile => 'Salva PDF su file';

  @override
  String get saveBnoteToFile => 'Salva .bnote su file';

  @override
  String get saveBnoteToDrive => 'Salva .bnote su Google Drive';

  @override
  String get moveToFolder => 'Sposta in cartella';

  @override
  String selectedCount(int count) {
    return '$count selezionati';
  }

  @override
  String get renameDocument => 'Rinomina documento';

  @override
  String deleteDocumentConfirmation(String title) {
    return 'Eliminare \"$title\"? L\'azione non è reversibile.';
  }

  @override
  String get pdfPageOrder => 'Ordine pagine PDF';

  @override
  String pageNumber(int number) {
    return 'Pagina $number';
  }

  @override
  String get export => 'Esporta';

  @override
  String get open => 'Apri';

  @override
  String get download => 'Scarica';

  @override
  String device(int count) {
    return 'Dispositivo ($count)';
  }

  @override
  String googleDriveCount(int count) {
    return 'Google Drive ($count)';
  }

  @override
  String get newDocumentTitle => 'Nuovo documento';

  @override
  String get title => 'Titolo';

  @override
  String get myNotes => 'Le mie note';

  @override
  String get cover => 'Cover';

  @override
  String get addCover => 'Aggiungi cover';

  @override
  String get documentBackgroundColor => 'Colore sfondo documento';

  @override
  String get background => 'Sfondo';

  @override
  String get white => 'Bianco';

  @override
  String get grid => 'Quadretti';

  @override
  String get lines => 'Righe';

  @override
  String get dots => 'Puntini';

  @override
  String get selectedImage => 'Immagine selezionata';

  @override
  String get selectedPdf => 'PDF selezionato';

  @override
  String get imagePdf => 'Immagine/PDF';

  @override
  String get paperSize => 'Formato foglio';

  @override
  String get unlimited => 'Illimitato';

  @override
  String get portrait => 'Verticale';

  @override
  String get landscape => 'Orizzontale';

  @override
  String get infiniteCanvasDescription =>
      'Canvas infinito con griglia continua per mappe e appunti liberi.';

  @override
  String paperDescription(String format, String dimensions, String points) {
    return 'Foglio $format ($dimensions · $points pt)';
  }

  @override
  String get cropCover => 'Ritaglia cover';

  @override
  String get useCrop => 'Usa ritaglio';

  @override
  String get skip => 'Salta';

  @override
  String zoomValue(String value) {
    return 'Zoom $value';
  }

  @override
  String coordinateValue(String axis, String value) {
    return '$axis $value';
  }

  @override
  String get emptyDocumentList => 'Nessun documento';

  @override
  String get emptyDocumentHint => 'Crea il tuo primo foglio di note';

  @override
  String get driveFilesTitle =>
      'File .bnote su Google Drive (cartella Bubble Notes)';

  @override
  String get refreshDrive => 'Aggiorna da Drive';

  @override
  String get noDriveFiles => 'Nessun file .bnote trovato su Google Drive.';

  @override
  String get selectedImageBackground => 'Immagine selezionata';

  @override
  String get selectedPdfBackground => 'PDF selezionato';

  @override
  String get cropBackground => 'Ritaglia sfondo';

  @override
  String get cropCoverTitle => 'Ritaglia cover';

  @override
  String get use => 'Usa';

  @override
  String get crop => 'Usa ritaglio';

  @override
  String get backgroundImagePdfHelp =>
      'Scegli un\'immagine o un PDF da usare come sfondo del foglio.';

  @override
  String get customColor => 'Colore pagina personalizzato';

  @override
  String get toolPreferences => 'Preferenze strumenti';
}
