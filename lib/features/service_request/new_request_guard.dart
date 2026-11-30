/// حارس إنشاء طلب جديد على مستوى الحساب.
///
/// الخادم يسمح بطلبين نشطين (`ACTIVE_ORDER_LIMIT`)، لكن نفس السيارة لا تُطلب
/// مرتين في وقت واحد — هذا هو مسار الإزعاج الحقيقي للمزوّدين. المالك الذي
/// يملك أكثر من سيارة يبقى قادراً على الطلب حتى سقف الخادم.
library;

/// صف خفيف من `orders` يكفي لاتخاذ قرار الحارس.
class ActiveOrderRow {
  final String id;
  final String? vehicleId;
  final bool isSos;
  final String? status;

  const ActiveOrderRow({
    required this.id,
    this.vehicleId,
    this.isSos = false,
    this.status,
  });

  /// الحالات التي يعتبرها الخادم «نشطة» في `create_order_for_provider`.
  static const List<String> activeStatuses = ['pending', 'priced', 'confirmed'];

  factory ActiveOrderRow.fromJson(Map<String, dynamic> json) {
    return ActiveOrderRow(
      id: json['id'] as String,
      vehicleId: json['vehicle_id'] as String?,
      isSos: json['is_sos'] as bool? ?? false,
      status: json['status'] as String?,
    );
  }
}

enum NewRequestBlock { none, closureRequired, sameVehicle, limit }

/// سبب منع طلب جديد (إن وُجد). [activeOrders] تخصّ العميل الحالي وحده.
NewRequestBlock evaluateNewRequest({
  required List<ActiveOrderRow> activeOrders,
  required String vehicleId,
  int maxActive = 2,
}) {
  // الإغلاق ثنائي الطرف يسبق كل شيء: طلب بانتظار تأكيد الإغلاق يمنع أي طلب
  // جديد (بما فيه SOS) حتى يردّ العميل — الخادم يفرضه بنفس الرسالة.
  if (activeOrders.any((order) => order.status == 'awaiting_completion')) {
    return NewRequestBlock.closureRequired;
  }
  if (activeOrders.any((order) => order.vehicleId == vehicleId)) {
    return NewRequestBlock.sameVehicle;
  }
  if (activeOrders.length >= maxActive) return NewRequestBlock.limit;
  return NewRequestBlock.none;
}

/// أول طلب بانتظار تأكيد الإغلاق — لفتحه مباشرة من حوار المنع.
ActiveOrderRow? closureRequiredOrder(List<ActiveOrderRow> activeOrders) {
  for (final order in activeOrders) {
    if (order.status == 'awaiting_completion') return order;
  }
  return null;
}

/// أول طلب نشط على نفس السيارة — لفتح متابعته من حوار المنع.
ActiveOrderRow? activeOrderForVehicle(
  List<ActiveOrderRow> activeOrders,
  String vehicleId,
) {
  for (final order in activeOrders) {
    if (order.vehicleId == vehicleId) return order;
  }
  return null;
}
