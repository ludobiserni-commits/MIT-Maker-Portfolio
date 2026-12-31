import 'package:material_ui/material_ui.dart';
import 'app.dart';

void main(List<String> args) =>
    runApp(BubbleNotesApp(initialFilePath: args.isEmpty ? null : args.first));
