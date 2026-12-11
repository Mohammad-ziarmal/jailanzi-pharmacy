// د اپ جوړونکی — محمد زیارمل.
// عکس: د هلمند کتابتون اپ د جوړونکي پاڼې هماغه عکس
// (assets/images/creator-photo.jpg) — اصلي څېره نه ده بدله سوې.
// اړیکې د ټپ کولو وړ دي: ټیلیفون → ډایل، واټساپ → چټ، ایمیل → میل.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';

class MakerScreen extends StatelessWidget {
  const MakerScreen({super.key});

  Future<void> _open(BuildContext context, Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('دا لینک خلاص نه سو.'),
          backgroundColor: AppColors.card,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _contactRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Uri uri,
  }) {
    return Card(
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.gold.withOpacity(0.18),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.gold, size: 24),
        ),
        title: Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            color: AppColors.textWhite,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
          textDirection: TextDirection.ltr,
        ),
        trailing: const Icon(
          Icons.open_in_new,
          color: AppColors.textMuted,
          size: 20,
        ),
        onTap: () => _open(context, uri),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('د اپ جوړونکی'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold, width: 3),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/creator-photo.jpg',
                  width: 150,
                  height: 150,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'محمد زیارمل',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textWhite,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'د اپ جوړونکی',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: AppColors.gold,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          _contactRow(
            context,
            icon: Icons.phone,
            label: 'ټیلیفون',
            value: '0700979657',
            uri: Uri.parse('tel:0700979657'),
          ),
          const SizedBox(height: 12),
          _contactRow(
            context,
            icon: Icons.chat_bubble,
            label: 'واټساپ',
            value: '0700979657',
            uri: Uri.parse('https://wa.me/93700979657'),
          ),
          const SizedBox(height: 12),
          _contactRow(
            context,
            icon: Icons.email,
            label: 'ایمیل',
            value: 'ziarmalsahabmohammadullah@gmail.com',
            uri: Uri.parse('mailto:ziarmalsahabmohammadullah@gmail.com'),
          ),
          const SizedBox(height: 24),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ستاسو لپاره سافټویر جوړوم',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'که غواړئ د خپل شرکت لپاره ډیجیټل سافټویر ولرئ، زه یې درته جوړوم:\n'
                    '– د دوکان لپاره\n'
                    '– د دواخانې لپاره\n'
                    '– د مکتب لپاره\n'
                    '– د سنټر لپاره\n'
                    '– او هر بل کار لپاره\n'
                    '\n'
                    'آنلاین که آف‌لاین — فرق نه کوي.',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textWhite,
                      height: 1.7,
                    ),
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
