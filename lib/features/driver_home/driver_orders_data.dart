/// نماذج قراءة مسار الطلبات للسواق (عروض + طلبات نشطة/سابقة).
///
/// الخادم يعيد JSON مُشكَّلاً لهذا الدور فقط (`get_my_order_offers` /
/// `get_my_driver_orders`) وبلا أي هاتف للمالك — لا نقرأ جداول الطلبات مباشرة.
library;

import '../../core/models/order.dart';
import '../../core/utils/supabase_time.dart';

class DriverOffer {
  final String offerId;
  final String orderId;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final String source;
  final String? unitLabel;
  final String? serviceTypeId;
  final String serviceName;
  final String? addressText;
  final double? latitude;
  final double? longitude;
  final String? notes;
  final List<String> attachments;
  final String? carMake;
  final String? carModel;
  final int? carYear;
  final String? carColor;
  final String? carPlate;
  final String pricingMode;
  final double? orgPrice;
  final int? orgEtaMinutes;
  final String? orgNotes;
  final String? workshopName;

  const DriverOffer({
    required this.offerId,
    required this.orderId,
    required this.createdAt,
    required this.expiresAt,
    required this.source,
    required this.unitLabel,
    required this.serviceTypeId,
    required this.serviceName,
    required this.addressText,
    required this.latitude,
    required this.longitude,
    required this.notes,
    required this.attachments,
    required this.carMake,
    required this.carModel,
    required this.carYear,
    required this.carColor,
    required this.carPlate,
    required this.pricingMode,
    required this.orgPrice,
    required this.orgEtaMinutes,
    required this.orgNotes,
    required this.workshopName,
  });

  bool get isManual => source == 'manual';
  bool get isOrgPricing => pricingMode == 'org';

  /// نافذة العرض دقيقتان — تُستخدم لرسم شريط التقدّم في العدّاد.
  static const Duration window = Duration(minutes: 2);

  DateTime? get startedAt => expiresAt?.subtract(window);

  String get carDisplay {
    final parts = <String>[
      if ((carMake ?? '').trim().isNotEmpty) carMake!.trim(),
      if ((carModel ?? '').trim().isNotEmpty) carModel!.trim(),
      if (carYear != null) '$carYear',
    ];
    return parts.join(' ');
  }

  factory DriverOffer.fromJson(Map<String, dynamic> json) => DriverOffer(
    offerId: _str(json['offer_id']) ?? '',
    orderId: _str(json['order_id']) ?? '',
    createdAt: _date(json['created_at']),
    expiresAt: _date(json['expires_at']),
    source: _str(json['source']) ?? 'auto',
    unitLabel: _str(json['unit_label']),
    serviceTypeId: _str(json['service_type_id']),
    serviceName: _str(json['service_name']) ?? '',
    addressText: _str(json['address_text']),
    latitude: _double(json['latitude']),
    longitude: _double(json['longitude']),
    notes: _str(json['notes']),
    attachments: _strings(json['attachments']),
    carMake: _str(json['car_make']),
    carModel: _str(json['car_model']),
    carYear: _int(json['car_year']),
    carColor: _str(json['car_color']),
    carPlate: _str(json['car_plate']),
    pricingMode: _str(json['pricing_mode']) ?? 'driver',
    orgPrice: _double(json['price']),
    orgEtaMinutes: _int(json['eta_minutes']),
    orgNotes: _str(json['provider_notes']),
    workshopName: _str(json['workshop_name']),
  );
}

/// صف طلب في مسار السواق: نحافظ على كائن [Order] القائم كي تعمل البطاقات
/// المشتركة (الطلب النشط، الحالة، الأزمنة) بنفس السلوك المعروف.
class DriverOrderItem {
  final Order order;
  final String serviceName;
  final String? addressText;
  final List<String> attachments;
  final String? providerNotes;
  final int? etaMinutes;

  /// عقد `get_my_driver_orders` لا يحمل هاتف المالك ولا اسمه.
  const DriverOrderItem({
    required this.order,
    required this.serviceName,
    required this.addressText,
    required this.attachments,
    required this.providerNotes,
    required this.etaMinutes,
  });

  factory DriverOrderItem.fromJson(Map<String, dynamic> json) {
    final lat = _double(json['latitude']);
    final lng = _double(json['longitude']);
    return DriverOrderItem(
      order: Order(
        id: _str(json['order_id']) ?? '',
        carOwnerId: '',
        serviceTypeId: _str(json['service_type_id']) ?? '',
        status:
            Order.tryParseStatus(_str(json['status']) ?? '') ??
            OrderStatus.pending,
        offeredPrice: _double(json['price']),
        currency: 'EGP',
        latitude: lat ?? 0,
        longitude: lng ?? 0,
        addressText: _str(json['address_text']),
        notes: _str(json['notes']),
        attachments: _strings(json['attachments']),
        carMake: _str(json['car_make']) ?? '',
        carModel: _str(json['car_model']) ?? '',
        carYear: _int(json['car_year']) ?? 0,
        createdAt: _date(json['created_at']),
        updatedAt: _date(json['updated_at']),
      ),
      serviceName: _str(json['service_name']) ?? '',
      addressText: _str(json['address_text']),
      attachments: _strings(json['attachments']),
      providerNotes: _str(json['provider_notes']),
      etaMinutes: _int(json['eta_minutes']),
    );
  }
}

class DriverOrdersBundle {
  final List<DriverOrderItem> active;
  final List<DriverOrderItem> recent;

  const DriverOrdersBundle({required this.active, required this.recent});

  static const DriverOrdersBundle empty = DriverOrdersBundle(
    active: [],
    recent: [],
  );

  factory DriverOrdersBundle.fromJson(Map<String, dynamic> json) =>
      DriverOrdersBundle(
        active: _items(json['active']),
        recent: _items(json['recent']),
      );

  static List<DriverOrderItem> _items(Object? raw) => raw is List
      ? raw
            .whereType<Map<String, dynamic>>()
            .map(DriverOrderItem.fromJson)
            .toList(growable: false)
      : const <DriverOrderItem>[];
}

String? _str(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}');
}

double? _double(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}');
}

DateTime? _date(Object? value) => parseSupabaseTimestamp(value);

List<String> _strings(Object? value) => value is List
    ? value
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(growable: false)
    : const <String>[];
