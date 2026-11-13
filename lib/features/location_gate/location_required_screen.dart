import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_cubit.dart';
import '../../core/auth/role_gate.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/location_gate_service.dart';
import '../../core/services/location_service.dart';
import '../../l10n/app_localizations.dart';

/// شاشة بوابة الموقع: تمنع استخدام التطبيق بعد الدخول حتى تُفعَّل خدمة
/// الموقع ويُمنح الإذن. تتحقّق كل ثانيتين وتُكمل تلقائياً للرئيسية لحظة
/// السماح، فلا يضطر المستخدم للرجوع يدوياً.
class LocationRequiredScreen extends StatefulWidget {
  const LocationRequiredScreen({super.key});

  @override
  State<LocationRequiredScreen> createState() => _LocationRequiredScreenState();
}

class _LocationRequiredScreenState extends State<LocationRequiredScreen> {
  final LocationGateService _gate = LocationGateService.instance;

  LocationGateStatus _status = LocationGateStatus.unknown;
  Timer? _poll;
  bool _acting = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _check(continueWhenAllowed: true);
    _poll = Timer.periodic(const Duration(seconds: 2), (_) {
      _check(continueWhenAllowed: true);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _check({bool continueWhenAllowed = false}) async {
    final status = await _gate.refresh();
    if (!mounted) return;
    if (status != _status) setState(() => _status = status);
    if (continueWhenAllowed && status == LocationGateStatus.allowed) {
      await _continueToHome();
    }
  }

  Future<void> _continueToHome() async {
    if (_leaving || !mounted) return;
    _leaving = true;
    _poll?.cancel();
    final cubit = context.read<AuthCubit>();
    var role = cubit.cachedRole;
    if (role == null) {
      try {
        role = await cubit.resolveCurrentRole();
      } catch (_) {
        role = null;
      }
    }
    if (!mounted) return;
    final homeRoute = AppRole.tryParse(role)?.homeRoute ?? '/select-user-type';
    context.go(homeRoute);
  }

  Future<void> _openLocationSettings() async {
    setState(() => _acting = true);
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {
      // لا شيء: زر «تحقّق مرة أخرى» يبقى متاحاً.
    }
    if (mounted) {
      setState(() => _acting = false);
      await _check(continueWhenAllowed: true);
    }
  }

  Future<void> _openAppSettings() async {
    setState(() => _acting = true);
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
    if (mounted) {
      setState(() => _acting = false);
      await _check(continueWhenAllowed: true);
    }
  }

  /// طلب الإذن عبر المسار المعتاد في [LocationService] ثم إعادة الفحص.
  Future<void> _requestPermission() async {
    setState(() => _acting = true);
    try {
      await LocationService.instance.getCurrentPosition(forceRefresh: true);
    } catch (_) {}
    if (mounted) {
      setState(() => _acting = false);
      await _check(continueWhenAllowed: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final (title, body, actionLabel, action) = switch (_status) {
      LocationGateStatus.serviceOff => (
          l10n?.locationGateTitle ?? 'فعّل خدمة الموقع للمتابعة',
          l10n?.locationGateBodyServiceOff ??
              'تطبيق محور يحتاج موقعك ليربطك بأقرب مزوّد ويتيح متابعة وصوله إليك. فعّل خدمة الموقع من إعدادات الجهاز ثم عُد.',
          l10n?.locationGateOpenSettings ?? 'فتح إعدادات الموقع',
          _openLocationSettings,
        ),
      LocationGateStatus.permissionDeniedForever => (
          l10n?.locationGateTitle ?? 'فعّل خدمة الموقع للمتابعة',
          l10n?.locationGateBodyDeniedForever ??
              'إذن الموقع مرفوض لهذا التطبيق. افتح إعدادات التطبيق وفعّل «الموقع» ثم عُد.',
          l10n?.locationGateOpenAppSettings ?? 'فتح إعدادات التطبيق',
          _openAppSettings,
        ),
      LocationGateStatus.permissionDenied => (
          l10n?.locationGateTitle ?? 'فعّل خدمة الموقع للمتابعة',
          l10n?.locationGateBodyPermission ??
              'لمنح التطبيق إذن الوصول لموقعك اضغط «السماح بالموقع»، ثم وافق على طلب النظام.',
          l10n?.locationGateAllow ?? 'السماح بالموقع',
          _requestPermission,
        ),
      _ => (
          l10n?.locationGateTitle ?? 'فعّل خدمة الموقع للمتابعة',
          l10n?.locationGateChecking ?? 'جارٍ التحقق من الموقع…',
          l10n?.locationGateRetry ?? 'تحقّق مرة أخرى',
          () => _check(continueWhenAllowed: true),
        ),
    };

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.orangePrimary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    size: 44,
                    color: AppColors.orangePrimary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    height: 1.6,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _acting ? null : action,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orangePrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      actionLabel,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _acting
                      ? null
                      : () => _check(continueWhenAllowed: true),
                  style: TextButton.styleFrom(
                    foregroundColor: secondary,
                  ),
                  child: Text(
                    l10n?.locationGateRetry ?? 'تحقّق مرة أخرى',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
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
