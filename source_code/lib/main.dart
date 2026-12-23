import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/db_helper.dart';
import 'package:netassist_application/pages/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DbHelper().open();
  runApp(const NetAssistApp());
}

class NetAssistApp extends StatefulWidget {
  const NetAssistApp({super.key});
  @override
  State<NetAssistApp> createState() => _NetAssistAppState();
}

class _NetAssistAppState extends State<NetAssistApp> {
  ThemeMode themeMode = ThemeMode.dark;

  void toggleTheme() {
    setState(() {
      themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  ThemeData buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(seedColor: kMainColor, brightness: Brightness.light),
      scaffoldBackgroundColor: kLightBg,
      cardColor: Colors.white,
      dividerColor: kLightBorder,
      appBarTheme: const AppBarTheme(backgroundColor: kMainColor, foregroundColor: Colors.white),
      cardTheme: CardThemeData(color: Colors.white, elevation: 1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kLightBorder))),
      elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: kMainColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14))),
      dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
    );
  }

  ThemeData buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(primary: kDarkBlue, secondary: kAccentColor, surface: kDarkCard),
      scaffoldBackgroundColor: kDarkBg,
      cardColor: kDarkCard,
      dividerColor: kDarkBorder,
      appBarTheme: const AppBarTheme(backgroundColor: kDarkCard, foregroundColor: Color(0xFFE6EDF3), elevation: 0),
      cardTheme: CardThemeData(color: kDarkCard, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kDarkBorder))),
      elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: kDarkButton, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: kDarkBlue, side: const BorderSide(color: kDarkBorder))),
      dialogTheme: DialogThemeData(backgroundColor: kDarkCard, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kDarkBorder))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NetAssist',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: themeMode,
      home: LoginScreen(onToggleTheme: toggleTheme),
    );
  }
}
