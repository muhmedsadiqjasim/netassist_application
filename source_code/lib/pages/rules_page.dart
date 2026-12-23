import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/db_helper.dart';
import 'package:netassist_application/services/ssh_service.dart';
import 'package:netassist_application/widgets/reusable.dart';

// Read-only Cisco command rules (SQLite) and live rule tester.
class RulesPage extends StatefulWidget {
  const RulesPage({super.key});
  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  final DbHelper db = DbHelper();
  final TextEditingController ruleController = TextEditingController();
  final TextEditingController testController = TextEditingController(text: 'show ip interface brief');
  List<Map<String, dynamic>> rules = [];
  String newType = 'blocked';
  PolicyResult? testResult;

  @override
  void initState() { super.initState(); loadRules(); }
  @override
  void dispose() { ruleController.dispose(); testController.dispose(); super.dispose(); }

  Future<void> loadRules() async {
    List<Map<String, dynamic>> rows = await db.getRules();
    if (!mounted) return;
    rules = rows;
    testCommand();
  }

  void testCommand() { setState(() { testResult = CommandPolicy.fromRules(rules).check(testController.text); }); }

  Future<void> addRule() async {
    if (ruleController.text.trim().isEmpty) return;
    await db.addRule(newType, ruleController.text);
    ruleController.clear();
    loadRules();
  }

  Widget buildRuleChips(String type, Color color) {
    List<Widget> chips = [];
    for (Map<String, dynamic> r in rules) {
      if (r['type'] == type) chips.add(Chip(label: Text(r['rule']), backgroundColor: color.withAlpha(30), side: BorderSide(color: color), onDeleted: () async { await db.deleteRule(r['id']); loadRules(); }));
    }
    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }

  @override
  Widget build(BuildContext context) {
    bool dark = isDarkMode(context);
    Color allowColor = statusColor('Online', dark: dark);
    Color denyColor = statusColor('Offline', dark: dark);
    bool allowed = testResult?.allowed ?? false;
    Color boxColor = allowed ? allowColor : denyColor;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: ListView(children: [
            SectionCard(title: 'Allowed (command must start with)', icon: Icons.check_circle, child: buildRuleChips('allowed', allowColor)),
            SectionCard(title: 'Blocked words', icon: Icons.block, child: buildRuleChips('blocked', denyColor)),
            SectionCard(
              title: 'Add a rule',
              icon: Icons.add_moderator,
              child: Row(children: [
                DropdownButton<String>(
                  value: newType, dropdownColor: Theme.of(context).cardColor,
                  items: const [DropdownMenuItem(value: 'allowed', child: Text('Allowed')), DropdownMenuItem(value: 'blocked', child: Text('Blocked'))],
                  onChanged: (v) { if (v != null) setState(() { newType = v; }); },
                ),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: ruleController, onSubmitted: (v) { addRule(); }, decoration: inputBox(context, 'Word, e.g. reload', Icons.edit))),
                const SizedBox(width: 10),
                ElevatedButton(onPressed: addRule, child: const Text('Add')),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 16),
        SizedBox(
          width: 360,
          child: SectionCard(
            title: 'Test a command',
            icon: Icons.science,
            child: Column(children: [
              TextField(controller: testController, onChanged: (v) { testCommand(); }, decoration: inputBox(context, 'Cisco command', Icons.terminal)),
              const SizedBox(height: 14),
              Container(
                width: double.infinity, padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: boxColor.withAlpha(30), borderRadius: BorderRadius.circular(10), border: Border.all(color: boxColor)),
                child: Column(children: [
                  Icon(allowed ? Icons.verified_user : Icons.gpp_bad, color: boxColor, size: 40),
                  Text(allowed ? 'ALLOWED' : 'DENIED', style: TextStyle(color: boxColor, fontSize: 20, fontWeight: FontWeight.bold)),
                  Text(testResult?.reason ?? '', textAlign: TextAlign.center),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
