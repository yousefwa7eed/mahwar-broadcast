import 'dart:async';

import 'package:flutter/foundation.dart';

/// قفل إدخال واحد على مستوى التطبيق أثناء إجراء لا رجعة فيه على الطلب
/// (قبول/رفض عرض، إقرار، إلغاء، إتمام، بلاغ…).
///
/// الغرض: بعد ضغط الزر لا يفتح المستخدم شاشة أخرى ولا يكرر الإجراء بنقرة
/// ثانية قبل أن يصل رد الخادم — فيبقى قراره واحداً وواضحاً. القفل بصري فقط
/// (AbsorbPointer)؛ الإجراء نفسه لا يُلغى لو خرج من التطبيق.
class InputLock {
  InputLock._();

  static final InputLock instance = InputLock._();

  final ValueNotifier<bool> locked = ValueNotifier<bool>(false);

  /// سقف أمان: لو علّقت الشبكة نُفرج القفل ولا نترك التطبيق مقفولاً للأبد.
  /// لا يقطع الإجراء — فقط يعيد اللمسات.
  static const Duration safetyCap = Duration(seconds: 30);

  /// ينفّذ [action] تحت القفل. نداء متداخل أثناء القفل يمرّ بلا قفل جديد
  /// (القفل عدّاد منطقي واحد: أول من فتحه هو من يغلقه).
  Future<T> run<T>(Future<T> Function() action) async {
    if (locked.value) return action();
    locked.value = true;
    final cap = Timer(safetyCap, () => locked.value = false);
    try {
      return await action();
    } finally {
      cap.cancel();
      locked.value = false;
    }
  }

  /// للاختبارات فقط — إعادة الحالة بلا انتظار سقف الأمان.
  @visibleForTesting
  void reset() => locked.value = false;
}
