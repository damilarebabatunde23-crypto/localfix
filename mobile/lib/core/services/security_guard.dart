import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

class SecurityCheckResult {
  final bool blocked;
  final bool usbDebugging;
  final bool debuggerAttached;

  const SecurityCheckResult({
    required this.blocked,
    required this.usbDebugging,
    required this.debuggerAttached,
  });

  static const safe = SecurityCheckResult(
    blocked: false,
    usbDebugging: false,
    debuggerAttached: false,
  );
}

class SecurityGuardService {
  static const MethodChannel _channel =
      MethodChannel('com.localfix.security/check');

  static Future<SecurityCheckResult> check() async {
    // Only enforce in release builds so local development works normally.
    if (!kReleaseMode) return SecurityCheckResult.safe;
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('checkSecurity');
      if (res == null) return SecurityCheckResult.safe;
      final usb = res['usbDebugging'] == true;
      final dbg = res['debuggerAttached'] == true;
      final blocked = res['blocked'] == true || usb || dbg;
      return SecurityCheckResult(
        blocked: blocked,
        usbDebugging: usb,
        debuggerAttached: dbg,
      );
    } catch (_) {
      return SecurityCheckResult.safe;
    }
  }

  static Future<void> openDeveloperSettings() async {
    try {
      await _channel.invokeMethod('openDeveloperSettings');
    } catch (_) {}
  }
}

/// Blocks app access in release builds whenever USB Debugging or a debugger is active.
class SecurityGate extends StatefulWidget {
  final Widget child;
  const SecurityGate({super.key, required this.child});

  @override
  State<SecurityGate> createState() => _SecurityGateState();
}

class _SecurityGateState extends State<SecurityGate> with WidgetsBindingObserver {
  SecurityCheckResult _status = SecurityCheckResult.safe;
  bool _checking = kReleaseMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _runCheck();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _runCheck();
    }
  }

  Future<void> _runCheck() async {
    final result = await SecurityGuardService.check();
    if (!mounted) return;
    setState(() {
      _status = result;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        backgroundColor: Color(0xFF12161F),
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_status.blocked) {
      return Scaffold(
        backgroundColor: const Color(0xFF12161F),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFEF4444).withOpacity(0.5),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.security_rounded,
                    color: Color(0xFFEF4444),
                    size: 40,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Security Protection Active',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _status.debuggerAttached
                      ? 'An active debugger was detected. Disconnect the debugger and restart LocalFix to continue.'
                      : 'USB Debugging is currently turned ON on this device. To protect your LocalFix account, escrow wallet, and private data, please turn OFF USB Debugging in Developer Options.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB0BAC9),
                    fontSize: 14.5,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () => SecurityGuardService.openDeveloperSettings(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.settings_rounded, size: 20),
                    label: const Text(
                      'Open Developer Options',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _runCheck,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF2D3648)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'I Turned It Off — Re-check',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => SystemNavigator.pop(),
                  child: const Text(
                    'Close App',
                    style: TextStyle(color: Color(0xFF94A3B8)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return widget.child;
  }
}
