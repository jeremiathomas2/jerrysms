import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_data.dart';
import '../services/biometric_service.dart';
import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'glass_card.dart';

/// Gates the app behind the lock screen whenever [AppData.appLock] is enabled.
///
/// Locks on cold start and whenever the app returns from the background, and
/// unlocks via the PIN or — when enabled and supported — the device biometric
/// prompt.
class AppLockGate extends StatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final AppData data = AppData.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (data.appLock && data.hasAppLockPin) {
      data.locked.value = true;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      data.lockNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: data.locked,
      builder: (context, locked, child) {
        return Stack(
          children: [
            child!,
            if (locked) const Positioned.fill(child: LockScreen()),
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// Numeric PIN lock screen with optional biometric unlock.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  static const int _pinLength = 4;
  final AppData data = AppData.instance;
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  bool _error = false;
  bool _biometricChecked = false;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onChanged);
    _checkBiometric();
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onChanged);
    _shake.dispose();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _checkBiometric() async {
    if (!data.biometric) return;
    final available = await BiometricService.isAvailable();
    if (!mounted) return;
    setState(() {
      _biometricChecked = true;
      _biometricAvailable = available;
    });
    if (available) _tryBiometric();
  }

  Future<void> _tryBiometric() async {
    final ok = await BiometricService.authenticate();
    if (ok && mounted) {
      HapticFeedback.lightImpact();
      data.unlock();
    }
  }

  void _onChanged() {
    if (_error) setState(() => _error = false);
    if (_ctrl.text.length == _pinLength) _submit();
  }

  void _submit() {
    if (data.verifyPin(_ctrl.text)) {
      HapticFeedback.lightImpact();
      data.unlock();
      return;
    }
    HapticFeedback.mediumImpact();
    _shake.forward(from: 0);
    setState(() {
      _error = true;
      _ctrl.clear();
    });
  }

  void _key(String v) {
    if (_ctrl.text.length >= _pinLength) return;
    HapticFeedback.selectionClick();
    _ctrl.text = _ctrl.text + v;
  }

  void _backspace() {
    if (_ctrl.text.isEmpty) return;
    HapticFeedback.selectionClick();
    _ctrl.text = _ctrl.text.substring(0, _ctrl.text.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return Material(
      color: context.cSurface.o(0.92),
      child: SafeArea(
        // Scroll-safe: the PIN pad fits short/landscape viewports instead of
        // overflowing the fixed column.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                          color: context.cAccent, shape: BoxShape.circle),
                      child: const Icon(Icons.lock_rounded,
                          color: Colors.white, size: 32),
                    ),
                    const SizedBox(height: 18),
                    Text('JerrySMS is locked',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: context.cTxt)),
                    const SizedBox(height: 6),
                    Text(
                        _error
                            ? 'Incorrect PIN, try again'
                            : 'Enter your 4-digit PIN',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: _error ? kFailRed : context.cSoft)),
                    const SizedBox(height: 24),
                    AnimatedBuilder(
                      animation: _shake,
                      builder: (context, child) {
                        final t = _shake.value;
                        final dx = _shake.isAnimating
                            ? (1 - t) * 10 * ((t * 8).floor().isEven ? 1 : -1)
                            : 0.0;
                        return Transform.translate(
                            offset: Offset(dx, 0), child: child);
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_pinLength, (i) {
                          final filled = i < _ctrl.text.length;
                          return AnimatedContainer(
                            duration:
                                reduceMotion ? Duration.zero : AppMotion.micro,
                            margin: const EdgeInsets.symmetric(horizontal: 9),
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  filled ? context.cAccent : Colors.transparent,
                              border: Border.all(
                                  color: _error
                                      ? kFailRed
                                      : (filled
                                          ? context.cAccent
                                          : context.cFaint),
                                  width: 1.6),
                            ),
                          );
                        }),
                      ),
                    ),
                    const Spacer(flex: 2),
                    _keypad(),
                    const SizedBox(height: 12),
                    if (data.biometric &&
                        _biometricChecked &&
                        _biometricAvailable)
                      TextButton.icon(
                        onPressed: _tryBiometric,
                        icon: Icon(Icons.fingerprint_rounded,
                            color: context.cTxt),
                        label: Text('Unlock with biometrics',
                            style: TextStyle(color: context.cTxt)),
                      )
                    else
                      const SizedBox(height: 40),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keypad() {
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: GlassCard(
          radius: 22,
          opacity: 0.6,
          blur: 0,
          padding: EdgeInsets.zero,
          onTap: onTap,
          child: SizedBox(
            width: 68,
            height: 60,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 24, color: context.cTxt)
                  : Text(label,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: context.cTxt)),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final d in row) key(d, onTap: () => _key(d))],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 80, height: 72),
            key('0', onTap: () => _key('0')),
            key('', icon: Icons.backspace_rounded, onTap: _backspace),
          ],
        ),
      ],
    );
  }
}
