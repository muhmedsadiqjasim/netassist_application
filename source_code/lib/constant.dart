import 'package:flutter/material.dart';

// App colors and static settings
const Color kMainColor = Color(0xFF073763);
const Color kAccentColor = Color(0xFF26A69A);
const Color kLightBg = Color(0xFFF2F5F9);
const Color kLightBorder = Color(0xFFDCE3EC);
const Color kDarkBg = Color(0xFF0E1117);
const Color kDarkCard = Color(0xFF161B22);
const Color kDarkInput = Color(0xFF1C232D);
const Color kDarkBorder = Color(0xFF30363D);
const Color kDarkBlue = Color(0xFF58A6FF);
const Color kDarkButton = Color(0xFF1F6FEB);

const String kOllamaUrl = 'http://localhost:11434';
const String kUserName = 'admin';
const String kPassword = 'admin123';
const int kMaxRounds = 3;

const TextStyle kCodeStyle = TextStyle(fontFamily: 'Consolas', fontFamilyFallback: ['Menlo', 'DejaVu Sans Mono', 'monospace'], fontSize: 12.5, color: Color(0xFF7EE787));

bool isDarkMode(BuildContext context) { return Theme.of(context).brightness == Brightness.dark; }
Color titleColor(BuildContext context) { return isDarkMode(context) ? kDarkBlue : kMainColor; }
TextStyle headingStyle(BuildContext context) { return TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: titleColor(context)); }
TextStyle mutedStyle(BuildContext context) { return TextStyle(fontSize: 13, color: isDarkMode(context) ? const Color(0xFF8B949E) : Colors.black54); }

InputDecoration inputBox(BuildContext context, String label, IconData icon) {
  OutlineInputBorder edge = OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Theme.of(context).dividerColor));
  return InputDecoration(
    labelText: label, prefixIcon: Icon(icon), isDense: true, filled: true,
    fillColor: isDarkMode(context) ? kDarkInput : Colors.white,
    enabledBorder: edge,
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: titleColor(context), width: 1.5)),
    border: edge,
  );
}

Color statusColor(String status, {bool dark = false}) {
  if (status == 'Online') return dark ? const Color(0xFF3FB950) : const Color(0xFF2E7D32);
  if (status == 'Offline') return dark ? const Color(0xFFF85149) : const Color(0xFFC62828);
  return dark ? const Color(0xFF8B949E) : Colors.grey;
}
