// د اپ قلف — ۴ عدده PIN.
// PIN یوازې په تلیفون کې خوندي کېږي (SharedPreferences) — هېڅ سرور،
// هېڅ انټرنیټ نشته. د اپ له نوي کېدو وروسته په لومړي خلاصېدو کې کوډ
// ټاکل کېږي؛ له هغه وروسته هر ځل اپ خلاصېږي، لومړی PIN غوښتل کېږي.
// ۵ غلط PIN → یو دقیقه انتظار.

import 'dart:async';
import 'package:flutter/material.dart';
import '../db.dart';
import '../theme.dart';

// ------------------------------------------------------------------ keypad
/// A simple 4-digit PIN pad: dots + numeric keys (1-9, 0, backspace).
/// Calls [onChanged] with the current digits (max 4).
class PinPad extends StatelessWidget {
  final String digits;
  final bool enabled;
  final ValueChanged<String> onChanged;

  const PinPad({
    required this.digits,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  void _press(String d) {
    if (!enabled) return;
    if (digits.length >= 4) return;
    onChanged(digits + d);
  }

  void _backspace() {
    if (!enabled) return;
    if (digits.isEmpty) return;
    onChanged(digits.substring(0, digits.length - 1));
  }

  Widget _key(String label, {VoidCallback? onTap, IconData? icon}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1.5,
            ),
            color: AppColors.card,
          ),
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, color: AppColors.textWhite, size: 26)
              : Text(
                  label,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textWhite,
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 4 dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) {
            final filled = i < digits.length;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.gold : Colors.transparent,
                border: Border.all(
                  color: filled ? AppColors.gold : AppColors.textMuted,
                  width: 2,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 32),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _key('۱', onTap: () => _press('1')),
            const SizedBox(width: 20),
            _key('۲', onTap: () => _press('2')),
            const SizedBox(width: 20),
            _key('۳', onTap: () => _press('3')),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _key('۴', onTap: () => _press('4')),
            const SizedBox(width: 20),
            _key('۵', onTap: () => _press('5')),
            const SizedBox(width: 20),
            _key('۶', onTap: () => _press('6')),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _key('۷', onTap: () => _press('7')),
            const SizedBox(width: 20),
            _key('۸', onTap: () => _press('8')),
            const SizedBox(width: 20),
            _key('۹', onTap: () => _press('9')),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76),
            const SizedBox(width: 20),
            _key('۰', onTap: () => _press('0')),
            const SizedBox(width: 20),
            _key('', icon: Icons.backspace_outlined, onTap: _backspace),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ lock screen
/// Full-screen PIN gate. Two modes:
/// - setup: user picks a 4-digit PIN, then re-enters it to confirm.
/// - unlock: user enters the saved PIN (5 wrong tries -> 1 minute lock).
/// [onUnlocked] runs when the gate opens, with the lock screen's own
/// context (so it can navigate); the screen cannot be dismissed
/// with the back button.
class PinLockScreen extends StatefulWidget {
  final bool setup;
  final void Function(BuildContext context) onUnlocked;

  const PinLockScreen({
    required this.setup,
    required this.onUnlocked,
    super.key,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _digits = '';
  String _firstPin = '';
  bool _confirming = false; // setup mode: second entry
  String _error = '';
  int _failed = 0;
  DateTime? _lockedUntil;
  Timer? _timer;
  int _secondsLeft = 0;

  bool get _locked =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startLockout() {
    setState(() {
      _lockedUntil = DateTime.now().add(const Duration(seconds: 60));
      _secondsLeft = 60;
      _failed = 0;
      _error = '';
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = _lockedUntil!.difference(DateTime.now()).inSeconds;
      if (left <= 0) {
        t.cancel();
        if (mounted) {
          setState(() {
            _lockedUntil = null;
            _secondsLeft = 0;
            _digits = '';
          });
        }
      } else if (mounted) {
        setState(() => _secondsLeft = left);
      }
    });
  }

  Future<void> _onDigits(String digits) async {
    setState(() {
      _digits = digits;
      _error = '';
    });
    if (digits.length < 4) return;

    if (widget.setup) {
      if (!_confirming) {
        // First entry saved; ask for confirmation.
        setState(() {
          _firstPin = digits;
          _confirming = true;
          _digits = '';
        });
      } else if (digits == _firstPin) {
        await Settings.setPin(digits);
        if (!mounted) return;
        widget.onUnlocked(context);
      } else {
        setState(() {
          _error = 'کوډونه سره نه یو شان دي — بیا یې ولیکه.';
          _firstPin = '';
          _confirming = false;
          _digits = '';
        });
      }
      return;
    }

    // Unlock mode.
    if (digits == Settings.pin) {
      widget.onUnlocked(context);
    } else {
      _failed++;
      if (_failed >= 5) {
        _startLockout();
        setState(() => _digits = '');
      } else {
        setState(() {
          _error = 'کوډ سم نه دی — بیا یې هڅه وکړه.';
          _digits = '';
        });
      }
    }
  }

  String get _title {
    if (widget.setup) {
      return _confirming ? 'کوډ بیا ولیکه' : '۴ عدده کوډ وټاکه';
    }
    return 'کوډ ولیکه';
  }

  String get _subtitle {
    if (widget.setup) {
      return _confirming
          ? 'د تایید لپاره هماغه کوډ بیا ولیکه.'
          : 'دا کوډ به هر ځل د اپ د خلاصېدو پر مهال وغوښتل سي.';
    }
    return 'د اپ د خلاصېدو لپاره خپل ۴ عدده کوډ ولیکه.';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              children: [
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/images/app-logo.png',
                    width: 96,
                    height: 96,
                  ),
                ),
                const SizedBox(height: 20),
                const Icon(
                  Icons.lock,
                  color: AppColors.gold,
                  size: 34,
                ),
                const SizedBox(height: 12),
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textWhite,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 28),
                PinPad(
                  digits: _digits,
                  enabled: !_locked,
                  onChanged: _onDigits,
                ),
                const SizedBox(height: 20),
                if (_locked)
                  Text(
                    'یو دقیقه انتظار وکړه — $_secondsLeft ثانیې پاته دي.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.amber,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  )
                else if (_error.isNotEmpty)
                  Text(
                    _error,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                if (!widget.setup) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'کوډ په یاد ولرئ — د هېرولو په صورت کې یې بېرته خلاصول نه سي کېږي.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ change PIN
/// Change-PIN dialog (from Settings): old PIN -> new PIN -> confirm new PIN.
/// Returns true when the PIN was changed.
Future<bool> showChangePinDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const _ChangePinDialog(),
  );
  return result ?? false;
}

class _ChangePinDialog extends StatefulWidget {
  const _ChangePinDialog();

  @override
  State<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<_ChangePinDialog> {
  // 0 = old PIN, 1 = new PIN, 2 = confirm new PIN
  int _step = 0;
  String _digits = '';
  String _newPin = '';
  String _error = '';

  String get _title {
    switch (_step) {
      case 0:
        return 'زوړ کوډ ولیکه';
      case 1:
        return 'نوی کوډ وټاکه';
      default:
        return 'نوی کوډ بیا ولیکه';
    }
  }

  Future<void> _onDigits(String digits) async {
    setState(() {
      _digits = digits;
      _error = '';
    });
    if (digits.length < 4) return;

    if (_step == 0) {
      if (digits == Settings.pin) {
        setState(() {
          _step = 1;
          _digits = '';
        });
      } else {
        setState(() {
          _error = 'زوړ کوډ سم نه دی.';
          _digits = '';
        });
      }
    } else if (_step == 1) {
      setState(() {
        _newPin = digits;
        _step = 2;
        _digits = '';
      });
    } else {
      if (digits == _newPin) {
        await Settings.setPin(digits);
        if (!mounted) return;
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _error = 'کوډونه سره نه یو شان دي — بیا یې ولیکه.';
          _newPin = '';
          _step = 1;
          _digits = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PinPad(
              digits: _digits,
              enabled: true,
              onChanged: _onDigits,
            ),
            const SizedBox(height: 12),
            if (_error.isNotEmpty)
              Text(
                _error,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('لغوه کول'),
        ),
      ],
    );
  }
}
