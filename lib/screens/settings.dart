import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../notifications.dart';
import '../store.dart';
import '../ui.dart';
import '../updates.dart';
import 'update.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _say(BuildContext context, String text) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _pickTime(BuildContext context) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: store.hour, minute: store.minute),
    );
    if (t != null) await store.setReminderSettings(h: t.hour, m: t.minute);
  }

  Future<void> _toggleLock(BuildContext context, bool on) async {
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: on ? 'Turn on app lock' : 'Turn off app lock',
      );
      if (ok) await store.setAppLock(on);
    } catch (_) {
      if (context.mounted)
        _say(context, 'Set a screen lock on your phone first.');
    }
  }

  Future<void> _checkUpdate(BuildContext context) async {
    try {
      final update = await checkForUpdate();
      if (!context.mounted) return;
      if (update == null) {
        _say(context, 'You have the latest version.');
      } else {
        push(context, UpdateScreen(update));
      }
    } catch (_) {
      if (context.mounted) _say(context, 'Could not check. Are you online?');
    }
  }

  Future<void> _backup(BuildContext context) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/emi-backup.json');
      await file.writeAsString(store.exportJson());
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } catch (_) {
      if (context.mounted) _say(context, 'Backup failed.');
    }
  }

  Future<void> _restore(BuildContext context) async {
    try {
      final file = await FilePicker.pickFile();
      if (file == null || !context.mounted) return;
      if (!await confirm(
        context,
        'Replace all current data with this backup?',
        'Restore',
      )) {
        return;
      }
      await store.importJson(utf8.decode(await file.readAsBytes()));
      if (context.mounted) _say(context, 'Backup restored.');
    } catch (_) {
      if (context.mounted) _say(context, 'That file is not a valid backup.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) => Page(
        children: [
          const Section('Reminders'),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.clock),
                  title: const Text('Remind me at'),
                  trailing: Text(
                    TimeOfDay(
                      hour: store.hour,
                      minute: store.minute,
                    ).format(context),
                  ),
                  onTap: () => _pickTime(context),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (days, label) in const [
                        (7, '7 days before'),
                        (3, '3 days before'),
                        (1, '1 day before'),
                        (0, 'On due date'),
                      ])
                        FilterChip(
                          label: Text(label),
                          selected: store.daysBefore.contains(days),
                          onSelected: (on) => store.setReminderSettings(
                            days: on
                                ? {...store.daysBefore, days}
                                : store.daysBefore.difference({days}),
                          ),
                        ),
                    ],
                  ),
                ),
                ListTile(
                  title: const Text('Send a test notification'),
                  trailing: const Icon(LucideIcons.bellRing),
                  onTap: () async {
                    if (await Notifications.requestPermission()) {
                      await Notifications.test();
                    } else if (context.mounted) {
                      _say(
                        context,
                        'Allow notifications for this app in phone settings.',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const Section('Vehicles'),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ListTile(
                  leading: Icon(LucideIcons.gauge),
                  title: Text('Ask me to update km'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (days, label) in const [
                        (7, 'Every week'),
                        (14, 'Every 2 weeks'),
                        (30, 'Every month'),
                        (0, 'Never'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: store.odometerDays == days,
                          onSelected: (_) => store.setOdometerDays(days),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Section('Security'),
          Card(
            child: SwitchListTile(
              secondary: const Icon(LucideIcons.lock),
              title: const Text('App lock'),
              subtitle: const Text('Fingerprint, face or screen lock'),
              value: store.appLock,
              onChanged: (v) => _toggleLock(context, v),
            ),
          ),
          const Section('Data'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.upload),
                  title: const Text('Back up'),
                  subtitle: const Text(
                    'Save a file to Drive, WhatsApp and so on',
                  ),
                  onTap: () => _backup(context),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.download),
                  title: const Text('Restore'),
                  onTap: () => _restore(context),
                ),
              ],
            ),
          ),
          const Section('App'),
          Card(
            child: FutureBuilder(
              future: appVersion(),
              builder: (context, version) => ListTile(
                leading: const Icon(LucideIcons.refreshCw),
                title: const Text('Check for updates'),
                subtitle: Text('Version ${version.data ?? ''}'),
                onTap: () => _checkUpdate(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
