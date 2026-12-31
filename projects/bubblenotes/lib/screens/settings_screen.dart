import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/app_localizations_it.dart';
import '../services/document_session.dart';

class SettingsScreen extends StatelessWidget {
  final DocumentSession session;

  const SettingsScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizationsIt();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) => ListView(
          children: [
            ListTile(
              title: Text(l10n.language),
              subtitle: Text(l10n.languageDescription),
              trailing: DropdownButton<String>(
                value: session.appLocale?.languageCode ?? 'system',
                items: [
                  DropdownMenuItem(
                    value: 'system',
                    child: Text(l10n.systemLanguage),
                  ),
                  DropdownMenuItem(value: 'it', child: Text(l10n.italian)),
                  DropdownMenuItem(value: 'en', child: Text(l10n.english)),
                ],
                onChanged: (value) => session.setAppLocale(
                  value == null || value == 'system' ? null : Locale(value),
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(l10n.appTheme, style: const TextStyle(fontSize: 16)),
                  SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode),
                        label: Text(l10n.light),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode),
                        label: Text(l10n.dark),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.settings_system_daydream),
                        label: Text(l10n.automatic),
                      ),
                    ],
                    selected: {session.appThemeMode},
                    onSelectionChanged: (selection) {
                      session.setThemeMode(selection.first);
                    },
                  ),
                ],
              ),
            ),
            const Divider(),
            SwitchListTile.adaptive(
              title: Text(l10n.multiTouchUndo),
              subtitle: Text(l10n.multiTouchUndoDescription),
              value: session.gesturesEnabled,
              onChanged: session.setGesturesEnabled,
            ),
          ],
        ),
      ),
    );
  }
}
