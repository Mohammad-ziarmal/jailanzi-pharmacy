// راپور — ورځنی / اونیز / میاشتنی خرڅلاو او ګټه + غوره درمل.
// ګټه = د خرڅلاو بیه − د اخیستلو بیه (د خرڅلاو پر وخت خوندي کېږي).

import 'package:flutter/material.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';

enum Period { today, week, month }

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Period _period = Period.today;
  double _sales = 0;
  double _profit = 0;
  int _count = 0;
  double _debts = 0;
  List<Map<String, Object?>> _top = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _fromDate {
    final now = DateTime.now();
    switch (_period) {
      case Period.today:
        return dateKey(now);
      case Period.week:
        return dateKey(now.subtract(const Duration(days: 7)));
      case Period.month:
        return dateKey(now.subtract(const Duration(days: 30)));
    }
  }

  String get _periodLabel {
    switch (_period) {
      case Period.today:
        return 'نن';
      case Period.week:
        return 'تېره اونۍ';
      case Period.month:
        return 'تېره میاشت';
    }
  }

  Future<void> _load() async {
    final from = _fromDate;
    final sales = await PharmacyDb.sumSales(from);
    final profit = await PharmacyDb.sumProfit(from);
    final count = await PharmacyDb.countSales(from);
    final debts = await PharmacyDb.sumDebts();
    final top = await PharmacyDb.topMedicines(from);
    if (!mounted) return;
    setState(() {
      _sales = sales;
      _profit = profit;
      _count = count;
      _debts = debts;
      _top = top;
      _loading = false;
    });
  }

  void _setPeriod(Period p) {
    setState(() {
      _period = p;
      _loading = true;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            _periodChip('نن', Period.today),
            _periodChip('اونۍ', Period.week),
            _periodChip('میاشت', Period.month),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else ...[
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: [
              StatCard(
                title: 'خرڅلاو ($_periodLabel)',
                subtitle: 'د دې مودې ټول خرڅلاو',
                value: fmtAfn(_sales),
                icon: Icons.shopping_cart,
                iconColor: AppColors.gold,
              ),
              StatCard(
                title: 'ګټه ($_periodLabel)',
                subtitle: 'خرڅلاو بیه − اخیستلو بیه',
                value: fmtAfn(_profit),
                icon: Icons.trending_up,
                iconColor: AppColors.green,
              ),
              StatCard(
                title: 'د خرڅلاو شمېر',
                subtitle: 'په دې موده کې',
                value: '$_count',
                icon: Icons.receipt_long,
                iconColor: Colors.lightBlue,
              ),
              StatCard(
                title: 'په پور پاتې',
                subtitle: 'ټول نه ورکړل شوي پورونه',
                value: fmtAfn(_debts),
                icon: Icons.account_balance_wallet,
                iconColor: AppColors.red,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'غوره درمل (په دې موده کې تر ټولو زیات خرڅ شوي)',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: AppColors.textWhite,
            ),
          ),
          const SizedBox(height: 8),
          if (_top.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'په دې موده کې هېڅ خرڅلاو نشته.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            ),
          for (final row in _top)
            _topRow(
              (row['name'] as String?) ?? '',
              (row['qty'] as num?)?.toInt() ?? 0,
              (row['amount'] as num?)?.toDouble() ?? 0,
              _top.isEmpty
                  ? 1
                  : ((_top.first['qty'] as num?)?.toInt() ?? 1),
            ),
        ],
      ],
    );
  }

  Widget _periodChip(String label, Period p) {
    final selected = _period == p;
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
        onSelected: (_) => _setPeriod(p),
      ),
    );
  }

  Widget _topRow(String name, int qty, double amount, int maxQty) {
    final frac = maxQty <= 0 ? 0.0 : qty / maxQty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textWhite,
                    ),
                  ),
                ),
                Text(
                  '$qty دانې • ${fmtAfn(amount)}',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: frac,
                minHeight: 10,
                backgroundColor: AppColors.cardBorder,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.gold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
