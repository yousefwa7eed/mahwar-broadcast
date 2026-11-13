import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/order.dart';
import 'location_service.dart';

/// مشاركة موقع العميل اللحظي أثناء أي طلب مؤكَّد (نجدة أو طلب عادي).
///
/// الخادم يسمح بالكتابة عبر `update_order_location` للمالك وحده وفي وضع
/// confirmed وحده، ويحذف الصف تلقائياً عند خروج الطلب من confirmed. لذلك
/// الحارس هنا بسيط: مؤقّت كل 20 ثانية على كل طلب مؤكَّد لهذا المالك (قد يكون
/// لديه طلبان نشطان)، ويتوقّف في أي حالة أخرى.
class OwnerLocationSharer {
  OwnerLocationSharer._();

  static final OwnerLocationSharer instance = OwnerLocationSharer._();

  /// كل 20 ثانية: أقل من حدّ الخادم (5 ثوانٍ) بكثير، وكافٍ لحركة طريق هادئة.
  static const Duration _interval = Duration(seconds: 20);

  SupabaseClient get _client => Supabase.instance.client;

  final Set<String> _orderIds = <String>{};
  Timer? _timer;
  bool _sending = false;

  /// يزامن المشاركة مع أحدث قائمة طلبات: كل طلب مؤكَّد لهذا المالك.
  void syncWithOrders(List<Order> orders, {String? userId}) {
    _reset({
      for (final order in orders)
        if ((userId == null || order.carOwnerId == userId) &&
            order.status == OrderStatus.confirmed)
          order.id,
    });
  }

  /// [orderId] = معرّف الطلب المؤكَّد، أو null لإيقاف المشاركة.
  ///
  /// تُستخدم من شاشة النجدة حين تريد التحكم الصريح بنداء واحد.
  void ensureSharing(String? orderId) {
    _reset(orderId == null || orderId.isEmpty ? const {} : {orderId});
  }

  void _reset(Set<String> ids) {
    final same = ids.length == _orderIds.length &&
        ids.every(_orderIds.contains);
    if (same && (_timer != null || ids.isEmpty)) return;
    _orderIds
      ..clear()
      ..addAll(ids);
    _timer?.cancel();
    _timer = null;
    if (_orderIds.isEmpty) return;
    unawaited(_sendAll());
    _timer = Timer.periodic(_interval, (_) => unawaited(_sendAll()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _orderIds.clear();
  }

  Future<void> _sendAll() async {
    for (final orderId in List<String>.of(_orderIds)) {
      await _send(orderId);
    }
  }

  Future<void> _send(String orderId) async {
    if (_sending) return;
    _sending = true;
    try {
      final position = await LocationService.instance.getCurrentPosition(
        maxLastKnownAge: const Duration(minutes: 2),
      );
      if (position == null) return;
      await _client.rpc(
        'update_order_location',
        params: {
          'p_order_id': orderId,
          'p_lat': position.latitude,
          'p_lng': position.longitude,
          'p_accuracy': position.accuracy,
        },
      );
    } catch (_) {
      // فشل صامت: نافذة الطريق قصيرة والمحاولة القادمة بعد 20 ثانية.
    } finally {
      _sending = false;
    }
  }
}
