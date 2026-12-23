import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/pages/home_page.dart';

// Login screen with demo account and theme switch.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.onToggleTheme});
  final VoidCallback? onToggleTheme;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController userController = TextEditingController();
  final TextEditingController passController = TextEditingController();
  bool hidePassword = true;
  String error = '';

  @override
  void dispose() { userController.dispose(); passController.dispose(); super.dispose(); }

  void login() {
    if (userController.text.trim() == kUserName && passController.text == kPassword) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) { return HomePage(onToggleTheme: widget.onToggleTheme); }));
    } else {
      setState(() { error = 'Wrong username or password'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    bool dark = isDarkMode(context);
    String logo = dark ? 'icons/netassist_logo_light.png' : 'icons/netassist_logo_dark.png';
    return Scaffold(
      body: Stack(children: [
        Center(
          child: SingleChildScrollView(
            child: Card(
              child: Container(
                width: 380,
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset(logo, height: 90, cacheHeight: 180),
                  const SizedBox(height: 10),
                  Text('NetAssist', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: titleColor(context))),
                  Text('Network troubleshooting assistant', style: mutedStyle(context)),
                  const SizedBox(height: 22),
                  TextField(controller: userController, decoration: inputBox(context, 'Username', Icons.person)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passController,
                    obscureText: hidePassword,
                    onSubmitted: (v) { login(); },
                    decoration: inputBox(context, 'Password', Icons.lock).copyWith(
                      suffixIcon: IconButton(icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off), onPressed: () { setState(() { hidePassword = !hidePassword; }); }),
                    ),
                  ),
                  if (error.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 10), child: Text(error, style: TextStyle(color: statusColor('Offline', dark: dark)))),
                  const SizedBox(height: 18),
                  SizedBox(width: double.infinity, height: 45, child: ElevatedButton(onPressed: login, child: const Text('Login'))),
                  const SizedBox(height: 10),
                  Text('Demo account: admin / admin123', style: mutedStyle(context)),
                ]),
              ),
            ),
          ),
        ),
        Positioned(
          top: 16, right: 16,
          child: OutlinedButton.icon(onPressed: widget.onToggleTheme, icon: Icon(dark ? Icons.light_mode : Icons.dark_mode, size: 18), label: Text(dark ? 'Light mode' : 'Dark mode')),
        ),
      ]),
    );
  }
}
