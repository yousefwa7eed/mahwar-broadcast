import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../auth/change_password_error.dart';
import '../constants/app_colors.dart';

/// ماذا يحدث للحساب في نهاية تدفق «قبل ما تمشي».
enum AccountExitMode { freeze, delete }

/// يعرض حوار رمز التحقق لإنهاء الجلسة (تجميد أو حذف). يعيد `true` عند نجاح
/// العملية (ليتولّى المستدعي التوجيه)، و`null` عند الإلغاء/الإغلاق.
Future<bool?> showAccountExitOtpDialog(
  BuildContext context, {
  required AuthService authService,
  required AccountExitMode mode,
  String? reasonCode,
  String? reasonText,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => AccountExitOtpDialog(
      authService: authService,
      mode: mode,
      reasonCode: reasonCode,
      reasonText: reasonText,
    ),
  );
}

/// حوار إتمام الخروج من الحساب — مشترك بين التجميد والحذف.
///
/// كل الحسابات هاتفية (دخول OTP بلا كلمة مرور)، فالتأكيد يتم برمز يُرسل إلى
/// رقم المستخدم نفسه: زر «إرسال رمز التحقق» ثم حقل الرمز ثم الزر النهائي.
/// التحقق النهائي من الرمز يقع على الخادم داخل `freeze-account` /
/// `delete-account`، ولا يُقبل مجرد إثبات العميل. الخدمة قابلة للحقن للاختبار.
class AccountExitOtpDialog extends StatefulWidget {
  const AccountExitOtpDialog({
    super.key,
    required this.authService,
    required this.mode,
    this.reasonCode,
    this.reasonText,
  });

  final AuthService authService;
  final AccountExitMode mode;
  final String? reasonCode;
  final String? reasonText;

  @override
  State<AccountExitOtpDialog> createState() => _AccountExitOtpDialogState();
}

class _AccountExitOtpDialogState extends State<AccountExitOtpDialog> {
  bool get _isFreeze => widget.mode == AccountExitMode.freeze;

  /// التجميد أحادي اللون — أسود معكوس في الفاتح وأبيض في الداكن — والحذف
  /// يبقى بعلمه الأحمر لأنه إجراء نهائي.
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _accent => _isFreeze
      ? (_isDark ? Colors.white : AppColors.lightTextPrimary)
      : AppColors.error;
  Color get _accentForeground =>
      _isFreeze && _isDark ? AppColors.darkBackground : Colors.white;

  static const int _codeLength = 6;
  static const int _resendSeconds = 60;

  final _codeController = TextEditingController();
  String? _errorText;
  bool _sendingOtp = false;
  bool _submitting = false;
  bool _codeSent = false;
  Timer? _ticker;
  int _cooldown = 0;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(_onCodeChanged);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _codeController.removeListener(_onCodeChanged);
    _codeController.dispose();
    super.dispose();
  }

  String get _phone => widget.authService.currentUser?.phone ?? '';

  /// يخفي أول أرقام الرقم ويكشف آخر أربعة — للعرض فقط، لا يُرسل شيء.
  ///
  /// العزل الاتجاهي (LRI/PDI) يُبقي «•••• ••• 5678» كوحدة واحدة داخل الجملة
  /// العربية؛ بدونه يتقدّم التشكيل الرقمي فتظهر «5678 •••• •••».
  String get _maskedPhone {
    final digits = _phone.replaceAll(RegExp(r'\D'), '');
    final masked = digits.length < 4
        ? '••••'
        : '•••• ••• ${digits.substring(digits.length - 4)}';
    return '\u2066$masked\u2069';
  }

  void _onCodeChanged() {
    if (!mounted) return;
    setState(() {
      if (_codeController.text.isNotEmpty) _errorText = null;
    });
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
      if (_cooldown == 0) {
        _ticker?.cancel();
        _ticker = null;
      }
    });
  }

  Future<void> _sendCode(AppLocalizations? l10n) async {
    if (_sendingOtp || _submitting) return;
    setState(() {
      _sendingOtp = true;
      _errorText = null;
    });
    try {
      await widget.authService.requestAccountOtp();
      if (!mounted) return;
      setState(() {
        _sendingOtp = false;
        _codeSent = true;
        _cooldown = _resendSeconds;
      });
      _startTicker();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendingOtp = false;
        _errorText = _mapError(e, l10n);
      });
    }
  }

  Future<void> _submit(AppLocalizations? l10n) async {
    if (_submitting || _sendingOtp) return;
    final otp = _codeController.text.trim();
    if (otp.length != _codeLength) {
      setState(
        () => _errorText =
            l10n?.deleteAccountOtpIncomplete ?? 'أدخل رمز التحقق المكوّن من 6 أرقام',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      if (_isFreeze) {
        await widget.authService.freezeAccount(
          otp: otp,
          reasonCode: widget.reasonCode,
          reasonText: widget.reasonText,
        );
      } else {
        await widget.authService.deleteAccount(
          otp: otp,
          reasonCode: widget.reasonCode,
          reasonText: widget.reasonText,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = _mapError(e, l10n);
      });
    }
  }

  String _mapError(Object error, AppLocalizations? l10n) {
    switch (deleteAccountErrorCode(error)) {
      case 'INVALID_OTP':
        return l10n?.deleteAccountInvalidOtp ??
            'رمز التحقق غير صحيح أو منتهي الصلاحية. اطلب رمزًا جديدًا.';
      case 'RATE_LIMITED':
        return l10n?.deleteAccountRateLimited ??
            'محاولات كثيرة في وقت قصير. حاول بعد قليل.';
      case 'PHONE_REQUIRED':
      case 'PHONE_VERIFICATION_UNAVAILABLE':
        return l10n?.deleteAccountPhoneMissing ??
            'لا يوجد رقم هاتف مرتبط بالحساب. تواصل مع الدعم لحذف الحساب.';
      case 'VERIFICATION_UNAVAILABLE':
        return l10n?.verificationUnavailable ??
            'تعذّر التحقق من الرمز دلوقتي. حاول تاني بعد شوية.';
      case 'ACTIVE_ORDER_EXISTS':
        return l10n?.freezeBlockedBody ??
            'عندك طلب لسه مخلصش — خلّصه الأول وبعدها تقدر تجمّد حسابك في أي وقت.';
      case 'ALREADY_FROZEN':
        return l10n?.freezeAlreadyFrozen ?? 'الحساب متجمّد بالفعل.';
      case 'INVALID_FREEZE_REASON':
        return l10n?.freezeInvalidReason ?? 'السبب المختار غير صالح.';
      case 'FREEZE_REASON_TOO_LONG':
        return l10n?.freezeReasonTooLong ?? 'تفاصيل السبب طويلة أكثر من اللازم.';
      case 'NO_SESSION':
        return l10n?.sessionExpired ?? 'انتهت الجلسة. سجّل الدخول من جديد.';
    }
    return _isFreeze
        ? (l10n?.freezeFailed ?? 'تعذّر تجميد الحساب. حاول مرة أخرى.')
        : (l10n?.deleteAccountFailed ?? 'تعذّر حذف الحساب. حاول مرة أخرى.');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final fieldBg = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bodyColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final hintColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final busy = _sendingOtp || _submitting;

    final prompt = _codeSent
        ? (l10n?.deleteAccountOtpSentTo(_maskedPhone) ??
            'أدخل الرمز المكوّن من 6 أرقام المرسل إلى $_maskedPhone')
        : (_isFreeze
            ? (l10n?.freezeOtpPrompt ??
                'لتأكيد التجميد سنرسل رمز تحقق إلى رقم هاتفك المسجّل.')
            : (l10n?.deleteAccountOtpPrompt ??
                'لتأكيد الحذف سنرسل رمز تحقق إلى رقم هاتفك المسجّل.'));

    final cancelButton = TextButton(
      onPressed: busy ? null : () => Navigator.pop(context),
      style: TextButton.styleFrom(
        foregroundColor: hintColor,
        disabledForegroundColor: hintColor.withValues(alpha: 0.5),
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        l10n?.cancel ?? 'إلغاء',
        style: const TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    final mainButton = TextButton(
      onPressed: busy
          ? null
          : () => _codeSent ? _submit(l10n) : _sendCode(l10n),
      style: TextButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: _accentForeground,
        disabledBackgroundColor: _accent.withValues(alpha: 0.45),
        disabledForegroundColor: _accentForeground,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: busy
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _accentForeground,
              ),
            )
          : Text(
              _codeSent
                  ? (_isFreeze
                      ? (l10n?.freezeSubmit ?? 'تجميد الحساب')
                      : (l10n?.delete ?? 'حذف'))
                  : (l10n?.deleteAccountSendOtp ?? 'إرسال رمز التحقق'),
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
              ),
            ),
    );

    return AlertDialog(
      backgroundColor: surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titlePadding: const EdgeInsets.fromLTRB(18, 18, 10, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              _isFreeze ? Icons.pause_rounded : Icons.delete_outline_rounded,
              size: 22,
              color: _accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isFreeze
                  ? (l10n?.freezeAccountTitle ?? 'تجميد الحساب مؤقتًا')
                  : (l10n?.deleteAccount ?? 'حذف الحساب'),
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: bodyColor,
              ),
            ),
          ),
          IconButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, size: 20),
            color: hintColor,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isFreeze
                ? (l10n?.freezeOtpIntro ??
                    'حسابك هيتجمّد ومش هيظهر في القوائم لحد ما ترجع. بياناتك وتقييماتك وتاريخك هتفضل محفوظة، وتقدر ترجع في أي وقت بنفس الرقم.')
                : (l10n?.deleteAccountConfirm ??
                    'هل أنت متأكد من حذف حسابك نهائياً؟ لن تتمكن من استعادته.'),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5,
              height: 1.7,
              color: bodyColor,
            ),
          ),
          if (!_codeSent && _phone.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
              decoration: BoxDecoration(
                color: fieldBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.phone_iphone_rounded,
                    size: 18,
                    color: hintColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _maskedPhone,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.4,
                        color: bodyColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            prompt,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              height: 1.6,
              color: hintColor,
            ),
          ),
          if (_codeSent) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _codeController,
              enabled: !busy,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(_codeLength),
              ],
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 22,
                letterSpacing: 8,
                fontWeight: FontWeight.bold,
                color: bodyColor,
              ),
              decoration: InputDecoration(
                labelText: l10n?.deleteAccountOtpLabel ?? 'رمز التحقق',
                prefixIcon: Icon(
                  Icons.password_rounded,
                  size: 20,
                  color: hintColor,
                ),
                errorText: _errorText,
                errorMaxLines: 3,
                filled: true,
                fillColor: fieldBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: _accent, width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _cooldown > 0
                  ? Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 4, 0),
                      child: Text(
                        l10n?.resendCodeIn(_cooldown) ??
                            'إعادة الإرسال بعد $_cooldown ثانية',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: hintColor,
                        ),
                      ),
                    )
                  : TextButton(
                      onPressed: busy ? null : () => _sendCode(l10n),
                      style: TextButton.styleFrom(
                        foregroundColor: _accent,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(
                        l10n?.resendCode ?? 'إعادة إرسال الرمز',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            ),
          ] else if (_errorText != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorText!,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                height: 1.5,
                color: AppColors.error,
              ),
            ),
          ],
        ],
      ),
      actions: [
        Row(
          children: [
            Expanded(child: cancelButton),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: mainButton),
          ],
        ),
      ],
    );
  }
}
