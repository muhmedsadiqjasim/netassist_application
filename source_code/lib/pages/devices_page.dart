import 'package:flutter/material.dart';
import 'package:netassist_application/constant.dart';
import 'package:netassist_application/db_helper.dart';
import 'package:netassist_application/models.dart';
import 'package:netassist_application/services/ssh_service.dart';
import 'package:netassist_application/widgets/reusable.dart';

// Router inventory stored in SQLite with TCP port-22 SSH checks.
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});
  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final DbHelper db = DbHelper();
  final SshService ssh = SshService();
  List<Device> devices = [];

  @override
  void initState() { super.initState(); loadDevices(); }

  Future<void> loadDevices() async {
    List<Device> list = await db.getDevices();
    if (mounted) setState(() { devices = list; });
  }

  Future<void> checkDevice(Device device) async {
    setState(() { device.status = 'Checking'; });
    device.status = await ssh.checkConnection(device.ip) ? 'Online' : 'Offline';
    await db.saveDevice(device);
    if (mounted) setState(() {});
  }

  Future<void> checkAllDevices() async {
    for (Device d in devices) { await checkDevice(d); }
  }

  Future<void> openForm([Device? device]) async {
    TextEditingController name = TextEditingController(text: device?.name ?? '');
    TextEditingController ip = TextEditingController(text: device?.ip ?? '');
    TextEditingController role = TextEditingController(text: device?.role ?? '');
    TextEditingController user = TextEditingController(text: device?.username ?? '');
    TextEditingController pass = TextEditingController(text: device?.password ?? '');

    bool? save = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(device == null ? 'Add device' : 'Edit device'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: inputBox(context, 'Name', Icons.label)),
              const SizedBox(height: 10),
              TextField(controller: ip, decoration: inputBox(context, 'IP address', Icons.lan)),
              const SizedBox(height: 10),
              TextField(controller: role, decoration: inputBox(context, 'Role', Icons.work_outline)),
              const SizedBox(height: 10),
              TextField(controller: user, decoration: inputBox(context, 'SSH username', Icons.person)),
              const SizedBox(height: 10),
              TextField(controller: pass, obscureText: true, decoration: inputBox(context, 'SSH password', Icons.lock)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () { Navigator.pop(context, false); }, child: const Text('Cancel')),
            ElevatedButton(onPressed: () { Navigator.pop(context, true); }, child: const Text('Save')),
          ],
        );
      },
    );

    if (save != true || name.text.trim().isEmpty || ip.text.trim().isEmpty) return;
    try {
      await db.saveDevice(Device(id: device?.id, name: name.text.trim(), ip: ip.text.trim(), role: role.text.trim(), username: user.text.trim(), password: pass.text, status: device?.status ?? 'Unknown'));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Device name already exists')));
    }
    loadDevices();
  }

  @override
  Widget build(BuildContext context) {
    bool dark = isDarkMode(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Text('Saved devices (${devices.length})', style: headingStyle(context)),
          const Spacer(),
          OutlinedButton.icon(onPressed: checkAllDevices, icon: const Icon(Icons.wifi_find), label: const Text('Check all (port 22)')),
          const SizedBox(width: 10),
          ElevatedButton.icon(onPressed: () { openForm(); }, icon: const Icon(Icons.add), label: const Text('Add device')),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            itemCount: devices.length,
            itemBuilder: (context, index) {
              Device d = devices[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: dark ? kDarkButton : kMainColor, child: const Icon(Icons.router, color: Colors.white)),
                  title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${d.ip}   •   ${d.role.isEmpty ? '-' : d.role}   •   user: ${d.username.isEmpty ? '-' : d.username}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    StatusChip(text: d.status, color: statusColor(d.status, dark: dark)),
                    IconButton(icon: const Icon(Icons.wifi_tethering), tooltip: 'Check SSH port', onPressed: () { checkDevice(d); }),
                    IconButton(icon: const Icon(Icons.edit), tooltip: 'Edit', onPressed: () { openForm(d); }),
                    IconButton(icon: Icon(Icons.delete, color: statusColor('Offline', dark: dark)), tooltip: 'Delete', onPressed: () async { await db.deleteDevice(d.id!); loadDevices(); }),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
