import 'dart:convert';
import 'dart:io';
import 'package:dartssh2/dartssh2.dart';
import 'package:netassist_application/models.dart';
import 'package:netassist_application/services/api_service.dart';

// Cisco SSHv2 connection helper and read-only command filter.
class SshService extends ApiService {
  @override
  String get name => 'SSH';

  @override
  Future<bool> checkConnection(String target) async {
    try {
      Socket socket = await Socket.connect(target, 22, timeout: const Duration(seconds: 3));
      socket.destroy();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<String> runCommand(Device device, String command) async {
    if (device.username.isEmpty) return 'No username saved for ${device.name}';
    SSHClient? client;
    try {
      SSHSocket socket = await SSHSocket.connect(device.ip, 22, timeout: const Duration(seconds: 10));
      client = SSHClient(
        socket,
        username: device.username,
        onPasswordRequest: () { return device.password; },
        onUserInfoRequest: (request) { return List<String>.filled(request.prompts.length, device.password); },
        algorithms: const SSHAlgorithms(
          kex: [SSHKexType.x25519, SSHKexType.nistp256, SSHKexType.dhGexSha256, SSHKexType.dh14Sha256, SSHKexType.dh14Sha1, SSHKexType.dhGexSha1, SSHKexType.dh1Sha1],
          hostkey: [SSHHostkeyType.ed25519, SSHHostkeyType.rsaSha512, SSHHostkeyType.rsaSha256, SSHHostkeyType.ecdsa256, SSHHostkeyType.rsaSha1],
          cipher: [SSHCipherType.aes256gcm, SSHCipherType.aes128gcm, SSHCipherType.aes256ctr, SSHCipherType.aes128ctr, SSHCipherType.aes256cbc, SSHCipherType.aes192cbc, SSHCipherType.aes128cbc],
          mac: [SSHMacType.hmacSha256, SSHMacType.hmacSha512, SSHMacType.hmacSha1],
        ),
      );
      List<int> bytes = await client.run(command);
      String output = utf8.decode(bytes, allowMalformed: true).trim();
      return output.isEmpty ? '(no output)' : output;
    } catch (e) {
      return 'SSH error: $e';
    } finally {
      if (client != null) client.close();
    }
  }
}

class PolicyResult {
  final bool allowed;
  final String reason;
  PolicyResult(this.allowed, this.reason);
}

class CommandPolicy {
  final List<String> _allowed;
  final List<String> _blocked;

  CommandPolicy(this._allowed, this._blocked);

  List<String> get allowedPrefixes { return List<String>.from(_allowed); }
  List<String> get blockedKeywords { return List<String>.from(_blocked); }

  factory CommandPolicy.fromRules(List<Map<String, dynamic>> rules) {
    List<String> allowedList = [];
    List<String> blockedList = [];
    for (Map<String, dynamic> r in rules) {
      if (r['type'] == 'allowed') { allowedList.add(r['rule']); } else { blockedList.add(r['rule']); }
    }
    return CommandPolicy(allowedList, blockedList);
  }

  PolicyResult check(String command) {
    String text = command.trim().toLowerCase();
    if (text.isEmpty) return PolicyResult(false, 'Empty command');
    if (text.contains(';') || text.contains('&') || text.contains('\n')) return PolicyResult(false, 'Command chaining (; &) is not allowed');
    List<String> words = [];
    for (String w in text.replaceAll('|', ' ').split(' ')) {
      if (w.isNotEmpty) words.add(w);
    }
    for (String word in _blocked) {
      if (words.contains(word)) return PolicyResult(false, 'Blocked word "$word"');
    }
    for (String prefix in _allowed) {
      if (words.first == prefix) return PolicyResult(true, 'Starts with "$prefix"');
    }
    return PolicyResult(false, 'Not in allowed list (default deny)');
  }
}
