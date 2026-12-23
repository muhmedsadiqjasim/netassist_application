import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/pages/devices_page.dart';
import 'package:netassist_application/pages/diagnose_page.dart';
import 'package:netassist_application/pages/history_page.dart';
import 'package:netassist_application/pages/login_screen.dart';
import 'package:netassist_application/pages/route_guide_page.dart';
import 'package:netassist_application/pages/rules_page.dart';
import 'package:netassist_application/services/api_service.dart';
import 'package:netassist_application/widgets/reusable.dart';

// Main 5-tab layout with Ollama status badge and theme toggle.
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onToggleTheme});
  final VoidCallback? onToggleTheme;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final OllamaApi ollama = OllamaApi();
  bool ollamaOnline = false;

  @override
  void initState() { super.initState(); checkServices(); }

  Future<bool> testService(ApiService service, String target) async { return service.checkConnection(target); }

  Future<void> checkServices() async {
    bool ollamaResult = await testService(ollama, kOllamaUrl);
    if (!mounted) return;
    setState(() { ollamaOnline = ollamaResult; });
  }

  void logout() {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) { return LoginScreen(onToggleTheme: widget.onToggleTheme); }));
  }

  @override
  Widget build(BuildContext context) {
    bool dark = isDarkMode(context);
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [Image.asset('icons/netassist_logo_light.png', height: 30, cacheHeight: 60), const SizedBox(width: 10), const Text('NetAssist')]),
          actions: [
            StatusChip(text: ollamaOnline ? 'Ollama online' : 'Ollama offline', color: ollamaOnline ? const Color(0xFF3FB950) : const Color(0xFFD29922)),
            const SizedBox(width: 4),
            IconButton(icon: Icon(dark ? Icons.light_mode : Icons.dark_mode), tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode', onPressed: widget.onToggleTheme),
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Check Ollama', onPressed: checkServices),
            IconButton(icon: const Icon(Icons.logout), tooltip: 'Logout', onPressed: logout),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: dark ? const Color(0xFF8B949E) : Colors.white70,
            indicatorColor: kAccentColor,
            tabs: const [
              Tab(icon: Icon(Icons.smart_toy), text: 'Diagnose'),
              Tab(icon: Icon(Icons.alt_route), text: 'Tools'),
              Tab(icon: Icon(Icons.router), text: 'Devices'),
              Tab(icon: Icon(Icons.rule), text: 'Rules'),
              Tab(icon: Icon(Icons.history), text: 'History'),
            ],
          ),
        ),
        body: const TabBarView(children: [DiagnosePage(), RouteGuidePage(), DevicesPage(), RulesPage(), HistoryPage()]),
      ),
    );
  }
}
