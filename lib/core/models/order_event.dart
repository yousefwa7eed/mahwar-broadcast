import '../utils/supabase_time.dart';

/// حدث واحد من مسار الطلب كما يسجّله الخادم في `order_events`:
/// sent / notified / viewed / priced / confirmed / completed / rejected_* / cancelled.
class OrderEvent {
  final String event;
  final DateTime? createdAt;

  const OrderEvent({required this.event, this.createdAt});

  factory OrderEvent.fromJson(Map<String, dynamic> json) {
    return OrderEvent(
      event: json['event'] as String,
      createdAt: parseSupabaseTimestamp(json['created_at']),
    );
  }
}
