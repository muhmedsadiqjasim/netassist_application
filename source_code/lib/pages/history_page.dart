import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/db_helper.dart';
import 'package:netassist_application/models.dart';
import 'package:netassist_application/widgets/reusable.dart';

// Saved troubleshooting sessions backed by SQLite with live search.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final DbHelper db = DbHelper();
  List<ChatItem> items = [];
  String search = '';

  @override
  void initState() { super.initState(); loadHistory(); }

  Future<void> loadHistory() async {
    List<ChatItem> list = await db.getHistory();
    if (mounted) setState(() { items = list; });
  }

  void showItem(ChatItem item) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Saved chat  •  ${item.date}'),
          content: SizedBox(width: 650, child: SingleChildScrollView(child: ChatBubble(item: item))),
          actions: [TextButton(onPressed: () { Navigator.pop(context); }, child: const Text('Close'))],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool dark = isDarkMode(context);
    List<ChatItem> shown = [];
    for (ChatItem c in items) {
      if (c.question.toLowerCase().contains(search) || c.answer.toLowerCase().contains(search)) shown.add(c);
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Expanded(child: TextField(onChanged: (v) { setState(() { search = v.toLowerCase(); }); },
              decoration: inputBox(context, 'Search in history', Icons.search))),
          const SizedBox(width: 8),
          IconButton(icon: const Icon(Icons.refresh), tooltip: 'Reload', onPressed: loadHistory),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Text('Nothing saved yet', style: mutedStyle(context)))
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    ChatItem c = shown[index];
                    String extra = c.commands.isEmpty ? '' : '   •   used SSH commands';
                    return Card(
                      child: ListTile(
                        leading: Icon(Icons.chat_bubble_outline, color: titleColor(context)),
                        title: Text(c.question, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${c.date}$extra'),
                        onTap: () { showItem(c); },
                        trailing: IconButton(icon: Icon(Icons.delete_outline, color: statusColor('Offline', dark: dark)), onPressed: () async { await db.deleteHistory(c.id!); loadHistory(); }),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
