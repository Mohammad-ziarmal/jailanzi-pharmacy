// تنظیمات — د درملتون نوم، مالک، پیسې (AFN)، قلف، بیک اپ، د اپ په اړه.

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../backup.dart';
import '../db.dart';
import '../theme.dart';
import '../widgets.dart';
import 'maker.dart';
import 'pin_lock.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _pharmacy = TextEditingController();
  final _owner = TextEditingController();
  bool _saving = false;
  bool _backupBusy = false;

  @override
  void initState() {
    super.initState();
    _pharmacy.text = Settings.pharmacyName;
    _owner.text = Settings.ownerName;
  }

  @override
  void dispose() {
    _pharmacy.dispose();
    _owner.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pharmacy = _pharmacy.text.trim();
    final owner = _owner.text.trim();
    if (pharmacy.isEmpty) {
      showMsg(context, 'د درملتون نوم ولیکئ.');
      return;
    }
    if (owner.isEmpty) {
      showMsg(context, 'د مالک نوم ولیکئ.');
      return;
    }
    setState(() => _saving = true);
    await Settings.save(pharmacy, owner);
    if (!mounted) return;
    setState(() => _saving = false);
    showMsg(context, 'تنظیمات خوندي شول.');
  }

  /// بیک اپ جوړ کړه — one JSON file with all data (never the PIN),
  /// shared via the phone share sheet (WhatsApp / Files).
  Future<void> _exportBackup() async {
    setState(() => _backupBusy = true);
    try {
      final file = await BackupService.createBackupFile();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'د جیلانزی درملتون بیک اپ',
        ),
      );
    } catch (_) {
      if (mounted) showMsg(context, 'بیک اپ جوړ نه سو. بیا هڅه وکړه.');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  /// بیک اپ بېرته راوړه — pick the backup file, validate it, warn,
  /// then replace all data in one transaction.
  Future<void> _restoreBackup() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    if (picked == null || picked.files.isEmpty) return; // user cancelled
    final path = picked.files.first.path;
    if (path == null) return;

    BackupData data;
    try {
      data = await BackupService.readBackupFile(path);
    } on BackupException catch (e) {
      if (mounted) showMsg(context, e.message);
      return;
    } catch (_) {
      if (mounted) {
        showMsg(context, 'دا فایل د بیک اپ فایل نه دی. سم فایل وټاکه.');
      }
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بیک اپ بېرته راوړه'),
        content: Text(
          'په دغه فایل کي: درمل ${data.count('medicines')}، '
          'خرڅلاو ${data.count('sales')}، '
          'پیرودونکي ${data.count('customers')}.\n\n'
          'اوسني معلومات به حذف سي او د بیک اپ معلومات به راسي. ډاډه يې؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('نه، مه کوه'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('هو، بېرته راوړه'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _backupBusy = true);
    try {
      await BackupService.restoreBackup(data);
    } catch (_) {
      // The restore runs in one transaction, so on any failure the
      // current data is still exactly as it was.
      if (mounted) {
        setState(() => _backupBusy = false);
        showMsg(context,
            'بیک اپ بېرته راوړل نه سو. اوسني معلومات هماغسي پاتي دي.');
      }
      return;
    }
    if (!mounted) return;
    _pharmacy.text = Settings.pharmacyName;
    _owner.text = Settings.ownerName;
    setState(() => _backupBusy = false);
    showMsg(context, 'بیک اپ بېرته راوړل سو — ټول معلومات تازه سول.');
    // Rebuild every tab with the restored data. This recreates this
    // screen too, so it must be the last step — nothing may use
    // context or setState after it.
    PharmacyDb.dataVersion.value++;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'د درملتون معلومات',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textWhite,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pharmacy,
          decoration: const InputDecoration(labelText: 'د درملتون نوم'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _owner,
          decoration: const InputDecoration(labelText: 'د مالک نوم'),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'پیسې (اسعار)',
                  style: TextStyle(color: AppColors.textWhite),
                ),
                Text(
                  'AFN — افغانۍ',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GoldButton(
          label: _saving ? 'خوندي کېږي...' : 'خوندي کول',
          onPressed: _saving ? null : _save,
        ),
        const SizedBox(height: 24),
        const Text(
          'د اپ قلف (PIN)',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textWhite,
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'اپ یوازي په ۴ عدده کوډ خلاصېږي. کوډ یوازې په دې تلیفون کې خوندي دی.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ),
        const SizedBox(height: 12),
        GoldButton(
          label: 'کوډ بدلول',
          onPressed: () async {
            final changed = await showChangePinDialog(context);
            if (!mounted) return;
            if (changed) showMsg(context, 'کوډ بدل سو.');
          },
        ),
        const SizedBox(height: 24),
        const Text(
          'بیک اپ (کاپي)',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textWhite,
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'د درملتون ټول معلومات — درمل، خرڅلاو، پورونه او پیرودونکي — په یوه فایل کي خوندي کړه او خپل واټساپ ته ولېږه. که ټیلیفون بدل سي یا معلومات ورک سي، هماغه فایل بېرته راوړه.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ),
        const SizedBox(height: 12),
        GoldButton(
          label: 'بیک اپ جوړ کړه',
          icon: Icons.backup,
          onPressed: _backupBusy ? null : _exportBackup,
        ),
        const SizedBox(height: 12),
        GoldButton(
          label: 'بیک اپ بېرته راوړه',
          icon: Icons.restore,
          onPressed: _backupBusy ? null : _restoreBackup,
        ),
        const SizedBox(height: 24),
        const Text(
          'د اپ جوړونکی',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textWhite,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.gold.withOpacity(0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.person,
                color: AppColors.gold,
                size: 24,
              ),
            ),
            title: const Text(
              'د اپ جوړونکی',
              style: TextStyle(
                color: AppColors.textWhite,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: const Text(
              'محمد زیارمل — اړیکې او خدمتونه',
              style: TextStyle(color: AppColors.textMuted),
            ),
            trailing: const Icon(
              Icons.chevron_left,
              color: AppColors.textMuted,
            ),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MakerScreen(),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'د اپ په اړه',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textWhite,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/images/app-logo.png',
                        width: 56,
                        height: 56,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Settings.pharmacyName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textWhite,
                            ),
                          ),
                          Text(
                            'مالک: ${Settings.ownerName}',
                            style: const TextStyle(
                              color: AppColors.gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'نسخه 1.0.0+3 • Offline Management',
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 4),
                const Text(
                  'ډیټا یوازې په دې تلیفون کې خوندي کېږي — اپ بې انټرنیټه هم کار کوي.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
