import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../store.dart';
import '../vehicle.dart';
import 'service_setup.dart';

/// A whole-number box, used for distances and months.
class NumberField extends StatelessWidget {
  const NumberField(
    this.controller,
    this.label, {
    super.key,
    this.required = false,
    this.helper,
  });
  final TextEditingController controller;
  final String label;
  final bool required;
  final String? helper;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(7),
    ],
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      helperMaxLines: 2,
    ),
    validator: required ? (v) => v!.isEmpty ? 'Enter a number' : null : null,
  );
}

class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({super.key, this.vehicle});
  final Vehicle? vehicle;

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _form = GlobalKey<FormState>();
  late final v = widget.vehicle;
  late VehicleType _type = v?.type ?? VehicleType.bike;
  late String _fuel = v?.fuel ?? 'Petrol';
  late DateTime? _purchased = v?.purchased;
  late final _name = TextEditingController(text: v?.name);
  late final _regNo = TextEditingController(text: v?.regNo);
  late final _model = TextEditingController(text: v?.model);
  final _km = TextEditingController();
  late final _daily = TextEditingController(text: '${v?.dailyKm ?? 20}');
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _regNo, _model, _km, _daily]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    _saving = true;
    final navigator = Navigator.of(context);
    final base = v ?? Vehicle(name: '');
    var next = base.copy(
      name: _name.text.trim(),
      type: _type,
      regNo: _regNo.text.trim().toUpperCase(),
      model: _model.text.trim(),
      fuel: _fuel,
      purchased: () => _purchased,
      dailyKm: int.tryParse(_daily.text) ?? 0,
    );
    if (v != null) {
      await store.saveVehicle(next);
      navigator.pop();
      return;
    }
    final today = dateOnly(DateTime.now());
    final now = int.parse(_km.text);
    final starting = presets[_type]!;
    next = next.copy(
      readings: [Reading(today, now)],
      items: [
        for (final (i, (name, everyKm, everyMonths)) in starting.indexed)
          ServiceItem(
            id: i + 1,
            name: name,
            everyKm: everyKm,
            everyMonths: everyMonths,
            lastKm: now,
            lastDate: today,
          ),
      ],
    );
    final id = await store.saveVehicle(next);
    navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ServiceSetupScreen(id)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(v == null ? 'Add vehicle' : 'Edit vehicle')),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          spacing: 12,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final t in VehicleType.values)
                  ChoiceChip(
                    label: Text(const ['Bike', 'Car', 'Other'][t.index]),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'My Splendor',
              ),
              validator: (s) => s!.trim().isEmpty ? 'Enter a name' : null,
            ),
            TextFormField(
              controller: _regNo,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Registration number (optional)',
              ),
            ),
            TextFormField(
              controller: _model,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Make and model (optional)',
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final f in ['Petrol', 'Diesel', 'CNG', 'Electric'])
                  ChoiceChip(
                    label: Text(f),
                    selected: _fuel == f,
                    onSelected: (_) => setState(() => _fuel = f),
                  ),
              ],
            ),
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                title: const Text('Bought on (optional)'),
                subtitle: Text(
                  _purchased == null
                      ? 'Not set'
                      : DateFormat('d MMMM yyyy').format(_purchased!),
                ),
                trailing: const Icon(LucideIcons.calendarDays),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _purchased ?? DateTime.now(),
                    firstDate: DateTime(1980),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _purchased = d);
                },
              ),
            ),
            if (v == null)
              NumberField(_km, 'Current odometer (km)', required: true),
            NumberField(
              _daily,
              'Usual km per day',
              required: true,
              helper: 'Used to estimate dates until you have updated km',
            ),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    ),
  );
}
