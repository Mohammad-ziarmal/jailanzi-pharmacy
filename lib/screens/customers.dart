// حسابونه / پیرودونکي — څوک پور لري، څومره، کله به ورکوي.
// پور = هغه خرڅلاو چې پیرودونکی یې لري او پیسې یې بشپړې نه دي ورکړې.

import 'package:flutter/material.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  List<Customer> _customers = [];
  Map<int, double> _debts = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final customers = await PharmacyDb.getCustomers();
    final debts = <int, double>{};
    for (final c in customers) {
      if (c.id != null) {
        debts[c.id!] = await PharmacyDb.customerDebt(c.id!);
      }
    }
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _debts = debts;
      _loading = false;
    });
  }

  Future<void> _openForm([Customer? c]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CustomerFormPage(customer: c)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _customers.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    EmptyState(
                      icon: Icons.people,
                      text: 'پیرودونکي نشته',
                      buttonLabel: '+ نوی پیرودونکی',
                      onPressed: () => _openForm(),
                    ),
                  ],
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _customers.length,
                  itemBuilder: (ctx, i) {
                    final c = _customers[i];
                    final debt = _debts[c.id] ?? 0;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.gold.withOpacity(0.2),
                          child: Text(
                            c.name.isNotEmpty ? c.name[0] : '?',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          c.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textWhite,
                          ),
                        ),
                        subtitle: Text(
                          c.phone.isEmpty ? 'تلیفون نشته' : c.phone,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                          ),
                        ),
                        trailing: debt > 0
                            ? ChipBadge(
                                label: 'پور: ${fmtAfn(debt)}',
                                color: AppColors.red,
                              )
                            : const ChipBadge(
                                label: 'پور نشته',
                                color: AppColors.green,
                              ),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CustomerDetailPage(customer: c),
                            ),
                          );
                          _load();
                        },
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text(
          'نوی پیرودونکی',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ detail
class CustomerDetailPage extends StatefulWidget {
  final Customer customer;

  const CustomerDetailPage({required this.customer, super.key});

  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  List<Sale> _unpaid = [];
  double _debt = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final unpaid =
        await PharmacyDb.customerUnpaidSales(widget.customer.id!);
    final debt = await PharmacyDb.customerDebt(widget.customer.id!);
    if (!mounted) return;
    setState(() {
      _unpaid = unpaid;
      _debt = debt;
      _loading = false;
    });
  }

  Future<void> _pay(Sale s) async {
    final controller = TextEditingController(
      text: s.remaining.toStringAsFixed(0),
    );
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ورکړه'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('پاتې پور: ${fmtAfn(s.remaining)}'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'ورکړل شوې پیسې (AFN)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('لغوه'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(
              double.tryParse(controller.text.trim()) ?? 0,
            ),
            child: const Text('خوندي کول'),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0) return;
    final pay = amount > s.remaining ? s.remaining : amount;
    await PharmacyDb.recordPayment(s.id!, pay);
    _load();
    if (mounted) showMsg(context, 'ورکړه خوندي شوه.');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textWhite,
                          ),
                        ),
                        if (c.phone.isNotEmpty)
                          Text(
                            'تلیفون: ${c.phone}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                            ),
                          ),
                        if (c.note.isNotEmpty)
                          Text(
                            c.note,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                            ),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          'ټول پور: ${fmtAfn(_debt)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'نه ورکړل شوي خرڅلاوونه',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.textWhite,
                  ),
                ),
                const SizedBox(height: 8),
                if (_unpaid.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'هېڅ پور نشته.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  ),
                for (final s in _unpaid)
                  Card(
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
                                    color: AppColors.textWhite,
                                  ),
                                ),
                              ),
                              Text(
                                fmtAfn(s.total),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${fmtDate(s.date)} • ورکړل شوي: ${fmtAfn(s.paid)}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              ChipBadge(
                                label: 'پاتې: ${fmtAfn(s.remaining)}',
                                color: AppColors.red,
                              ),
                              ElevatedButton(
                                onPressed: () => _pay(s),
                                child: const Text('ورکړه'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------ form
class CustomerFormPage extends StatefulWidget {
  final Customer? customer;

  const CustomerFormPage({this.customer, super.key});

  @override
  State<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends State<CustomerFormPage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    if (c != null) {
      _name.text = c.name;
      _phone.text = c.phone;
      _note.text = c.note;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showMsg(context, 'د پیرودونکي نوم ولیکئ.');
      return;
    }
    setState(() => _saving = true);
    final c = Customer(
      id: widget.customer?.id,
      name: name,
      phone: _phone.text.trim(),
      note: _note.text.trim(),
    );
    if (c.id == null) {
      await PharmacyDb.insertCustomer(c);
    } else {
      await PharmacyDb.updateCustomer(c);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    showMsg(context, 'پیرودونکی خوندي شو.');
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.customer != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'پیرودونکی سمول' : 'نوی پیرودونکی'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'نوم *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'تلیفون شمېره'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'یادښت'),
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
