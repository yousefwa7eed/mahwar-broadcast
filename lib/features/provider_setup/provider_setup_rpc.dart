/// بُناة معاملات RPC إكمال بيانات المزوّد المحوَّل إداريًا.
///
/// PostgREST يطابق الـ RPC بالاسم وأسماء الوسائط حرفيًا. الدالة الحيّة:
///
///   complete_provider_setup(
///     p_org_type text, p_workshop_name text, p_address text,
///     p_lat double precision, p_lng double precision,
///     p_support_scope text, p_work_mode text, p_specializations text[],
///     p_vehicle_make text DEFAULT NULL, p_vehicle_model text DEFAULT NULL,
///     p_vehicle_year integer DEFAULT NULL, p_vehicle_plate text DEFAULT NULL,
///     p_vehicle_color text DEFAULT NULL, p_commercial_reg_no text DEFAULT NULL,
///     p_national_id text DEFAULT NULL) RETURNS jsonb
///
/// كل المفاتيح إلزامية في الخريطة (القيم الفارغة تُمرَّر null) حتى لا يعتمد
/// السلوك على قيم DEFAULT عند تغيّر التوقيع. `test/provider_setup_params_test.dart`
/// يقفل هذه المفاتيح.
library;

Map<String, dynamic> buildCompleteProviderSetupParams({
  required String orgType,
  required String workshopName,
  required String address,
  required double latitude,
  required double longitude,
  required String supportScope,
  required String? workMode,
  required List<String> specializations,
  String? vehicleMake,
  String? vehicleModel,
  int? vehicleYear,
  String? vehiclePlate,
  String? vehicleColor,
  String? commercialRegNo,
  String? nationalId,
}) {
  return {
    'p_org_type': orgType,
    'p_workshop_name': workshopName,
    'p_address': address,
    'p_lat': latitude,
    'p_lng': longitude,
    'p_support_scope': supportScope,
    'p_work_mode': workMode,
    'p_specializations': specializations,
    'p_vehicle_make': vehicleMake,
    'p_vehicle_model': vehicleModel,
    'p_vehicle_year': vehicleYear,
    'p_vehicle_plate': vehiclePlate,
    'p_vehicle_color': vehicleColor,
    'p_commercial_reg_no': commercialRegNo,
    'p_national_id': nationalId,
  };
}
