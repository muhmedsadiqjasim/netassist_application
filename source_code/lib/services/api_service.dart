import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:netassist_application/constant.dart';

// Network service base class and Ollama REST API client.
abstract class ApiService {
  String get name;
  Future<bool> checkConnection(String target);
}

class OllamaApi extends ApiService {
  @override
  String get name => 'Ollama';

  @override
  Future<bool> checkConnection(String target) async {
    try {
      http.Response res = await http.get(Uri.parse('$target/api/tags')).timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<List<String>> getModels() async {
    List<String> names = [];
    try {
      http.Response res = await http.get(Uri.parse('$kOllamaUrl/api/tags')).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        Map<String, dynamic> decoded = jsonDecode(res.body);
        List<dynamic> models = decoded['models'] ?? [];
        for (dynamic m in models) {
          String n = (m['name'] ?? '').toString();
          if (n.isNotEmpty) names.add(n);
        }
      }
    } catch (e) {
      print('Ollama error: $e');
    }
    return names;
  }

  Future<String> getFirstModel() async {
    List<String> list = await getModels();
    return list.isEmpty ? '' : list.first;
  }

  Future<String> chat(String model, List<Map<String, String>> messages) async {
    http.Response res = await http.post(
      Uri.parse('$kOllamaUrl/api/chat'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'model': model,
        'stream': false,
        'options': {'temperature': 0.1},
        'messages': messages,
      }),
    ).timeout(const Duration(minutes: 3));
    if (res.statusCode != 200) throw Exception('Ollama returned ${res.statusCode}');
    Map<String, dynamic> data = jsonDecode(utf8.decode(res.bodyBytes));
    String reply = data['message']['content'];
    if (reply.contains('</think>')) reply = reply.substring(reply.indexOf('</think>') + 8);
    return reply.trim();
  }
}
