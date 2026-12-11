// جیلانزی درملتون — د درملتون مدیریت اپ (Flutter، بې انټرنیټه).
// ۶ ټبونه: کور، درمل، خرڅلاو، حسابونه، راپور، تنظیمات.
// ډیزاین: تیاره نیلي + طلایي — لکه د حکیمي فوټوکاپي اپ.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'db.dart';
import 'theme.dart';
import 'widgets.dart';
import 'screens/pin_lock.dart';
import 'screens/home.dart';
import 'screens/medicines.dart';
import 'screens/sales.dart';
import 'screens/customers.dart';
import 'screens/reports.dart';
import 'screens/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  runApp(const PharmacyApp());
}

class PharmacyApp extends StatelessWidget {
  const PharmacyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'جیلانزی درملتون',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ps'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ps'), Locale('en')],
      theme: AppTheme.dark,
      home: const SplashScreen(),
    );
  }
}

// ------------------------------------------------------------------ splash
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset(
                  'assets/images/app-logo.png',
                  width: 130,
                  height: 130,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                Settings.pharmacyName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textWhite,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'ستاسو د درملتون د مدیریت لپاره یو ساده، ښکلی او چټک سیستم',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'مالک: ${Settings.ownerName}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.gold,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 40),
              GoldButton(
                label: 'پیل کول',
                onPressed: () {
                  // PIN قلف: که کوډ لا نه دی ټاکل سوی، لومړی یې وټاکه؛
                  // که ټاکل سوی دی، لومړی یې ولیکه، بیا اپ خلاصېږي.
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => PinLockScreen(
                        setup: !Settings.hasPin,
                        onUnlocked: (ctx) {
                          Navigator.of(ctx).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const HomeShell(),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              const Text(
                'Offline Management • نسخه 1.0.0+3',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ shell
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  // Key to rebuild Home when returning to it (stats refresh).
  int _homeTick = 0;
  bool _lockVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // اپ چې له شالید څخه بېرته خلاصېږي، بیا PIN وغواړه.
    if (state == AppLifecycleState.resumed &&
        Settings.hasPin &&
        !_lockVisible &&
        mounted) {
      _lockVisible = true;
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => PinLockScreen(
            setup: false,
            onUnlocked: (ctx) {
              _lockVisible = false;
              Navigator.of(ctx).pop();
            },
          ),
        ),
      );
    }
  }

  void _goToTab(int index) {
    setState(() {
      _index = index;
      if (index == 0) _homeTick++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // PharmacyDb.dataVersion is bumped after a backup restore; the
    // version in every page key forces all tabs to reload their data
    // instead of showing stale lists.
    return ValueListenableBuilder<int>(
      valueListenable: PharmacyDb.dataVersion,
      builder: (context, version, _) {
        final pages = <Widget>[
          HomeScreen(
              key: ValueKey('home-$version-$_homeTick'), goToTab: _goToTab),
          MedicinesScreen(key: ValueKey('medicines-$version')),
          SalesScreen(key: ValueKey('sales-$version')),
          CustomersScreen(key: ValueKey('customers-$version')),
          ReportsScreen(key: ValueKey('reports-$version')),
          SettingsScreen(key: ValueKey('settings-$version')),
        ];
        return Scaffold(
          appBar: AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/app-logo.png',
                    width: 36,
                    height: 36,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Settings.pharmacyName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'د درملتون مدیریت سیستم',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            centerTitle: false,
          ),
          body: IndexedStack(index: _index, children: pages),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _index,
            onTap: _goToTab,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home), label: 'کور'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.medication), label: 'درمل'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.shopping_cart), label: 'خرڅلاو'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.people), label: 'حسابونه'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart), label: 'راپور'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.settings), label: 'تنظیمات'),
            ],
          ),
        );
      },
    );
  }
}
