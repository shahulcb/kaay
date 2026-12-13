import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../ui.dart';
import '../vehicle.dart';
import 'vehicle_form.dart';

class ServiceLogFormScreen extends StatefulWidget {
  const ServiceLogFormScreen(this.vehicleId, {super.key});
  final int vehicleId;

  @override
  State<ServiceLogFormScreen> createState() => _ServiceLogFormScreenState();
}

class _ServiceLogFormScreenState extends State<ServiceLogFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Vehicle _vehicle = store.vehicle(widget.vehicleId)!;
  // Nothing ticked: a box left on by mistake would restart that count.
  final Set<int> _done = {};
  late final _km = TextEditingController(text: '${_vehicle.latest?.km ?? ''}');
  final _cost = TextEditingController();
  final _workshop = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = dateOnly(DateTime.now());
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_km, _cost, _workshop, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (_done.isEmpty && _note.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tick what was done, or add a note.')),
      );
      return;
    }
    _saving = true;
    final navigator = Navigator.of(context);
    final v = store.vehicle(widget.vehicleId)!;
    final log = ServiceLog(
      on: _date,
      km: int.parse(_km.text),
      itemIds: _done.toList(),
      names: [
        for (final i in v.items)
          if (_done.contains(i.id)) i.name,
      ],
      cost: parsePaise(_cost.text),
      workshop: _workshop.text.trim(),
      note: _note.text.trim(),
    );
    celebrate(context);
    await store.saveVehicle(v.copy(logs: [...v.logs, log]));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Log service')),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          spacing: 12,
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                title: const Text('Date'),
                subtitle: Text(DateFormat('d MMMM yyyy').format(_date)),
                trailing: const Icon(LucideIcons.calendarDays),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
            ),
            NumberField(_km, 'Odometer (km)', required: true),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final i in _vehicle.items)
                    CheckboxListTile(
                      title: Text(i.name),
                      value: _done.contains(i.id),
                      onChanged: (on) => setState(
                        () => on! ? _done.add(i.id) : _done.remove(i.id),
                      ),
                    ),
                ],
              ),
            ),
            TextFormField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Cost (optional)',
                prefixText: '₹ ',
              ),
              validator: (s) => s!.trim().isNotEmpty && parsePaise(s) == null
                  ? 'Enter a valid amount'
                  : null,
            ),
            TextFormField(
              controller: _workshop,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Workshop (optional)',
              ),
            ),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    ),
  );
}
