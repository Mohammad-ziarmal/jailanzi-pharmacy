// درمل — لیست + لټون + اضافه / سمون: نوم، شرکت، بیه، شمېر، ختمېدو نېټه.

import 'package:flutter/material.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';

enum MedFilter { all, expired, expiring, lowStock }

class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  List<Medicine> _all = [];
  String _search = '';
  MedFilter _filter = MedFilter.all;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final meds = await PharmacyDb.getMedicines(search: _search);
    if (!mounted) return;
    setState(() {
      _all = meds;
      _loading = false;
    });
  }

  List<Medicine> get _shown {
    switch (_filter) {
      case MedFilter.expired:
        return _all.where((m) => m.isExpired).toList();
      case MedFilter.expiring:
        return _all.where((m) => m.isExpiringSoon).toList();
      case MedFilter.lowStock:
        return _all.where((m) => m.isLowStock).toList();
      case MedFilter.all:
        return _all;
    }
  }

  Future<void> _openForm([Medicine? med]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MedicineFormPage(medicine: med)),
    );
    _load();
  }

  Future<void> _delete(Medicine m) async {
    final ok = await confirmDialog(
      context,
      'درمل لرې کړم؟',
      '«${m.name}» به له لیست څخه لرې شي. دا کار بېرته نه کېږي.',
    );
    if (!ok) return;
    await PharmacyDb.deleteMedicine(m.id!);
    _load();
    if (mounted) showMsg(context, 'درمل لرې شو.');
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (v) {
                setState(() => _search = v);
                _load();
              },
              decoration: const InputDecoration(
                hintText: 'د درمل نوم ولټوئ...',
                prefixIcon: Icon(Icons.search, color: AppColors.textMuted),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _chip('ټول', MedFilter.all),
                _chip('ختم شوي', MedFilter.expired),
                _chip('نږدې ختمېږي', MedFilter.expiring),
                _chip('کم شمېر', MedFilter.lowStock),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : shown.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          EmptyState(
                            icon: Icons.medication,
                            text: _all.isEmpty
                                ? 'درمل نشته'
                                : 'په دې برخه کې هېڅ درمل نشته',
                            buttonLabel: '+ نوی درمل',
                            onPressed: () => _openForm(),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: shown.length,
                        itemBuilder: (ctx, i) {
                          final m = shown[i];
                          return Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _openForm(m),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            m.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                              color: AppColors.textWhite,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => _delete(m),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: AppColors.red,
                                          ),
                                          tooltip: 'لرې کول',
                                        ),
                                      ],
                                    ),
                                    if (m.company.isNotEmpty)
                                      Text(
                                        m.company,
                                        style: const TextStyle(
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        ChipBadge(
                                          label:
                                              'بیه: ${fmtAfn(m.sellPrice)}',
                                          color: AppColors.gold,
                                        ),
                                        ChipBadge(
                                          label: 'شمېر: ${m.stock}',
                                          color: m.isLowStock
                                              ? AppColors.red
                                              : AppColors.green,
                                        ),
                                        if (m.expiry.isNotEmpty)
                                          ChipBadge(
                                            label:
                                                'ختمېدو نېټه: ${fmtDate(m.expiry)}',
                                            color: m.isExpired
                                                ? AppColors.red
                                                : m.isExpiringSoon
                                                    ? AppColors.amber
                                                    : AppColors.textMuted,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    if (m.isExpired)
                                      const Text(
                                        'دا درمل ختم شوی دی — مه یې خرڅوئ!',
                                        style: TextStyle(
                                          color: AppColors.red,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      )
                                    else if (m.isExpiringSoon)
                                      const Text(
                                        'د دې درمل نېټه نږدې ده.',
                                        style: TextStyle(
                                          color: AppColors.amber,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      )
                                    else if (m.isLowStock)
                                      const Text(
                                        'شمېر یې کم دی — نوی راوړئ.',
                                        style: TextStyle(
                                          color: AppColors.amber,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text(
          'نوی درمل',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _chip(String label, MedFilter f) {
    final selected = _filter == f;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppColors.gold,
        backgroundColor: AppColors.card,
        labelStyle: TextStyle(
          color: selected ? AppColors.onGold : AppColors.textWhite,
          fontWeight: FontWeight.bold,
        ),
        onSelected: (_) => setState(() => _filter = f),
      ),
    );
  }
}

// ------------------------------------------------------------------ form
class MedicineFormPage extends StatefulWidget {
  final Medicine? medicine;

  const MedicineFormPage({this.medicine, super.key});

  @override
  State<MedicineFormPage> createState() => _MedicineFormPageState();
}

class _MedicineFormPageState extends State<MedicineFormPage> {
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _buy = TextEditingController();
  final _sell = TextEditingController();
  final _stock = TextEditingController();
  DateTime? _expiry;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.medicine;
    if (m != null) {
      _name.text = m.name;
      _company.text = m.company;
      _buy.text = m.buyPrice == 0 ? '' : m.buyPrice.toStringAsFixed(0);
      _sell.text = m.sellPrice.toStringAsFixed(0);
      _stock.text = m.stock.toString();
      _expiry = DateTime.tryParse(m.expiry);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _buy.dispose();
    _sell.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? DateTime.now().add(const Duration(days: 365)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _expiry = picked);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final sell = double.tryParse(_sell.text.trim()) ?? 0;
    final stock = int.tryParse(_stock.text.trim()) ?? 0;
    if (name.isEmpty) {
      showMsg(context, 'د درمل نوم ولیکئ.');
      return;
    }
    if (sell <= 0) {
      showMsg(context, 'د خرڅلاو بیه سمه ولیکئ.');
      return;
    }
    if (_expiry == null) {
      showMsg(context, 'د ختمېدو نېټه وټاکئ.');
      return;
    }
    setState(() => _saving = true);
    final med = Medicine(
      id: widget.medicine?.id,
      name: name,
      company: _company.text.trim(),
      buyPrice: double.tryParse(_buy.text.trim()) ?? 0,
      sellPrice: sell,
      stock: stock,
      expiry: dateKey(_expiry!),
    );
    if (med.id == null) {
      await PharmacyDb.insertMedicine(med);
    } else {
      await PharmacyDb.updateMedicine(med);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    showMsg(context, 'درمل خوندي شو.');
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.medicine != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'درمل سمول' : 'نوی درمل'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'د درمل نوم *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _company,
            decoration:
                const InputDecoration(labelText: 'شرکت (جوړوونکی کمپنۍ)'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _buy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'د اخیستلو بیه (AFN)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _sell,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'د خرڅلاو بیه (AFN) *'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _stock,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'شمېر (په ګودام کې)'),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading:
                  const Icon(Icons.calendar_today, color: AppColors.gold),
              title: const Text('د ختمېدو نېټه *'),
              subtitle: Text(
                _expiry == null
                    ? 'نېټه وټاکئ'
                    : fmtDate(dateKey(_expiry!)),
                style: TextStyle(
                  color: _expiry == null
                      ? AppColors.textMuted
                      : AppColors.textWhite,
                ),
              ),
              trailing: const Icon(Icons.arrow_drop_down),
              onTap: _pickExpiry,
            ),
          ),
          const SizedBox(height: 20),
          GoldButton(
            label: _saving ? 'خوندي کېږي...' : 'خوندي کول',
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
