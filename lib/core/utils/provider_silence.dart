/// حدود "صمت المزوّد" أثناء الطلب المؤكَّد — منطق نقي قابل للاختبار.
///
/// إشارة الحياة الوحيدة المتاحة هي آخر صف في `order_provider_locations`،
/// وغيابها احتمال لا حكم (المزوّد قد يكون سائقًا والتطبيق في جيبه). لذلك
/// العتبات متسامحة ومقسّمة:
///  * 5 دقائق: تنبيه دفع للمزوّد وحده (يطابق شرط حداثة الموقع في
///    `provider_complete_order`).
///  * 7 دقائق: تحذير للعميل في الكارت وشاشة التتبع — ونفس المدة هي مهلة
///    المنبّه المحلي الرنّان على جهاز العميل.
///  * 15 دقيقة: يصبح للعميل حق الإلغاء، والخدمة ترسل إنذارًا أخيرًا للمزوّد.
///
/// لا إغلاق تلقائي للطلب المؤكَّد على الخادم: القرار للعميل وحده.
///
/// نفس الأرقام مثبّتة في `flag_stalled_provider_orders` و
/// `owner_cancel_confirmed_order` — أي تعديل هنا يلزمه تعديل هناك.
library;

class ProviderSilence {
  ProviderSilence._();

  static const Duration firstNudge = Duration(minutes: 5);
  static const Duration ownerWarning = Duration(minutes: 7);
  static const Duration ownerCanCancel = Duration(minutes: 15);

  /// مهلة المنبّه المحلي الرنّان على جهاز العميل — تُعاد جدولته مع كل نقطة
  /// موقع جديدة، وتُلغى عند وصول المزوّد أو انتهاء الطلب.
  static const Duration localAlarm = Duration(minutes: 7);

  /// مدة الصمت: من آخر نقطة موقع، أو من لحظة التأكيد لو لم تصل أي نقطة.
  /// القيمة السالبة (ساعة جهاز متقدمة) تُقصّ إلى صفر.
  static Duration since({
    DateTime? lastLocationAt,
    DateTime? confirmedAt,
    DateTime? now,
  }) {
    final reference = lastLocationAt ?? confirmedAt;
    if (reference == null) return Duration.zero;
    final difference = (now ?? DateTime.now()).toUtc().difference(
      reference.toUtc(),
    );
    return difference.isNegative ? Duration.zero : difference;
  }

  static bool warnsOwner({
    DateTime? lastLocationAt,
    DateTime? confirmedAt,
    DateTime? now,
  }) =>
      since(lastLocationAt: lastLocationAt, confirmedAt: confirmedAt, now: now) >=
      ownerWarning;

  static bool allowsOwnerCancel({
    DateTime? lastLocationAt,
    DateTime? confirmedAt,
    DateTime? now,
  }) =>
      since(lastLocationAt: lastLocationAt, confirmedAt: confirmedAt, now: now) >=
      ownerCanCancel;
}
