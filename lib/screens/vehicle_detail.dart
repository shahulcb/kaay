import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import '../vehicle.dart';
import 'service_item_form.dart';
import 'service_log_form.dart';
import 'vehicle_form.dart';
import 'vehicles.dart';

class VehicleDetailScreen extends StatelessWidget {
  const VehicleDetailScreen(this.id, {super.key});
  final int id;

  Future<void> _updateKm(BuildContext context, Vehicle v) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _KmDialog(v.latest?.km),
    );
    if (value == null || !context.mounted) return;
    final last = v.latest?.km ?? 0;
    if (value < last &&
        !await confirm(
          context,
          '${km(value)} is less than ${km(last)}. Correct the earlier reading?',
          'Correct',
        )) {
      return;
    }
    await store.saveVehicle(
      v.withReading(Reading(dateOnly(DateTime.now()), value)),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final v = store.vehicle(id);
      if (v == null) return const Scaffold();
      final scheme = Theme.of(context).colorScheme;
      final fmt = DateFormat('d MMM yyyy');
      final latest = v.latest;
      final logs = [...v.logs]..sort((a, b) => b.on.compareTo(a.on));
      final details = [
        if (v.regNo.isNotEmpty) ('Registration', v.regNo),
        if (v.model.isNotEmpty) ('Model', v.model),
        if (v.fuel.isNotEmpty) ('Fuel', v.fuel),
        if (v.purchased != null) ('Bought on', fmt.format(v.purchased!)),
      ];

      return Scaffold(
        appBar: AppBar(
          title: Text(v.name),
          actions: [
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(LucideIcons.squarePen),
              onPressed: () => push(context, VehicleFormScreen(vehicle: v)),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(LucideIcons.trash2),
              onPressed: () async {
                if (!await confirm(
                  context,
                  'Delete ${v.name} and its service history?',
                  'Delete',
                )) {
                  return;
                }
                if (context.mounted) Navigator.pop(context);
                await store.deleteVehicle(id);
              },
            ),
          ],
        ),
        body: Page(
          children: [
            Panel(
              child: Column(
                spacing: 8,
                children: [
                  Avatar(v.name, icon: vehicleIcon(v.type), radius: 30),
                  Text(
                    latest == null ? '' : km(latest.km),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (latest != null)
                    Text(
                      'Read on ${fmt.format(latest.on)} · '
                      'about ${v.kmPerDay.round()} km a day',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  TextButton.icon(
                    icon: const Icon(LucideIcons.gauge),
                    label: const Text('Update km'),
                    onPressed: () => _updateKm(context, v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(LucideIcons.wrench),
              label: const Text('Log service'),
              onPressed: () => push(context, ServiceLogFormScreen(id)),
            ),
            Section(
              'Services',
              action: 'Add item',
              onAction: () => push(context, ServiceItemFormScreen(id)),
            ),
            for (final s in v.statuses(DateTime.now()))
              Card(
                child: ListTile(
                  title: Text(s.item.name),
                  subtitle: Text(
                    describe(s),
                    style: s.due == Due.now
                        ? TextStyle(color: scheme.error)
                        : null,
                  ),
                  trailing: Chip(
                    label: Text(const ['OK', 'Soon', 'Due'][s.due.index]),
                    backgroundColor: s.due == Due.now
                        ? scheme.errorContainer
                        : s.due == Due.soon
                        ? lime
                        : null,
                    labelStyle: s.due == Due.soon
                        ? const TextStyle(color: ink)
                        : null,
                  ),
                  onTap: () =>
                      push(context, ServiceItemFormScreen(id, item: s.item)),
                ),
              ),
            if (logs.isNotEmpty) const Section('Service history'),
            for (final log in logs)
              Card(
                child: ListTile(
                  title: Text(
                    log.names.isEmpty ? log.note : log.names.join(', '),
                  ),
                  subtitle: Text(
                    [
                      '${fmt.format(log.on)} · ${km(log.km)}',
                      if (log.cost != null) money(log.cost!),
                      if (log.workshop.isNotEmpty) log.workshop,
                      if (log.names.isNotEmpty && log.note.isNotEmpty) log.note,
                    ].join('\n'),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete service record',
                    icon: const Icon(LucideIcons.x),
                    onPressed: () async {
                      if (!await confirm(
                        context,
                        'Delete this service record?',
                        'Delete',
                      )) {
                        return;
                      }
                      await store.saveVehicle(
                        v.copy(
                          logs: [
                            for (final l in v.logs)
                              if (!identical(l, log)) l,
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (details.isNotEmpty) ...[
              const Section('Details'),
              Card(
                child: Column(
                  children: [
                    for (final (label, value) in details)
                      ListTile(title: Text(label), trailing: Text(value)),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _KmDialog extends StatefulWidget {
  const _KmDialog(this.current);
  final int? current;

  @override
  State<_KmDialog> createState() => _KmDialogState();
}

class _KmDialogState extends State<_KmDialog> {
  late final _km = TextEditingController(text: '${widget.current ?? ''}')
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: '${widget.current ?? ''}'.length,
    );

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, int.tryParse(_km.text));

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Odometer today'),
    content: TextField(
      controller: _km,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(7),
      ],
      decoration: const InputDecoration(suffixText: 'km'),
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _done, child: const Text('Save')),
    ],
  );
}
