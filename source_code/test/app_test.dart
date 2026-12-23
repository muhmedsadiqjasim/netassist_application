import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netassist_application/db_helper.dart';
import 'package:netassist_application/main.dart';
import 'package:netassist_application/models.dart';
import 'package:netassist_application/pages/route_guide_page.dart';
import 'package:netassist_application/services/ssh_service.dart';

void main() {
  CommandPolicy policy = CommandPolicy(['show', 'ping'], ['reload', 'configure', 'redirect']);

  test('safe commands are allowed', () {
    expect(policy.check('show ip interface brief').allowed, true);
    expect(policy.check('ping 8.8.8.8').allowed, true);
  });

  test('dangerous commands are denied', () {
    expect(policy.check('reload').allowed, false);
    expect(policy.check('show version; reload').allowed, false);
    expect(policy.check('show run | redirect tftp://x').allowed, false);
    expect(policy.check('enable').allowed, false);
  });

  test('sqlite crud works for devices, rules, and history', () async {
    DbHelper db = DbHelper();
    await DbHelper.close();
    await db.open(inMemory: true);

    expect((await db.getDevices()).length, 1);
    Device r2 = Device(name: 'Branch-R2', ip: '192.168.10.1', role: 'Branch');
    await db.saveDevice(r2);
    expect((await db.getDevices()).length, 2);

    await db.addRule('blocked', 'format');
    CommandPolicy loadedPolicy = await db.loadPolicy();
    expect(loadedPolicy.check('format flash:').allowed, false);
    expect(loadedPolicy.check('show version').allowed, true);

    await db.addHistory(ChatItem(question: 'Why BGP down?', answer: 'Check neighbor IP.'));
    expect((await db.getHistory()).first.question, 'Why BGP down?');

    await db.deleteDevice(r2.id!);
    expect((await db.getDevices()).length, 1);
    await DbHelper.close();
  });

  testWidgets('app starts in dark mode and toggles to light mode', (WidgetTester tester) async {
    await tester.pumpWidget(const NetAssistApp());

    MaterialApp appDark = tester.widget(find.byType(MaterialApp));
    expect(appDark.themeMode, ThemeMode.dark);
    expect(find.text('Light mode'), findsOneWidget);

    await tester.tap(find.text('Light mode'));
    await tester.pumpAndSettle();

    MaterialApp appLight = tester.widget(find.byType(MaterialApp));
    expect(appLight.themeMode, ThemeMode.light);
    expect(find.text('Dark mode'), findsOneWidget);
  });

  test('route guide generates Windows, Linux, and macOS commands', () {
    expect(maskToPrefix('255.255.255.0'), 24);
    expect(maskToPrefix('255.255.0.0'), 16);

    Map<String, String> win = buildRouteCommands('Windows', '10.255.255.0', '255.255.255.0', '10.20.30.102');
    expect(win['view'], 'route print');
    expect(win['add'], 'route add 10.255.255.0 mask 255.255.255.0 10.20.30.102');
    expect(win['delete'], 'route delete 10.255.255.0');

    Map<String, String> linux = buildRouteCommands('Linux', '10.255.255.0', '255.255.255.0', '10.20.30.102');
    expect(linux['view'], 'ip route show');
    expect(linux['add'], 'sudo ip route add 10.255.255.0/24 via 10.20.30.102');
    expect(linux['delete'], 'sudo ip route del 10.255.255.0/24');

    Map<String, String> mac = buildRouteCommands('macOS', '10.255.255.0', '255.255.255.0', '10.20.30.102');
    expect(mac['view'], 'netstat -rn');
    expect(mac['add'], 'sudo route -n add -net 10.255.255.0/24 10.20.30.102');
    expect(mac['delete'], 'sudo route -n delete -net 10.255.255.0/24');
  });
}
