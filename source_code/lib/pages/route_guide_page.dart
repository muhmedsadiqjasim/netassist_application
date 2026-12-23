import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/widgets/reusable.dart';

// Converts a dotted mask like 255.255.255.0 into CIDR prefix length (24).
int maskToPrefix(String mask) {
  List<String> parts = mask.trim().split('.');
  if (parts.length != 4) return 24;
  int bits = 0;
  for (String part in parts) {
    int? num = int.tryParse(part);
    if (num == null || num < 0 || num > 255) return 24;
    int value = num;
    while (value > 0) {
      bits += value & 1;
      value >>= 1;
    }
  }
  return bits;
}

// Builds static route commands for Windows, Linux, and macOS.
Map<String, String> buildRouteCommands(String os, String subnet, String mask, String gateway) {
  String net = subnet.trim().isEmpty ? '10.255.255.0' : subnet.trim();
  String m = mask.trim().isEmpty ? '255.255.255.0' : mask.trim();
  String gw = gateway.trim().isEmpty ? '10.20.30.102' : gateway.trim();
  int prefix = maskToPrefix(m);

  if (os == 'Linux') {
    return {
      'note': 'Run in Linux terminal (use sudo for add/delete):',
      'view': 'ip route show',
      'add': 'sudo ip route add $net/$prefix via $gw',
      'extraLabel': 'Alternative (net-tools)',
      'extra': 'sudo route add -net $net netmask $m gw $gw',
      'delete': 'sudo ip route del $net/$prefix',
    };
  }
  if (os == 'macOS') {
    return {
      'note': 'Run in macOS Terminal (use sudo for add/delete):',
      'view': 'netstat -rn',
      'add': 'sudo route -n add -net $net/$prefix $gw',
      'extraLabel': 'Single router host route',
      'extra': 'sudo route -n add -host 10.255.255.1 $gw',
      'delete': 'sudo route -n delete -net $net/$prefix',
    };
  }
  return {
    'note': 'Run in Windows CMD or PowerShell as Administrator:',
    'view': 'route print',
    'add': 'route add $net mask $m $gw',
    'extraLabel': 'Add persistent route (-p survives reboot)',
    'extra': 'route -p add $net mask $m $gw',
    'delete': 'route delete $net',
  };
}

// Interactive routing guide teaching route print / add / delete for NetAssist.
class RouteGuidePage extends StatefulWidget {
  const RouteGuidePage({super.key});
  @override
  State<RouteGuidePage> createState() => _RouteGuidePageState();
}

class _RouteGuidePageState extends State<RouteGuidePage> {
  final TextEditingController subnetController = TextEditingController(text: '10.255.255.0');
  final TextEditingController maskController = TextEditingController(text: '255.255.255.0');
  final TextEditingController gatewayController = TextEditingController(text: '10.20.30.102');
  late String selectedOs;
  String tableOutput = '';
  bool running = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isLinux) {
      selectedOs = 'Linux';
    } else if (Platform.isMacOS) {
      selectedOs = 'macOS';
    } else {
      selectedOs = 'Windows';
    }
  }

  @override
  void dispose() {
    subnetController.dispose();
    maskController.dispose();
    gatewayController.dispose();
    super.dispose();
  }

  Future<void> runRoutePrint() async {
    setState(() { running = true; });
    try {
      ProcessResult res;
      if (Platform.isWindows) {
        res = await Process.run('route', ['print', '-4']);
      } else if (Platform.isMacOS) {
        res = await Process.run('netstat', ['-rn', '-f', 'inet']);
      } else {
        res = await Process.run('ip', ['route', 'show']);
      }
      String text = res.stdout.toString().trim();
      if (text.isEmpty) text = res.stderr.toString().trim();
      if (text.length > 3500) text = '${text.substring(0, 3500)}\n...(output trimmed)';
      if (mounted) setState(() { tableOutput = text; });
    } catch (e) {
      if (mounted) setState(() { tableOutput = 'Could not run command: $e'; });
    }
    if (mounted) setState(() { running = false; });
  }

  void copyCommand(String cmd) {
    Clipboard.setData(ClipboardData(text: cmd));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied: $cmd'), duration: const Duration(seconds: 2)));
  }

  Widget buildCommandRow(String label, String cmd) {
    bool dark = isDarkMode(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF0A0E14) : const Color(0xFFF4F6F8),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(children: [
            Expanded(child: SelectableText(cmd, style: dark ? kCodeStyle : kCodeStyle.copyWith(color: kMainColor))),
            IconButton(icon: const Icon(Icons.copy, size: 18), tooltip: 'Copy command', onPressed: () { copyCommand(cmd); }),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    Map<String, String> cmds = buildRouteCommands(selectedOs, subnetController.text, maskController.text, gatewayController.text);
    List<Widget> osChips = [const Text('Operating System:  ', style: TextStyle(fontWeight: FontWeight.bold))];
    for (String os in ['Windows', 'Linux', 'macOS']) {
      osChips.add(Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(os), selected: selectedOs == os, onSelected: (v) { if (v) setState(() { selectedOs = os; }); }),
      ));
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: ListView(children: [
            SectionCard(
              title: 'Why static routes are needed for NetAssist',
              icon: Icons.alt_route,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  'Your laptop connects to VMware NAT (10.20.30.0/24), while the Cisco lab routers use management loopbacks in 10.255.255.0/24 '
                  '(HQ-R1 .1, HQ-DSW1 .2, ISP-R1 .3) behind ISP-R1 (10.20.30.102). Add a static route so NetAssist can reach SSH port 22.',
                  style: mutedStyle(context),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: TextField(controller: subnetController, onChanged: (v) { setState(() {}); }, decoration: inputBox(context, 'Target subnet', Icons.lan))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: maskController, onChanged: (v) { setState(() {}); }, decoration: inputBox(context, 'Subnet mask', Icons.grid_view))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: gatewayController, onChanged: (v) { setState(() {}); }, decoration: inputBox(context, 'Gateway (ISP-R1)', Icons.router))),
                ]),
                const SizedBox(height: 12),
                Row(children: osChips),
              ]),
            ),
            SectionCard(
              title: '$selectedOs routing commands',
              icon: Icons.terminal,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cmds['note'] ?? '', style: mutedStyle(context)),
                const SizedBox(height: 10),
                buildCommandRow('1. Check current routing table (route print)', cmds['view'] ?? ''),
                buildCommandRow('2. Add route to reach lab routers', cmds['add'] ?? ''),
                buildCommandRow('3. ${cmds['extraLabel']}', cmds['extra'] ?? ''),
                buildCommandRow('4. Delete the route after finishing the lab', cmds['delete'] ?? ''),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 16),
        SizedBox(
          width: 400,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.monitor_heart, color: titleColor(context)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Live route table', style: headingStyle(context))),
                  ElevatedButton.icon(onPressed: running ? null : runRoutePrint, icon: const Icon(Icons.play_arrow, size: 18), label: const Text('Run')),
                ]),
                const SizedBox(height: 6),
                Text('Read-only check on this PC. Adding/deleting routes requires Admin (Windows) or sudo (Linux/macOS).', style: mutedStyle(context)),
                const Divider(height: 18),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0E14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: kDarkBorder),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        tableOutput.isEmpty ? 'Click "Run" to inspect your active OS routing table (route print / ip route / netstat -rn).' : tableOutput,
                        style: kCodeStyle.copyWith(fontSize: 11.5),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
