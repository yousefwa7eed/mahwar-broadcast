import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/order.dart';
import 'location_service.dart';
import 'shared_location_stream.dart';

/// مشاركة موقع العميل اللحظي أثناء أي طلب مؤكَّد (نجدة أو طلب عادي).
///
/// الخادم يسمح بالكتابة عبر `update_order_location` للمالك وحده وفي وضع
/// confirmed وحده، ويحذف الصف تلقائياً عند خروج الطلب من confirmed. لذلك
/// الحارس هنا بسيط: كل طلب مؤكَّد لهذا المالك (قد يكون لديه طلبان نشطان) يأخذ
/// تحديثاً عند كل حركة + نبضة كل دقيقة.
///
/// البثّ يستمر والتطبيق مصغَّر أو الشاشة مقفولة (تيار مشترك بخدمة أمامية)،
/// بخلاف النسخة السابقة التي كانت تتوقّف في الخلفية.
class OwnerLocationSharer {
  OwnerLocationSharer._() {
    SharedLocationStream.instance.lastFix.addListener(_onFix);
  }

  static final OwnerLocationSharer instance = OwnerLocationSharer._();

  /// نبضة دورية رغم ثبات الموقع (الخادم يرفض موقعاً أقدم من 5 دقائق عند الإتمام).
  static const Duration _keepAlive = Duration(seconds: 60);

  /// أقل فاصل بين إرسالين مدفوعين بحركة.
  static const Duration _minStreamGap = Duration(seconds: 15);

  /// أكبر عمر لتحديد التيار نقبله بدل طلب GPS جديد.
  static const Duration _freshFixMaxAge = Duration(seconds: 90);

  SupabaseClient get _client => Supabase.instance.client;

  final Set<String> _orderIds = <String>{};
  Timer? _keepAliveTimer;
  bool _sending = false;
  bool _streamHeld = false;
  DateTime? _lastStreamSendAt;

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
    if (same) return;
    _orderIds
      ..clear()
      ..addAll(ids);
    if (_orderIds.isEmpty) {
      _stopAll();
      return;
    }
    if (!_streamHeld) {
      _streamHeld = true;
      unawaited(SharedLocationStream.instance.acquire());
    }
    unawaited(_sendAll());
    _keepAliveTimer ??= Timer.periodic(_keepAlive, (_) {
      unawaited(SharedLocationStream.instance.ensureActive());
      unawaited(_sendAll());
    });
  }

  void stop() {
    _orderIds.clear();
    _stopAll();
  }

  void _stopAll() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    _lastStreamSendAt = null;
    if (_streamHeld) {
      _streamHeld = false;
      SharedLocationStream.instance.release();
    }
  }

  void _onFix() {
    if (_orderIds.isEmpty) return;
    final now = DateTime.now();
    final last = _lastStreamSendAt;
    if (last != null && now.difference(last) < _minStreamGap) return;
    _lastStreamSendAt = now;
    unawaited(_sendAll());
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
      final position =
          _recentFix() ??
          await LocationService.instance.getCurrentPosition(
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
