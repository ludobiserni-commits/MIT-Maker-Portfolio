import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'l10n/app_localizations.dart';

import 'screens/settings_screen.dart';
import 'screens/editor_screen.dart';
import 'screens/home_screen.dart';
import 'services/document_session.dart';
import 'services/note_storage.dart';

class BubbleNotesApp extends StatefulWidget {
  final String? initialFilePath;

  const BubbleNotesApp({super.key, this.initialFilePath});

  @override
  State<BubbleNotesApp> createState() => _BubbleNotesAppState();
}

class _BubbleNotesAppState extends State<BubbleNotesApp> {
  static const MethodChannel _bnoteChannel = MethodChannel(
    'bubblenotes/open_bnote',
  );
  late final DocumentSession _session;

  @override
  void initState() {
    super.initState();
    _session = DocumentSession();
    _session.addListener(_onSessionChanged);
    _bnoteChannel.setMethodCallHandler((call) async {
      if (call.method == 'openBnote' && call.arguments is String) {
        await _openBnotePath(call.arguments as String);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initialPath = widget.initialFilePath;
      if (initialPath != null && initialPath.toLowerCase().endsWith('.bnote')) {
        await _openBnotePath(initialPath);
      }
      try {
        final path = await _bnoteChannel.invokeMethod<String>(
          'getPendingFilePath',
        );
        if (path != null && path.isNotEmpty) await _openBnotePath(path);
      } on MissingPluginException {
        // file association input is supplied by Android
      } on PlatformException {
        // se il file esterno non si legge l'app resta usabile
      }
    });
  }

  Future<void> _openBnotePath(String path) async {
    try {
      final document = await NoteStorage.importBnote(path);
      if (!mounted || document == null) return;
      await NoteStorage.salva(document);
      if (!mounted) return;
      await _session.openDocument(document);
    } catch (_) {
      // Ignore invalid or incomplete external documents.
    }
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bnoteChannel.setMethodCallHandler(null);
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Bubble Notes',
      locale: _session.appLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      themeMode: _session.appThemeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4A90D9),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4A90D9),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF1E1E1E),
      ),
      home: _session.showHome
          ? HomeScreen(session: _session)
          : EditorScreen(session: _session),
      routes: {'/settings': (_) => SettingsScreen(session: _session)},
    );
  }
}
