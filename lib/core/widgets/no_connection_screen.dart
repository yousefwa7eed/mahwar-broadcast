import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../services/connectivity_service.dart';

/// شاشة «لا يوجد اتصال» كاملة: تُعرض فوق أي شاشة عبر [ConnectionGate] وتختفي
/// تلقائيًا عند عودة الشبكة. زر «أعد المحاولة» يجري فحصًا طازجًا.
class NoConnectionScreen extends StatelessWidget {
  const NoConnectionScreen({
    super.key,
    this.onRetry,
    this.isRetrying = false,
  });

  final VoidCallback? onRetry;
  final bool isRetrying;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/no_connection.gif',
                  width: 240,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.wifi_off_rounded,
                    size: 96,
                    color: Color(0xFFBDBDBD),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n?.noConnectionTitle ?? 'لا يوجد اتصال',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n?.noConnectionBody ??
                      'اتأكد من الواي فاي أو بيانات الموبايل، وجرّب تاني.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    height: 1.6,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: 230,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isRetrying ? null : onRetry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2B2B2B),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFF2B2B2B),
                      disabledForegroundColor: Colors.white70,
                      elevation: 0,
                      side: const BorderSide(color: Colors.white, width: 3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: isRetrying
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            l10n?.retryNow ?? 'أعد المحاولة',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// بوابة الاتصال: تراقب تغيّرات الشبكة وتضع [NoConnectionScreen] فوق كل
/// الشاشات عند الانقطاع، ثم ترفعها عند العودة. تُركَّب داخل
/// `MaterialApp.builder` فتغطي المسارات والحوارات.
class ConnectionGate extends StatefulWidget {
  final Widget child;

  const ConnectionGate({super.key, required this.child});

  @override
  State<ConnectionGate> createState() => _ConnectionGateState();
}

class _ConnectionGateState extends State<ConnectionGate> {
  StreamSubscription<bool>? _sub;
  bool _offline = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _sub = ConnectivityService.instance.changes().listen((online) {
      if (!mounted) return;
      final offline = !online;
      if (offline == _offline) return;
      setState(() => _offline = offline);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _retry() async {
    if (_checking) return;
    setState(() => _checking = true);
    final online = await ConnectivityService.instance.recheck();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _offline = !online;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !_offline,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _offline
                  ? NoConnectionScreen(
                      isRetrying: _checking,
                      onRetry: _retry,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}
