// خرڅلاو — نوی خرڅلاو: درمل وټاکه، شمېر ولیکه، بیه او ټولټال؛
// سټاک کمیږي؛ که پیرودونکی وي او پیسې پاتې شي، پور جوړېږي.

import 'package:flutter/material.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  List<Sale> _sales = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sales = await PharmacyDb.getSales(limit: 100);
    if (!mounted) return;
    setState(() {
      _sales = sales;
      _loading = false;
    });
  }

  Future<void> _openForm() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SaleFormPage()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _sales.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    EmptyState(
                      icon: Icons.shopping_cart,
                      text: 'خرڅلاو نشته',
                      buttonLabel: '+ خرڅلاو',
                      onPressed: _openForm,
                    ),
                  ],
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _sales.length,
                  itemBuilder: (ctx, i) {
                    final s = _sales[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.itemsSummary,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: AppColors.textWhite,
                                    ),
                                  ),
                                ),
                                Text(
                                  fmtAfn(s.total),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.gold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${fmtDate(s.date)} • ${s.time} • ${s.customerName ?? 'نغد خرڅلاو'}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (s.isDebt)
                              ChipBadge(
                                label:
                                    'پور پاتې: ${fmtAfn(s.remaining)}',
                                color: AppColors.red,
                              )
                            else
                              const ChipBadge(
                                label: 'ورکړل شوی',
                                color: AppColors.green,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text(
          'نوی خرڅلاو',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ form
class SaleFormPage extends StatefulWidget {
  const SaleFormPage({super.key});

  @override
  State<SaleFormPage> createState() => _SaleFormPageState();
}

class _SaleFormPageState extends State<SaleFormPage> {
  List<Medicine> _meds = [];
  List<Customer> _customers = [];
  Medicine? _medicine;
  Customer? _customer;
  int _qty = 1;
  final _price = TextEditingController();
  final _paid = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final meds = await PharmacyDb.getMedicines();
    final customers = await PharmacyDb.getCustomers();
    if (!mounted) return;
    setState(() {
      _meds = meds.where((m) => m.stock > 0).toList();
      _customers = customers;
      _loading = false;
    });
  }

  double get _unitPrice => double.tryParse(_price.text.trim()) ?? 0;
  double get _total => _qty * _unitPrice;

  void _pickMedicine(Medicine? m) {
    setState(() {
      _medicine = m;
      _qty = 1;
      if (m != null) {
        _price.text = m.sellPrice.toStringAsFixed(0);
        _paid.text = m.sellPrice.toStringAsFixed(0);
      }
    });
  }

  Future<void> _save() async {
    if (_medicine == null) {
      showMsg(context, 'لومړی درمل وټاکئ.');
      return;
    }
    if (_qty < 1 || _qty > _medicine!.stock) {
      showMsg(context, 'شمېر سم نه دی — په ګودام کې ${_medicine!.stock} دي.');
      return;
    }
    if (_unitPrice <= 0) {
      showMsg(context, 'بیه سمه ولیکئ.');
      return;
    }
    final paid = double.tryParse(_paid.text.trim()) ?? _total;
    if (_customer == null && paid < _total) {
      showMsg(
          context, 'پور یوازې هغه وخت کېږي چې پیرودونکی وټاکئ — پیسې بشپړې کړئ.');
      return;
    }
    if (paid > _total) {
      showMsg(context, 'ورکړل شوې پیسې له ټولټال څخه زیاتې نه شي کېدای.');
      return;
    }
    setState(() => _saving = true);
    await PharmacyDb.insertSale(
      medicine: _medicine!,
      qty: _qty,
      unitPrice: _unitPrice,
      customer: _customer,
      paid: paid,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    showMsg(context, 'خرڅلاو خوندي شو.');
  }

  @override
  void dispose() {
    _price.dispose();
    _paid.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('نوی خرڅلاو')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _meds.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'هېڅ درمل په ګودام کې نشته — لومړی درمل اضافه کړئ.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DropdownButtonFormField<Medicine>(
                      value: _medicine,
                      decoration: const InputDecoration(
                        labelText: 'درمل وټاکئ *',
                      ),
                      items: _meds
                          .map(
                            (m) => DropdownMenuItem<Medicine>(
                              value: m,
                              child: Text(
                                '${m.name} — ${fmtAfn(m.sellPrice)} (شمېر: ${m.stock})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _pickMedicine,
                    ),
                    const SizedBox(height: 16),
                    if (_medicine != null) ...[
                      Row(
                        children: [
                          const Text(
                            'شمېر:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 16),
                          IconButton.filled(
                            onPressed: _qty > 1
                                ? () => setState(() {
                                      _qty--;
                                      _paid.text =
                                          _total.toStringAsFixed(0);
                                    })
                                : null,
                            icon: const Icon(Icons.remove),
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.card,
                              foregroundColor: AppColors.gold,
                            ),
                          ),
                          SizedBox(
                            width: 48,
                            child: Text(
                              '$_qty',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton.filled(
                            onPressed: _qty < _medicine!.stock
                                ? () => setState(() {
                                      _qty++;
                                      _paid.text =
                                          _total.toStringAsFixed(0);
                                    })
                                : null,
                            icon: const Icon(Icons.add),
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: AppColors.onGold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '(په ګودام کې: ${_medicine!.stock})',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'د یوې دانې بیه (AFN)',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'ټولټال:',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                fmtAfn(_total),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<Customer>(
                        value: _customer,
                        decoration: const InputDecoration(
                          labelText: 'پیرودونکی (که پور وي)',
                        ),
                        items: [
                          const DropdownMenuItem<Customer>(
                            value: null,
                            child: Text('نغد خرڅلاو (بې پیرودونکي)'),
                          ),
                          ..._customers.map(
                            (c) => DropdownMenuItem<Customer>(
                              value: c,
                              child: Text(c.name),
                            ),
                          ),
                        ],
                        onChanged: (c) => setState(() => _customer = c),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _paid,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'ورکړل شوې پیسې (AFN)',
                        ),
                      ),
                      if (_customer != null && _total > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'په پور به پاتې شي: ${fmtAfn(_total - (double.tryParse(_paid.text.trim()) ?? _total))}',
                            style: const TextStyle(color: AppColors.red),
                          ),
                        ),
                      const SizedBox(height: 20),
                      GoldButton(
                        label: _saving ? 'خوندي کېږي...' : 'خرڅلاو خوندي کړه',
                        onPressed: _saving ? null : _save,
                      ),
                    ],
                  ],
                ),
    );
  }
}
