// کور — ډشبورډ: ۴ کارټونه + خبرتیاوې + چټک کارونه.

import 'package:flutter/material.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';
import 'medicines.dart';
import 'sales.dart';
import 'customers.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int index) goToTab;

  const HomeScreen({required this.goToTab, super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  double todaySales = 0;
  double totalSales = 0;
  double totalDebts = 0;
  int medicineCount = 0;
  int expiredCount = 0;
  int expiringCount = 0;
  int lowStockCount = 0;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final today = todayKey();
    final sales = await PharmacyDb.sumSales(today);
    final total = await PharmacyDb.sumSales('0000-01-01');
    final debts = await PharmacyDb.sumDebts();
    final meds = await PharmacyDb.getMedicines();
    if (!mounted) return;
    setState(() {
      todaySales = sales;
      totalSales = total;
      totalDebts = debts;
      medicineCount = meds.length;
      expiredCount = meds.where((m) => m.isExpired).length;
      expiringCount = meds.where((m) => m.isExpiringSoon).length;
      lowStockCount = meds.where((m) => m.isLowStock).length;
      loading = false;
    });
  }

  String get _todayLabel {
    final now = DateTime.now();
    return '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final hasAlert = expiredCount > 0 || expiringCount > 0 || lowStockCount > 0;
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.gold,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Welcome card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ښه راغلاست',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textWhite,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'خپل درملتون په اسانۍ سره اداره کړئ — خرڅلاو، پورونه او راپورونه دلته وګورئ.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'نېټه: $_todayLabel',
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // 4 stat cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: [
              StatCard(
                title: 'نننۍ خرڅلاو',
                subtitle: 'د نن ورځې ټول خرڅلاو ارزښت',
                value: fmtAfn(todaySales),
                icon: Icons.shopping_cart,
                iconColor: AppColors.gold,
              ),
              StatCard(
                title: 'ټول خرڅلاو',
                subtitle: 'د ټولو ورځو خرڅلاو ارزښت',
                value: fmtAfn(totalSales),
                icon: Icons.bar_chart,
                iconColor: AppColors.green,
              ),
              StatCard(
                title: 'درمل',
                subtitle: 'په درملتون کې',
                value: '$medicineCount',
                icon: Icons.medication,
                iconColor: Colors.lightBlue,
              ),
              StatCard(
                title: 'ټول پورونه',
                subtitle: 'پاتې پیسې',
                value: fmtAfn(totalDebts),
                icon: Icons.account_balance_wallet,
                iconColor: AppColors.red,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Alerts
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: hasAlert ? () => widget.goToTab(1) : null,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.notifications_active,
                            color: AppColors.gold),
                        SizedBox(width: 8),
                        Text(
                          'خبرتیاوې',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AppColors.textWhite,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!hasAlert)
                      const Row(
                        children: [
                          Icon(Icons.check_circle, color: AppColors.green),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ټول درمل سم دي — هېڅ خبرداری نشته.',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    if (expiredCount > 0)
                      _alertRow(
                        Icons.error,
                        AppColors.red,
                        'ختم شوي درمل: $expiredCount',
                      ),
                    if (expiringCount > 0)
                      _alertRow(
                        Icons.warning,
                        AppColors.amber,
                        'نږدې ختمېږي (۳۰ ورځې): $expiringCount',
                      ),
                    if (lowStockCount > 0)
                      _alertRow(
                        Icons.inventory_2,
                        AppColors.amber,
                        'کم شمېر (له ۵ څخه کم): $lowStockCount',
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Quick actions
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'چټک کارونه',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: AppColors.textWhite,
                ),
              ),
              Text(
                'Quick actions',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _quickButton(
                  Icons.medication,
                  'نوی درمل',
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MedicineFormPage(),
                    ),
                  ).then((_) => _load()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickButton(
                  Icons.shopping_cart,
                  'نوی خرڅلاو',
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SaleFormPage(),
                    ),
                  ).then((_) => _load()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickButton(
                  Icons.person_add,
                  'نوی پیرودونکی',
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CustomerFormPage(),
                    ),
                  ).then((_) => _load()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _alertRow(IconData icon, Color color, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.textWhite),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickButton(IconData icon, String label, VoidCallback onTap) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: AppColors.gold, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textWhite,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
