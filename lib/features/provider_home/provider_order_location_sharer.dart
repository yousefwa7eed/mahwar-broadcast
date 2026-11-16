import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/order.dart';
import '../../core/services/location_gate_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/shared_location_stream.dart';
import 'provider_order_location_params.dart';

/// مشاركة موقع المزوّد اللحظي مع العميل أثناء الطلب المؤكَّد فقط.
///
/// الخادم يسمح بالكتابة عبر `update_provider_order_location` للمزوّد المعيَّن
/// وحده وهي في حالة confirmed وحدها، ويحذف الصف تلقائياً عند خروج الطلب من
/// confirmed.
///
/// البثّ لا يتوقّف عند تصغير التطبيق أو قفل الشاشة: تيار مشترك بخدمة أمامية
/// (`SharedLocationStream`) يستمر. ومؤقّت دقيقة يضمن تحديثاً حتى لو وقف المزوّد
/// مكانه — الخادم يرفض موقعاً أقدم من 5 دقائق عند الإتمام، فالحركة وحدها لا
/// تكفي.
class ProviderOrderLocationSharer {
  ProviderOrderLocationSharer._() {
    SharedLocationStream.instance.lastFix.addListener(_onFix);
  }

  static final ProviderOrderLocationSharer instance =
      ProviderOrderLocationSharer._();

  /// نبضة دورية يضمن بها وصول تحديث رغم ثبات الموقع.
  static const Duration _keepAlive = Duration(seconds: 60);

  /// أقل فاصل بين إرسالين مدفوعين بحركة (التيار يبثّ كل ~10 ثوانٍ لمسافة 25م).
  static const Duration _minStreamGap = Duration(seconds: 15);

  /// أكبر عمر لتحديد التيار نقبله بدل طلب GPS جديد.
  static const Duration _freshFixMaxAge = Duration(seconds: 90);

  SupabaseClient get _client => Supabase.instance.client;

  /// وقت آخر إرسال ناجح — مصدر بانر «موقعك قديم» في شاشة المزوّد.
  final ValueNotifier<DateTime?> lastSentAt = ValueNotifier<DateTime?>(null);

  /// تعذّر الحصول على موقع (خدمة مقفولة/إذن مرفوض) — البانر يحوّل لرسالة
  /// «الموقع متوقف» بدل عدد الدقائق.
  final ValueNotifier<bool> blocked = ValueNotifier<bool>(false);

  /// هل المفروض أن يبثّ الآن (يوجد طلب مؤكَّد)؟ البانر لا يرسم شيئاً خارجه.
  final ValueNotifier<bool> sharing = ValueNotifier<bool>(false);

  String? _orderId;
  Timer? _keepAliveTimer;
  bool _sending = false;
  DateTime? _lastStreamSendAt;

  /// العودة للمقدمة: إرسال فوري بدل انتظار نبضة الدقيقة. البثّ نفسه لا
  /// يتوقّف في الخلفية أصلاً.
  void refreshNow() {
    unawaited(_send());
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
    if (_orderId == orderId) {
      unawaited(SharedLocationStream.instance.ensureActive());
      return;
    }
    stop();
    _orderId = orderId;
    sharing.value = true;
    unawaited(SharedLocationStream.instance.acquire());
    unawaited(_send());
    _keepAliveTimer = Timer.periodic(_keepAlive, (_) {
      unawaited(SharedLocationStream.instance.ensureActive());
      unawaited(_send());
    });
  }

  void stop() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    _orderId = null;
    _lastStreamSendAt = null;
    sharing.value = false;
    lastSentAt.value = null;
    blocked.value = false;
    SharedLocationStream.instance.release();
  }

  /// حركة تُغني عن انتظار نبضة الدقيقة — بفاصل أدنى حتى لا نغرق الخادم.
  void _onFix() {
    if (_orderId == null) return;
    final now = DateTime.now();
    final last = _lastStreamSendAt;
    if (last != null && now.difference(last) < _minStreamGap) return;
    _lastStreamSendAt = now;
    unawaited(_send());
  }

  Future<void> _send() async {
    final orderId = _orderId;
    if (orderId == null || _sending) return;
    _sending = true;
    try {
      final position =
          _recentFix() ??
          await LocationService.instance.getCurrentPosition(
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
      // فشل صامت: النبضة القادمة بعد دقيقة.
    } finally {
      _sending = false;
    }
  }

  Position? _recentFix() {
    final fix = SharedLocationStream.instance.lastFix.value;
    if (fix == null) return null;
    final age = DateTime.now().difference(fix.timestamp);
    return age <= _freshFixMaxAge ? fix : null;
  }
}
