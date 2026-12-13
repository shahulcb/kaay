import 'package:flutter/material.dart' hide Page;
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../store.dart';
import '../ui.dart';
import '../vehicle.dart';
import 'vehicle_detail.dart';
import 'vehicle_form.dart';

IconData vehicleIcon(VehicleType t) => switch (t) {
  VehicleType.bike => LucideIcons.bike,
  VehicleType.car => LucideIcons.car,
  VehicleType.other => LucideIcons.truck,
};

/// Odometer text, e.g. 1,23,456 km.
String km(int value) =>
    '${NumberFormat.decimalPattern('en_IN').format(value)} km';

/// Services that are due now, across all vehicles.
List<(Vehicle, ItemStatus)> dueServices(DateTime now) => [
  for (final v in store.vehicles)
    for (final s in v.statuses(now))
      if (s.due == Due.now) (v, s),
];

/// "In 450 km · by 3 Mar", "Due", "Overdue by 200 km".
String describe(ItemStatus s) {
  final left = s.kmLeft;
  if (s.due == Due.now) {
    return left != null && left < 0 ? 'Overdue by ${km(-left)}' : 'Due now';
  }
  return [
    if (left != null) 'In ${km(left)}',
    if (s.dueOn != null) 'about ${DateFormat('d MMM yyyy').format(s.dueOn!)}',
  ].join(' · ');
}

class DueServiceRow extends StatelessWidget {
  const DueServiceRow(this.vehicle, this.status, {super.key});
  final Vehicle vehicle;
  final ItemStatus status;

  @override
  Widget build(BuildContext context) => MoneyRow(
    title: status.item.name,
    icon: vehicleIcon(vehicle.type),
    subtitle: vehicle.name,
    amount: 'Due',
    caption: status.dueKm == null ? '' : 'at ${km(status.dueKm!)}',
    alert: true,
    onTap: () => push(context, VehicleDetailScreen(vehicle.id!)),
  );
}

/// The Home entry point, summing up what needs attention.
class VehiclesCard extends StatelessWidget {
  const VehiclesCard({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final all = [for (final v in store.vehicles) ...v.statuses(now)];
    final due = all.where((s) => s.due == Due.now).length;
    final soon = all.where((s) => s.due == Due.soon).length;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(LucideIcons.bike),
        title: const Text('Vehicles'),
        subtitle: Text(
          store.vehicles.isEmpty
              ? 'Track services and get reminders'
              : due + soon == 0
              ? 'All services up to date'
              : [
                  if (due > 0) '$due due',
                  if (soon > 0) '$soon due soon',
                ].join(' · '),
          style: due > 0
              ? TextStyle(color: Theme.of(context).colorScheme.error)
              : null,
        ),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: () => push(context, const VehiclesScreen()),
      ),
    );
  }
}

class VehiclesScreen extends StatelessWidget {
  const VehiclesScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final now = DateTime.now();
      return Scaffold(
        appBar: AppBar(title: const Text('Vehicles')),
        body: Page(
          children: [
            if (store.vehicles.isEmpty)
              const Empty(
                LucideIcons.bike,
                'No vehicles yet.\nAdd one to get service reminders.',
              ),
            for (final v in store.vehicles) _row(context, v, now),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(LucideIcons.plus),
              label: const Text('Add vehicle'),
              onPressed: () => push(context, const VehicleFormScreen()),
            ),
          ],
        ),
      );
    },
  );

  Widget _row(BuildContext context, Vehicle v, DateTime now) {
    final next = v.statuses(now).firstOrNull;
    return MoneyRow(
      title: v.name,
      icon: vehicleIcon(v.type),
      subtitle: next == null ? v.regNo : '${next.item.name}: ${describe(next)}',
      amount: v.latest == null ? '' : km(v.latest!.km),
      caption: next?.due == Due.now
          ? 'Service due'
          : next?.due == Due.soon
          ? 'Due soon'
          : 'OK',
      alert: next?.due == Due.now,
      onTap: () => push(context, VehicleDetailScreen(v.id!)),
    );
  }
}
