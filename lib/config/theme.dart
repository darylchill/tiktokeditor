import 'package:material_ui/material_ui.dart';

/// 20261225 - The icon the browser also uses. Drawn in web/icons/icon.svg.
const appIcon = 'web/icons/Icon-192.png';

const accent = Color(0xFF21D4C8);
const panelColor = Color(0xFF1B1B1F);
const barColor = Color(0xFF151518);
const lineColor = Color(0xFF303038);
const faint = Color(0xFF9A9AA5);
const danger = Color(0xFFFF6B78);

/// 20261224 - The dark look shared by the whole app.
final editorTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
    primary: accent,
    onPrimary: Colors.black,
    surface: panelColor,
  ),
  scaffoldBackgroundColor: const Color(0xFF0E0E11),
  visualDensity: VisualDensity.compact,
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: Color(0xFF26262C),
    border: OutlineInputBorder(borderSide: BorderSide.none),
    isDense: true,
  ),
);
