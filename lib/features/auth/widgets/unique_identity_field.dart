import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/auth/auth_cubit.dart';
import '../../../core/auth/availability_check_guard.dart';
import '../../../core/auth/national_id_utils.dart';
import '../../../core/auth/phone_utils.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

enum SignupIdentityKind { phone, nationalId }

/// حقل هوية يفحص تفرّده على الخادم بمجرد اكتمال الرقم، ويظهر النتيجة تحت
/// الحقل ويمنع الإرسال لو كانت مسجّلة.
///
/// لماذا الفحص وقت الكتابة: GoTrue (مع هيدر الإصدار) يستبدل أخطاء
/// trigger handle_new_user برسالة 500 "Database error saving new user"، فلا
/// يعرف التطبيق أن NATIONAL_ID_EXISTS هو سبب الرفض. الفحص خادمي صريح يعطي
/// حقلًا محددًا — وتبقى قيود التفرّد في قاعدة البيانات خط الدفاع الأخير.
///
/// فشل الفحص (شبكة/حدّ معدّل) لا يحجب التسجيل: يعود الحقل لحالته الطبيعية
/// ويبقى رفض الخادم عند الإرسال هو الفيصل.
class UniqueIdentityField extends StatefulWidget {
  const UniqueIdentityField({
    super.key,
    required this.controller,
    required this.kind,
    required this.decoration,
    this.validator,
    this.keyboardType,
    this.textDirection,
    this.inputFormatters,
    this.maxLength,
    this.autovalidateMode,
  });

  final TextEditingController controller;
  final SignupIdentityKind kind;
  final InputDecoration decoration;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final AutovalidateMode? autovalidateMode;

  @override
  State<UniqueIdentityField> createState() => _UniqueIdentityFieldState();
}

enum _CheckState { idle, checking, available, taken }

class _UniqueIdentityFieldState extends State<UniqueIdentityField> {
  static const Duration _debounceDelay = Duration(milliseconds: 450);

  Timer? _debounce;
  _CheckState _state = _CheckState.idle;
  String? _checkedValue;
  int _sequence = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  String _normalized(String raw) => widget.kind == SignupIdentityKind.phone
      ? PhoneUtils.normalize(raw.trim())
      : NationalIdUtils.normalize(raw.trim());

  bool _isComplete(String value) => widget.kind == SignupIdentityKind.phone
      ? PhoneUtils.isValidEgyptianMobile(value)
      : NationalIdUtils.isValid(value);

  void _onChanged(String raw) {
    _debounce?.cancel();
    if (_state != _CheckState.idle || _checkedValue != null) {
      setState(() {
        _state = _CheckState.idle;
        _checkedValue = null;
      });
    }
    final normalized = _normalized(raw);
    if (!_isComplete(normalized)) return;
    _debounce = Timer(_debounceDelay, () => _check(normalized));
  }

  Future<void> _check(String value) async {
    final seq = ++_sequence;
    if (!mounted) return;
    setState(() => _state = _CheckState.checking);

    try {
      final cubit = context.read<AuthCubit>();
      final available = widget.kind == SignupIdentityKind.phone
          ? await AvailabilityCheckGuard.instance.isPhoneAvailable(
              value,
              cubit.isSignupPhoneAvailable,
            )
          : await AvailabilityCheckGuard.instance.nationalIdAvailable(
              value,
              cubit.isNationalIdAvailable,
            );
      if (!mounted || seq != _sequence) return;
      setState(() {
        _state = available ? _CheckState.available : _CheckState.taken;
        _checkedValue = value;
      });
    } catch (_) {
      if (!mounted || seq != _sequence) return;
      setState(() {
        _state = _CheckState.idle;
        _checkedValue = null;
      });
    }
  }

  String _takenMessage(AppLocalizations? l10n) {
    if (widget.kind == SignupIdentityKind.phone) {
      return l10n?.signupDuplicatePhone ?? 'رقم الهاتف مسجّل بالفعل';
    }
    return l10n?.signupDuplicateNationalId ?? 'الرقم القومي مسجّل بالفعل';
  }

  String _availableMessage(AppLocalizations? l10n) {
    if (widget.kind == SignupIdentityKind.phone) {
      return l10n?.signupPhoneAvailable ?? 'رقم الهاتف متاح للتسجيل';
    }
    return l10n?.signupNationalIdAvailable ?? 'الرقم القومي متاح';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final String? helperText;
    final Color? helperColor;
    switch (_state) {
      case _CheckState.idle:
        helperText = null;
        helperColor = null;
      case _CheckState.checking:
        helperText = l10n?.signupChecking ?? 'جارٍ التحقق…';
        helperColor = AppColors.orangePrimary;
      case _CheckState.available:
        helperText = _availableMessage(l10n);
        helperColor = AppColors.success;
      case _CheckState.taken:
        helperText = _takenMessage(l10n);
        helperColor = AppColors.error;
    }

    final decoration = _state == _CheckState.idle
        ? widget.decoration
        : widget.decoration.copyWith(
            helperText: helperText,
            helperMaxLines: 3,
            helperStyle: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              height: 1.3,
              color: helperColor,
            ),
          );

    return TextFormField(
      controller: widget.controller,
      keyboardType: widget.keyboardType,
      textDirection: widget.textDirection,
      inputFormatters: widget.inputFormatters,
      maxLength: widget.maxLength,
      autovalidateMode: widget.autovalidateMode,
      decoration: decoration,
      onChanged: _onChanged,
      validator: (value) {
        final base = widget.validator?.call(value);
        if (base != null) return base;
        if (_state == _CheckState.taken &&
            _checkedValue != null &&
            _normalized(value ?? '') == _checkedValue) {
          return _takenMessage(l10n);
        }
        return null;
      },
    );
  }
}
