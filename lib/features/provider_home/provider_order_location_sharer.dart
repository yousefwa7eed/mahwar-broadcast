import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/order.dart';
import '../../core/services/location_gate_service.dart';
import '../../core/services/location_service.dart';
import 'provider_order_location_params.dart';

/// مشاركة موقع المزوّد اللحظي مع العميل أثناء الطلب المؤكَّد فقط.
///
/// الخادم يسمح بالكتابة عبر `update_provider_order_location` للمزوّد المعيَّن
/// وحده وهي في حالة confirmed وحدها، ويحذف الصف تلقائياً عند خروج الطلب من
/// confirmed. لذلك الحارس هنا بسيط: مؤقّت كل 20 ثانية على أول طلب مؤكَّد،
/// ويتوقّف في الخلفية أو عند انتهاء الطلب — فلا GPS بلا داعٍ.
class ProviderOrderLocationSharer {
  ProviderOrderLocationSharer._();

  static final ProviderOrderLocationSharer instance =
      ProviderOrderLocationSharer._();

  static const Duration _interval = Duration(seconds: 20);

  SupabaseClient get _client => Supabase.instance.client;

  /// وقت آخر إرسال ناجح — مصدر بانر «موقعك قديم» في شاشة المزوّد.
  final ValueNotifier<DateTime?> lastSentAt = ValueNotifier<DateTime?>(null);

  /// تعذّر الحصول على موقع (خدمة مقفولة/إذن مرفوض) — البانر يحوّل لرسالة
  /// «الموقع متوقف» بدل عدد الدقائق.
  final ValueNotifier<bool> blocked = ValueNotifier<bool>(false);

  /// هل المفروض أن يبثّ الآن (طلب مؤكَّد + التطبيق في المقدمة)؟ البانر
  /// لا يرسم شيئاً خارج هذه الحالة.
  final ValueNotifier<bool> sharing = ValueNotifier<bool>(false);

  String? _orderId;
  Timer? _timer;
  bool _sending = false;
  bool _foreground = true;

  /// التطبيق في الخلفية → لا إرسال (القراءة اللحظية للعميل تتوقّف وتعود
  /// فوراً عند العودة للمقدمة).
  void setForeground(bool value) {
    if (_foreground == value) return;
    _foreground = value;
    if (!value) {
      _timer?.cancel();
      _timer = null;
      sharing.value = false;
      return;
    }
    if (_orderId != null && _timer == null) {
      sharing.value = true;
      unawaited(_send());
      _timer = Timer.periodic(_interval, (_) => unawaited(_send()));
    }
  }

  /// يزامن المشاركة مع أحدث قائمة طلبات نشطة: طلب confirmed واحد كحد أقصى
  /// لكل مزوّد على الخادم.
  void syncWithOrders(List<Order> orders, {String? userId}) {
    for (final order in orders) {
      final isMine = userId == null || order.providerId == userId;
      if (isMine && order.status == OrderStatus.confirmed) {
        ensureSharing(order.id);
        return;
      }
    }
    stop();
  }

  /// [orderId] = معرّف الطلب المؤكَّد، أو null لإيقاف المشاركة.
  void ensureSharing(String? orderId) {
    if (orderId == null || orderId.isEmpty) {
      stop();
      return;
    }
    if (_orderId == orderId && _timer != null) return;
    stop();
    _orderId = orderId;
    if (!_foreground) return;
    sharing.value = true;
    unawaited(_send());
    _timer = Timer.periodic(_interval, (_) => unawaited(_send()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _orderId = null;
    sharing.value = false;
    lastSentAt.value = null;
    blocked.value = false;
  }

  Future<void> _send() async {
    final orderId = _orderId;
    if (orderId == null || _sending || !_foreground) return;
    _sending = true;
    try {
      final position = await LocationService.instance.getCurrentPosition(
        maxLastKnownAge: const Duration(minutes: 2),
      );
      if (position == null) {
        // البوابة تعرف إن كانت الخدمة/الصلاحية هي السبب؛ غير ذلك مجرد
        // فشل قراءة GPS — البانر سيعدّه «لم يُحدَّث» بعد 5 دقائق.
        blocked.value = LocationGateService.instance.isBlocked;
        return;
      }
      await _client.rpc(
        'update_provider_order_location',
        params: buildUpdateProviderOrderLocationParams(
          orderId: orderId,
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
        ),
      );
      lastSentAt.value = DateTime.now();
      blocked.value = false;
    } catch (_) {
      // فشل صامت: المحاولة القادمة بعد 20 ثانية.
    } finally {
      _sending = false;
    }
  }
}
