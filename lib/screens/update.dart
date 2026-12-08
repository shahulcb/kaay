import 'dart:io';

import 'package:flutter/material.dart' hide Page;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../ui.dart';
import '../updates.dart';

class UpdateScreen extends StatefulWidget {
  const UpdateScreen(this.update, {super.key});
  final Update update;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  double? _progress;
  File? _apk;
  String? _error;

  Future<void> _go() async {
    setState(() => _error = null);
    try {
      if (_apk == null) {
        setState(() => _progress = 0);
        final file = await download(widget.update, (p) {
          if (mounted) setState(() => _progress = p);
        });
        if (!mounted) return;
        setState(() => _apk = file);
      }
      await install(_apk!);
    } catch (_) {
      if (mounted) {
        setState(() {
          _progress = null;
          _error = 'Could not update. Check your internet and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
    final busy = _progress != null && _apk == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Update')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Page(
                children: [
                  Appear(
                    child: Panel(
                      child: Column(
                        children: [
                          const CircleAvatar(
                            radius: 36,
                            backgroundColor: lime,
                            foregroundColor: ink,
                            child: Icon(LucideIcons.download, size: 32),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Version ${u.version}',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${(u.size / 1048576).toStringAsFixed(0)} MB · '
                            'your data is kept',
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (u.notes.isNotEmpty) ...[
                    const Section("What's new"),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(u.notes),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                spacing: 12,
                children: [
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (busy)
                    LinearProgressIndicator(
                      value: _progress,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  FilledButton(
                    onPressed: busy ? null : _go,
                    child: Text(
                      busy
                          ? 'Downloading ${(_progress! * 100).clamp(0, 100).round()}%'
                          : _apk != null
                          ? 'Install'
                          : 'Download and install',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
