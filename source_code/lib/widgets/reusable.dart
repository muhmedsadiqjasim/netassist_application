import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/models.dart';

// Shared widgets used across screens.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, color: titleColor(context)), const SizedBox(width: 8), Expanded(child: Text(title, style: headingStyle(context)))]),
          const Divider(height: 20),
          child,
        ]),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withAlpha(35), borderRadius: BorderRadius.circular(20), border: Border.all(color: color)),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.item});
  final ChatItem item;

  @override
  Widget build(BuildContext context) {
    Color bubbleBg = isDarkMode(context) ? kDarkButton : kMainColor;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Align(
        alignment: Alignment.centerRight,
        child: Container(margin: const EdgeInsets.only(top: 10, left: 80), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: bubbleBg, borderRadius: BorderRadius.circular(12)), child: SelectableText(item.question, style: const TextStyle(color: Colors.white))),
      ),
      Container(
        width: double.infinity, margin: const EdgeInsets.only(top: 8, right: 80), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).dividerColor)),
        child: item.answer.isEmpty ? Text('Thinking ...', style: mutedStyle(context)) : SelectableText(item.answer),
      ),
      if (item.commands.isNotEmpty)
        Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 6, right: 80), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFF0A0E14), borderRadius: BorderRadius.circular(10), border: Border.all(color: kDarkBorder)),
          child: SelectableText(item.commands.trim(), style: kCodeStyle),
        ),
    ]);
  }
}
