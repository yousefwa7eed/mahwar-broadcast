/// بُناة معاملات مسار النجدة الفورية (SOS).
///
/// Must match the exact PostgREST argument names of the SECURITY DEFINER
/// functions in the database (PostgREST resolves RPC by name + argument names,
/// so a wrong key fails with `PGRST202`).
///
/// Live signatures:
///   sos_preview(p_latitude double precision, p_longitude double precision,
///               p_service_type_id text default null)
///   request_sos(p_latitude double precision, p_longitude double precision,
///               p_problem text, p_address_text text, p_vehicle_id uuid,
///               p_service_type_id text default null)
///   sos_status(p_order_id uuid)
///   sos_accept(p_order_id uuid, p_eta_minutes integer)
///   sos_decline(p_order_id uuid)
///   sos_cancel(p_order_id uuid)
///   sos_provider_withdraw(p_order_id uuid)
library;

/// خيارات وقت الوصول التي يختار منها المزوّد عند القبول (دقائق).
const List<int> sosEtaOptions = <int>[10, 15, 20, 30];

/// الحد الأقصى لعدد محاولات التوزيع — قرار منتج: مزوّدان × دقيقتان.
const int sosMaxAttempts = 2;

/// مدة كل نافذة عرض بالثواني، كما يفرضها الخادم.
const int sosWindowSeconds = 120;

/// مفاتيح مستقرة لمشاكل النجدة — تُربط بالخدمة المستهدفة بدل النص المترجم
/// حتى لا تنكسر العلاقة لو تغيّرت الصياغة.
const String sosProblemFlatTire = 'flat_tire';
const String sosProblemBattery = 'battery';
const String sosProblemEngine = 'engine';
const String sosProblemAccident = 'accident';
const String sosProblemOther = 'other';

/// خدمة النجدة المستهدفة حسب المشكلة المختارة. كل الحالات طارئة (قرار منتج)،
/// فالعجلة تذهب لمزوّد إطارات والبطارية لمزوّد بطاريات وعطل الموتور
/// لميكانيكي الطوارئ؛ أما الحادث و«أخرى» وغياب الاختيار فتذهب للونش —
/// الاحتياط الشامل الذي ينقل السيارة لأقرب ورشة. القيمة null تعني «ونش»
/// على الخادم أيضًا (السلوك القديم قبل التوسيع).
String? sosServiceForProblemKey(String? problemKey) {
  switch (problemKey) {
    case sosProblemFlatTire:
      return 'tire';
    case sosProblemBattery:
      return 'battery';
    case sosProblemEngine:
      return 'mechanical';
    case sosProblemAccident:
      return 'crane';
    default:
      return null;
  }
}

Map<String, dynamic> buildSosPreviewParams({
  required double latitude,
  required double longitude,
  String? serviceTypeId,
}) {
  return {
    'p_latitude': latitude,
    'p_longitude': longitude,
    'p_service_type_id': serviceTypeId,
  };
}

Map<String, dynamic> buildRequestSosParams({
  required double latitude,
  required double longitude,
  String? problem,
  String? addressText,
  String? vehicleId,
  String? serviceTypeId,
}) {
  final trimmedProblem = problem?.trim();
  final trimmedAddress = addressText?.trim();
  return {
    'p_latitude': latitude,
    'p_longitude': longitude,
    'p_problem':
        (trimmedProblem == null || trimmedProblem.isEmpty) ? null : trimmedProblem,
    'p_address_text':
        (trimmedAddress == null || trimmedAddress.isEmpty) ? null : trimmedAddress,
    'p_vehicle_id': vehicleId,
    'p_service_type_id': serviceTypeId,
  };
}

Map<String, dynamic> buildSosStatusParams(String orderId) {
  return {'p_order_id': orderId};
}

Map<String, dynamic> buildSosAcceptParams({
  required String orderId,
  int? etaMinutes,
}) {
  return {'p_order_id': orderId, 'p_eta_minutes': etaMinutes};
}

Map<String, dynamic> buildSosOrderActionParams(String orderId) {
  return {'p_order_id': orderId};
}

Map<String, dynamic> buildSosFallbackParams({
  required double latitude,
  required double longitude,
  String? serviceTypeId,
}) {
  return {
    'p_latitude': latitude,
    'p_longitude': longitude,
    'p_service_type_id': serviceTypeId,
  };
}

/// وقت وصول مقبول محلياً قبل إرساله (الخادم يتحقق مجدداً: 1..180 دقيقة).
bool isValidSosEta(int? minutes) => minutes == null || (minutes >= 1 && minutes <= 180);
