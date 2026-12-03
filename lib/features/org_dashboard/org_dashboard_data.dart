/// نماذج قراءة لوحة المؤسسة — `get_my_org` / `list_org_units` /
/// `list_org_join_requests`. كل الحقول تُفسَّر هنا مرة واحدة، فلا تتناثر
/// قراءات `Map` الخام داخل الواجهات.
library;

class MyOrg {
  final String id;
  final String workshopName;
  final String? address;
  final String orgType;
  final String? orgCode;
  final String? commercialRegNo;
  final String dispatchMode;
  final String pricingMode;
  final bool isOnline;
  final int unitsTotal;
  final int unitsActive;
  final int unitsAvailable;
  final int pendingRequests;
  final List<String> services;

  /// للمزوّد الفردي: own_vehicle | rental | workshop_only | null (لم يعلن).
  final String? workMode;

  /// جاهزية الحساب للظهور — تُحسب على الخادم من الوحدات القابلة للتشغيل.
  final bool isReady;
  final bool isVisible;

  /// هل أرسل الخادم حقول الجاهزية؟ الخادم القديم لا يرسلها، فلا نعرض
  /// رسالة «ناقصك» بلا بنود.
  final bool hasReadiness;

  /// نواقص الجاهزية: declare_work_mode | add_unit | assign_driver |
  /// unit_vehicle | unit_specializations.
  final List<String> missing;
  final String? primaryUnitId;

  const MyOrg({
    required this.id,
    required this.workshopName,
    required this.address,
    required this.orgType,
    required this.orgCode,
    required this.commercialRegNo,
    required this.dispatchMode,
    required this.pricingMode,
    required this.isOnline,
    required this.unitsTotal,
    required this.unitsActive,
    required this.unitsAvailable,
    required this.pendingRequests,
    required this.services,
    required this.workMode,
    required this.isReady,
    required this.isVisible,
    required this.hasReadiness,
    required this.missing,
    required this.primaryUnitId,
  });

  bool get isCompany => orgType == 'company';
  bool get isManualDispatch => dispatchMode == 'manual';
  bool get isOrgPricing => pricingMode == 'org';
  bool get hasDeclaredWorkMode => workMode != null;

  factory MyOrg.fromJson(Map<String, dynamic> json) => MyOrg(
    id: _str(json['id']) ?? '',
    workshopName: _str(json['workshop_name']) ?? '',
    address: _str(json['address']),
    orgType: _str(json['org_type']) ?? 'individual',
    orgCode: _str(json['org_code']),
    commercialRegNo: _str(json['commercial_reg_no']),
    dispatchMode: _str(json['dispatch_mode']) ?? 'broadcast',
    pricingMode: _str(json['pricing_mode']) ?? 'driver',
    isOnline: json['is_online'] == true,
    unitsTotal: _int(json['units_total']),
    unitsActive: _int(json['units_active']),
    unitsAvailable: _int(json['units_available']),
    pendingRequests: _int(json['pending_requests']),
    services: _strList(json['services']),
    workMode: _str(json['work_mode']),
    isReady: json['is_ready'] == true,
    isVisible: json['is_visible'] == true,
    hasReadiness: json.containsKey('is_ready') && json.containsKey('missing'),
    missing: _strList(json['missing']),
    primaryUnitId: _str(json['primary_unit_id']),
  );
}

class OrgUnit {
  final String id;
  final String? label;
  final String status;
  final String? make;
  final String? model;
  final int? year;
  final String? plateNumber;
  final String? color;
  final bool isOnline;
  final String? driverId;
  final String? driverName;
  final String? driverPhone;
  final bool isBusy;
  final List<String> specializations;

  const OrgUnit({
    required this.id,
    required this.label,
    required this.status,
    required this.make,
    required this.model,
    required this.year,
    required this.plateNumber,
    required this.color,
    required this.isOnline,
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
    required this.isBusy,
    required this.specializations,
  });

  bool get isActive => status == 'active';
  bool get isVacant => status == 'vacant';
  bool get hasDriver => driverId != null;

  String? get vehicleLabel {
    final parts = <String>[
      if ((make ?? '').trim().isNotEmpty) make!.trim(),
      if ((model ?? '').trim().isNotEmpty) model!.trim(),
      if (year != null) '$year',
      if ((plateNumber ?? '').trim().isNotEmpty) plateNumber!.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' ');
  }

  factory OrgUnit.fromJson(Map<String, dynamic> json) => OrgUnit(
    id: _str(json['id']) ?? '',
    label: _str(json['label']),
    status: _str(json['status']) ?? 'vacant',
    make: _str(json['make']),
    model: _str(json['model']),
    year: _intOrNull(json['year']),
    plateNumber: _str(json['plate_number']),
    color: _str(json['color']),
    isOnline: json['is_online'] == true,
    driverId: _str(json['driver_id']),
    driverName: _str(json['driver_name']),
    driverPhone: _str(json['driver_phone']),
    isBusy: json['is_busy'] == true,
    specializations: _strList(json['specializations']),
  );
}

class OrgJoinRequest {
  final String id;
  final String driverId;
  final String? driverName;
  final String? driverPhone;

  const OrgJoinRequest({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
  });

  factory OrgJoinRequest.fromJson(Map<String, dynamic> json) =>
      OrgJoinRequest(
        id: _str(json['id']) ?? '',
        driverId: _str(json['driver_id']) ?? '',
        driverName: _str(json['driver_name']),
        driverPhone: _str(json['driver_phone']),
      );
}

/// شهر واحد من أداء وحدة (`get_unit_monthly_stats`) — العروض والردود
/// والطلبات المكتملة وإيرادها، محسوبة على الخادم بتوقيت القاهرة.
class UnitMonthlyStats {
  final String unitId;
  final String? label;
  final String? status;
  final bool isOnline;
  final String? driverName;
  final String? vehicleLabel;
  final int offersTotal;
  final int offersAuto;
  final int offersManual;
  final int offersAccepted;
  final int offersRejected;
  final int offersExpired;
  final int ordersCompleted;
  final double revenue;
  final int ordersCancelled;

  const UnitMonthlyStats({
    required this.unitId,
    required this.label,
    required this.status,
    required this.isOnline,
    required this.driverName,
    required this.vehicleLabel,
    required this.offersTotal,
    required this.offersAuto,
    required this.offersManual,
    required this.offersAccepted,
    required this.offersRejected,
    required this.offersExpired,
    required this.ordersCompleted,
    required this.revenue,
    required this.ordersCancelled,
  });

  /// نسبة القبول من إجمالي الردود (قبول + رفض + انتهاء)، لا من العروض
  /// المفتوحة لسه — العروض التي لم تُرد بعد لا تُحسب ضد الوحدة.
  double? get acceptanceRate {
    final answered = offersAccepted + offersRejected + offersExpired;
    if (answered == 0) return null;
    return offersAccepted / answered;
  }

  factory UnitMonthlyStats.fromJson(Map<String, dynamic> json) =>
      UnitMonthlyStats(
        unitId: _str(json['unit_id']) ?? '',
        label: _str(json['label']),
        status: _str(json['status']),
        isOnline: json['is_online'] == true,
        driverName: _str(json['driver_name']),
        vehicleLabel: _str(json['vehicle_label']),
        offersTotal: _int(json['offers_total']),
        offersAuto: _int(json['offers_auto']),
        offersManual: _int(json['offers_manual']),
        offersAccepted: _int(json['offers_accepted']),
        offersRejected: _int(json['offers_rejected']),
        offersExpired: _int(json['offers_expired']),
        ordersCompleted: _int(json['orders_completed']),
        revenue: _double(json['revenue']),
        ordersCancelled: _int(json['orders_cancelled']),
      );
}

class UnitMonthStatsBundle {
  final String month;
  final List<UnitMonthlyStats> units;

  const UnitMonthStatsBundle({required this.month, required this.units});

  UnitMonthlyStats? forUnit(String unitId) {
    for (final u in units) {
      if (u.unitId == unitId) return u;
    }
    return null;
  }

  factory UnitMonthStatsBundle.fromJson(Map<String, dynamic> json) {
    final raw = json['units'];
    return UnitMonthStatsBundle(
      month: _str(json['month']) ?? '',
      units: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(UnitMonthlyStats.fromJson)
                .toList(growable: false)
          : const <UnitMonthlyStats>[],
    );
  }
}

String? _str(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int _int(Object? value) => _intOrNull(value) ?? 0;

int? _intOrNull(Object? value) {
  if (value is int) return value;
  if (value == null) return null;
  return int.tryParse('$value');
}

double _double(Object? value) {
  if (value is num) return value.toDouble();
  if (value == null) return 0;
  return double.tryParse('$value') ?? 0;
}

List<String> _strList(Object? value) {
  if (value is! List) return const <String>[];
  return value.map((s) => s.toString()).toList(growable: false);
}
