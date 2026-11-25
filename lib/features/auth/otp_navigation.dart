import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_cubit.dart';
import '../../core/auth/home_route.dart';
import '../../core/auth/otp_error_mapper.dart';
import '../../core/auth/phone_utils.dart';
import '../../core/auth/provider_onboarding_store.dart';
import '../../core/config/app_config.dart';
import '../../l10n/app_localizations.dart';
import 'widgets/error_dialog.dart';

/// قبل توجيه المستخدم للرئيسية بعد التسجيل، يربط رقم هاتفه بالحساب (يرسل
/// GoTrue كود OTP تلقائيًا) ويعرض شاشة التحقق. في وضع التطوير مع
/// [AppConfig.otpBypass] يقفز مباشرة للرئيسية.
Future<void> continueToPhoneVerification(
  BuildContext context,
  String role,
  String? phone,
) async {
  final cubit = context.read<AuthCubit>();

  if (AppConfig.otpBypass) {
    await _markProviderOnboardingPending(cubit, role);
    final homeRoute = homeRouteForRole(role);
    if (homeRoute != null && context.mounted) context.go(homeRoute);
    return;
  }

  final normalized = phone == null || phone.isEmpty ? '' : PhoneUtils.normalize(phone);
  if (normalized.isEmpty) {
    // لا يوجد رقم للتفعيل — لا نحجب المستخدم عن التطبيق.
    await _markProviderOnboardingPending(cubit, role);
    final homeRoute = homeRouteForRole(role);
    if (homeRoute != null && context.mounted) context.go(homeRoute);
    return;
  }

  final l10n = AppLocalizations.of(context);
  try {
    await cubit.attachPhone(normalized);
  } catch (e) {
    if (!context.mounted) return;
    showErrorDialog(context, mapOtpError(e, l10n));
    return;
  }

  await _markProviderOnboardingPending(cubit, role);

  if (!context.mounted) return;
  context.push('/otp-verify?mode=signup&phone=$normalized&role=$role');
}

/// تسجيل مزوّد جديد يمرّ أولًا بإعداد ساعات العمل ومراجعة بياناته قبل الرئيسية.
/// (حساب السائق ليس مزوّدًا، والحساب القائم لا يُمسّ: العلامة تُكتب هنا فقط
/// عند التسجيل.)
Future<void> _markProviderOnboardingPending(
  AuthCubit cubit,
  String role,
) async {
  if (role != 'provider') return;
  final userId = cubit.currentUserId;
  if (userId == null) return;
  await ProviderOnboardingStore.instance.markPending(userId);
}