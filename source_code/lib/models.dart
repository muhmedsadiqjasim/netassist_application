// Data models for SQLite rows.

class Device {
  int? id;
  String name;
  String ip;
  String role;
  String username;
  String password;
  String status;

  Device({this.id, required this.name, required this.ip, this.role = '', this.username = '', this.password = '', this.status = 'Unknown'});

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'ip': ip, 'role': role, 'username': username, 'password': password, 'status': status};
  }

  factory Device.fromMap(Map<String, dynamic> m) {
    return Device(
      id: m['id'], name: m['name'] ?? '', ip: m['ip'] ?? '', role: m['role'] ?? '',
      username: m['username'] ?? '', password: m['password'] ?? '', status: m['status'] ?? 'Unknown',
    );
  }
}

class ChatItem {
  int? id;
  String question;
  String answer;
  String commands;
  String date;

  ChatItem({this.id, required this.question, this.answer = '', this.commands = '', String? date})
      : date = date ?? DateTime.now().toString().substring(0, 16);

  Map<String, dynamic> toMap() {
    return {'id': id, 'question': question, 'answer': answer, 'commands': commands, 'created_at': date};
  }

  factory ChatItem.fromMap(Map<String, dynamic> m) {
    return ChatItem(
      id: m['id'], question: m['question'] ?? '', answer: m['answer'] ?? '',
      commands: m['commands'] ?? '', date: m['created_at'],
    );
  }
}
