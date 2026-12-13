import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import '../vehicle.dart';

/// Asked once after adding a vehicle, so the counting starts from the truth.
class ServiceSetupScreen extends StatefulWidget {
  const ServiceSetupScreen(this.id, {super.key});
  final int id;

  @override
  State<ServiceSetupScreen> createState() => _ServiceSetupScreenState();
}

class _ServiceSetupScreenState extends State<ServiceSetupScreen> {
  late final Vehicle _vehicle = store.vehicle(widget.id)!;
  late final _items = [..._vehicle.items];
  final _km = <int, TextEditingController>{};
  final _dates = <int, DateTime>{};

  TextEditingController _controller(int id) =>
      _km[id] ??= TextEditingController();

  @override
  void dispose() {
    for (final c in _km.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final current = _vehicle.latest!.km;
    await store.saveVehicle(
      _vehicle.copy(
        items: [
          for (final i in _items)
            ServiceItem(
              id: i.id,
              name: i.name,
              everyKm: i.everyKm,
              everyMonths: i.everyMonths,
              // Never ahead of the odometer.
              lastKm: (int.tryParse(_controller(i.id).text) ?? current).clamp(
                0,
                current,
              ),
              lastDate: _dates[i.id] ?? i.lastDate,
            ),
        ],
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMM yyyy');
    return Scaffold(
      appBar: AppBar(title: const Text('When was it last done?')),
      body: Page(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              'Fill in what you know. Blank ones are counted from today. '
              'Remove anything you do not need.',
            ),
          ),
          for (final i in _items)
            Card(
              key: ValueKey(i.id),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            i.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove ${i.name}',
                          icon: const Icon(LucideIcons.x),
                          onPressed: () => setState(() => _items.remove(i)),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        if (i.everyKm != null)
                          Expanded(
                            child: TextField(
                              controller: _controller(i.id),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'At km',
                                isDense: true,
                              ),
                            ),
                          ),
                        if (i.everyMonths != null)
                          TextButton.icon(
                            icon: const Icon(LucideIcons.calendarDays),
                            label: Text(
                              _dates[i.id] == null
                                  ? 'Date'
                                  : fmt.format(_dates[i.id]!),
                            ),
                            onPressed: () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate:
                                    _dates[i.id] ?? dateOnly(DateTime.now()),
                                firstDate: DateTime(2000),
                                lastDate: DateTime.now(),
                              );
                              if (d != null) setState(() => _dates[i.id] = d);
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          FilledButton(onPressed: _save, child: const Text('Done')),
        ],
      ),
    );
  }
}
