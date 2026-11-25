/// نماذج قراءة `get_my_driver_home` — بيانات السائق ووحدته ومؤسسته أو طلبه
/// المعلّق. كل الحقول المقروءة من الـ jsonb تُفسَّر هنا مرة واحدة، فلا تتناثر
/// قراءات `Map` الخام داخل الواجهات.
library;

class DriverHomeData {
  final String fullName;
  final String? phoneNumber;
  final bool frozen;
  final DriverUnit? unit;
  final DriverOrg? org;
  final DriverJoinRequest? request;

  const DriverHomeData({
    required this.fullName,
    required this.phoneNumber,
    required this.frozen,
    required this.unit,
    required this.org,
    required this.request,
  });

  /// عضو مؤسسة بوحدة فعلية (نشطة أو موقوفة).
  bool get inOrg => unit != null && org != null;

  factory DriverHomeData.fromJson(Map<String, dynamic> json) {
    final profile = _map(json['profile']);
    final unit = _map(json['unit']);
    final org = _map(json['org']);
    final request = _map(json['request']);
    return DriverHomeData(
      fullName: _str(profile?['full_name']) ?? '',
      phoneNumber: _str(profile?['phone_number']),
      frozen: profile?['frozen'] == true,
      unit: unit == null ? null : DriverUnit.fromJson(unit),
      org: org == null ? null : DriverOrg.fromJson(org),
      request: request == null ? null : DriverJoinRequest.fromJson(request),
    );
  }
}

class DriverUnit {
  final String id;
  final String? label;
  final String status;
  final bool isOnline;
  final String? make;
  final String? model;
  final String? plateNumber;
  final String? color;
  final int? year;

  const DriverUnit({
    required this.id,
    required this.label,
    required this.status,
    required this.isOnline,
    required this.make,
    required this.model,
    required this.plateNumber,
    required this.color,
    required this.year,
  });

  bool get isActive => status == 'active';

  String? get vehicleLabel {
    final parts = <String>[
      if ((make ?? '').trim().isNotEmpty) make!.trim(),
      if ((model ?? '').trim().isNotEmpty) model!.trim(),
      if (year != null) '$year',
    ];
    if (parts.isEmpty) return null;
    final plate = (plateNumber ?? '').trim();
    return plate.isEmpty ? parts.join(' ') : '${parts.join(' ')} • $plate';
  }

  factory DriverUnit.fromJson(Map<String, dynamic> json) => DriverUnit(
    id: _str(json['id']) ?? '',
    label: _str(json['label']),
    status: _str(json['status']) ?? 'active',
    isOnline: json['is_online'] == true,
    make: _str(json['make']),
    model: _str(json['model']),
    plateNumber: _str(json['plate_number']),
    color: _str(json['color']),
    year: json['year'] is int ? json['year'] as int : int.tryParse('${json['year']}'),
  );
}

class DriverOrg {
  final String id;
  final String workshopName;
  final String orgType;
  final String dispatchMode;
  final String pricingMode;
  final String? address;
  final String? phoneNumber;

  const DriverOrg({
    required this.id,
    required this.workshopName,
    required this.orgType,
    required this.dispatchMode,
    required this.pricingMode,
    required this.address,
    required this.phoneNumber,
  });

  bool get isCompany => orgType == 'company';
  bool get isManualDispatch => dispatchMode == 'manual';
  bool get isOrgPricing => pricingMode == 'org';

  factory DriverOrg.fromJson(Map<String, dynamic> json) => DriverOrg(
    id: _str(json['id']) ?? '',
    workshopName: _str(json['workshop_name']) ?? '',
    orgType: _str(json['org_type']) ?? 'individual',
    dispatchMode: _str(json['dispatch_mode']) ?? 'broadcast',
    pricingMode: _str(json['pricing_mode']) ?? 'driver',
    address: _str(json['address']),
    phoneNumber: _str(json['phone_number']),
  );
}

class DriverJoinRequest {
  final String id;
  final String providerId;
  final String workshopName;

  const DriverJoinRequest({
    required this.id,
    required this.providerId,
    required this.workshopName,
  });

  factory DriverJoinRequest.fromJson(Map<String, dynamic> json) =>
      DriverJoinRequest(
        id: _str(json['id']) ?? '',
        providerId: _str(json['provider_id']) ?? '',
        workshopName: _str(json['workshop_name']) ?? '',
      );
}

/// نتيجة `lookup_org_by_code` (null = لا مؤسسة بهذا الكود).
class OrgLookupResult {
  final String providerId;
  final String workshopName;
  final String orgType;
  final String? address;
  final int unitsActive;
  final List<String> services;

  const OrgLookupResult({
    required this.providerId,
    required this.workshopName,
    required this.orgType,
    required this.address,
    required this.unitsActive,
    required this.services,
  });

  /// المؤسسة الفردية لا تقبل انضمام سائقين — يمنعها الخادم أيضًا.
  bool get acceptsDrivers => orgType == 'company';

  factory OrgLookupResult.fromJson(Map<String, dynamic> json) =>
      OrgLookupResult(
        providerId: _str(json['provider_id']) ?? '',
        workshopName: _str(json['workshop_name']) ?? '',
        orgType: _str(json['org_type']) ?? 'individual',
        address: _str(json['address']),
        unitsActive: json['units_active'] is int
            ? json['units_active'] as int
            : int.tryParse('${json['units_active']}') ?? 0,
        services: (json['services'] is List)
            ? (json['services'] as List)
                  .map((s) => s.toString())
                  .toList(growable: false)
            : const <String>[],
      );
}

String? _str(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

Map<String, dynamic>? _map(Object? value) =>
    value is Map<String, dynamic> ? value : null;
