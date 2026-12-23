import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/db_helper.dart';
import 'package:netassist_application/models.dart';
import 'package:netassist_application/services/api_service.dart';
import 'package:netassist_application/services/ssh_service.dart';
import 'package:netassist_application/widgets/reusable.dart';

// AI troubleshooting tab: asks Ollama and runs allowed Cisco SSH commands.
class DiagnosePage extends StatefulWidget {
  const DiagnosePage({super.key});
  @override
  State<DiagnosePage> createState() => _DiagnosePageState();
}

class _DiagnosePageState extends State<DiagnosePage> with AutomaticKeepAliveClientMixin {
  final OllamaApi ollama = OllamaApi();
  final SshService ssh = SshService();
  final DbHelper db = DbHelper();
  final TextEditingController questionController = TextEditingController();
  final List<ChatItem> chat = [];
  List<String> models = [];
  String model = '';
  String status = '';
  bool busy = false;

  @override
  bool get wantKeepAlive => true;
  @override
  void initState() { super.initState(); loadModel(); }
  @override
  void dispose() { questionController.dispose(); super.dispose(); }

  Future<void> loadModel() async {
    List<String> list = await ollama.getModels();
    if (!mounted) return;
    setState(() {
      models = list;
      if (list.isEmpty) {
        model = '';
        status = 'No local model found. Run "ollama serve" and pull a model.';
      } else {
        if (!list.contains(model)) model = list.first;
        status = '';
      }
    });
  }

  String buildSystemPrompt(List<Device> devices) {
    String routers = '';
    for (Device d in devices) { routers += '- ${d.name} (${d.ip}): ${d.role}\n'; }
    return 'You are NetAssist, a Cisco network troubleshooting assistant.\n'
        'You can run real read-only Cisco IOS commands over SSH on these saved routers:\n$routers\n'
        'STRICT RULES:\n'
        '1. NEVER invent, simulate, or guess ping or router command outputs.\n'
        '2. Whenever the user asks to test, ping, check, or diagnose a router, reply ONLY with lines in this exact format:\n'
        'RUN <device name>: <command>\n'
        'Example:\nRUN ISP-R1: ping 8.8.8.8\nRUN ISP-R1: show ip interface brief\n\n'
        '3. NetAssist will execute each RUN command on the real router and send you the real output.\n'
        '4. Only AFTER receiving real command output, write your final answer (with no RUN lines).\n'
        'Only read-only commands (show, ping, traceroute, dir) are allowed.';
  }

  List<String> parseRunLines(String reply) {
    List<String> runLines = [];
    for (String raw in reply.split('\n')) {
      String line = raw.replaceAll('`', '').replaceAll('*', '').trim();
      if (line.startsWith('- ')) line = line.substring(2).trim();
      if (line.toUpperCase().startsWith('RUN ')) runLines.add(line);
    }
    return runLines;
  }

  Future<void> sendQuestion() async {
    String question = questionController.text.trim();
    if (question.isEmpty || busy) return;
    if (model.isEmpty) await loadModel();
    if (model.isEmpty) return;

    questionController.clear();
    ChatItem item = ChatItem(question: question);
    setState(() { chat.add(item); busy = true; });

    List<Device> devices = await db.getDevices();
    CommandPolicy policy = await db.loadPolicy();
    List<Map<String, String>> messages = [{'role': 'system', 'content': buildSystemPrompt(devices)}];
    for (int i = 0; i < chat.length - 1; i++) {
      messages.add({'role': 'user', 'content': chat[i].question});
      messages.add({'role': 'assistant', 'content': chat[i].answer});
    }
    messages.add({'role': 'user', 'content': question});

    bool failed = false;
    try {
      for (int round = 1; round <= kMaxRounds; round++) {
        if (mounted) setState(() { status = 'Round $round: waiting for $model ...'; });
        String reply = await ollama.chat(model, messages);
        List<String> runLines = parseRunLines(reply);
        if (runLines.isEmpty) { item.answer = reply; break; }
        messages.add({'role': 'assistant', 'content': reply});
        String outputs = '';
        for (String line in runLines) { outputs += '${await runRouterCommand(line, devices, policy, item)}\n\n'; }
        messages.add({'role': 'user', 'content': 'Real router command outputs:\n$outputs\nContinue with more RUN lines or write the final answer without RUN lines.'});
      }
      if (item.answer.isEmpty) {
        if (mounted) setState(() { status = 'Writing final answer ...'; });
        messages.add({'role': 'user', 'content': 'Write the final answer now from the real outputs above. Do not write RUN lines.'});
        item.answer = await ollama.chat(model, messages);
      }
    } catch (e) {
      failed = true;
      item.answer = 'Error: $e\nMake sure Ollama is running (ollama serve).';
    }
    if (!failed) await db.addHistory(item);
    if (mounted) setState(() { busy = false; status = ''; });
  }

  Future<String> runRouterCommand(String line, List<Device> devices, CommandPolicy policy, ChatItem item) async {
    String rest = line.substring(4);
    int colon = rest.indexOf(':');
    if (colon < 1) return '$line\nREJECTED: wrong format';
    String name = rest.substring(0, colon).trim();
    String command = rest.substring(colon + 1).trim();

    Device? device;
    for (Device d in devices) { if (d.name.toLowerCase() == name.toLowerCase()) device = d; }
    PolicyResult check = policy.check(command);
    if (device == null || !check.allowed) {
      String why = device == null ? 'unknown device' : check.reason;
      item.commands += 'BLOCKED  $name# $command  ($why)\n';
      return '$name# $command\nREJECTED: $why';
    }
    if (mounted) setState(() { status = 'Running "$command" on $name ...'; });
    String output = await ssh.runCommand(device, command);
    item.commands += 'RAN  $name# $command\n$output\n\n';
    if (output.length > 3000) output = '${output.substring(0, 3000)}\n...(cut)';
    return '$name# $command\n$output';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    List<DropdownMenuItem<String>> modelItems = [];
    for (String m in models) { modelItems.add(DropdownMenuItem(value: m, child: Text(m))); }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Icon(Icons.smart_toy, color: titleColor(context)),
          const SizedBox(width: 8),
          Text('Model:', style: headingStyle(context)),
          const SizedBox(width: 8),
          if (models.isEmpty)
            Text('No model', style: mutedStyle(context))
          else
            DropdownButton<String>(
              value: model,
              dropdownColor: Theme.of(context).cardColor,
              items: modelItems,
              onChanged: busy ? null : (v) { if (v != null) setState(() { model = v; }); },
            ),
          IconButton(icon: const Icon(Icons.refresh, size: 20), tooltip: 'Reload models', onPressed: busy ? null : loadModel),
          const Spacer(),
          TextButton.icon(onPressed: busy ? null : () { setState(() { chat.clear(); }); }, icon: const Icon(Icons.add_comment), label: const Text('New chat')),
        ]),
        Expanded(
          child: chat.isEmpty
              ? Center(child: Text('Describe a network problem, e.g.\n"Why can ISP-R1 not reach the internet?"', textAlign: TextAlign.center, style: mutedStyle(context)))
              : ListView.builder(itemCount: chat.length, itemBuilder: (context, i) { return ChatBubble(item: chat[i]); }),
        ),
        if (status.isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [if (busy) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 10), Expanded(child: Text(status, style: mutedStyle(context)))])),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: questionController, onSubmitted: (v) { sendQuestion(); }, decoration: inputBox(context, 'Describe the problem', Icons.chat))),
          const SizedBox(width: 10),
          ElevatedButton.icon(onPressed: busy ? null : sendQuestion, icon: const Icon(Icons.send), label: const Text('Send')),
        ]),
      ]),
    );
  }
}
