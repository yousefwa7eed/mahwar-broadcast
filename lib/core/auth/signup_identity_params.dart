/// بُناة معاملات RPC الفحص الحي لتفرّد الهوية قبل التسجيل.
///
/// These maps must match the exact PostgREST argument names of the SECURITY
/// DEFINER functions in the database (migration
/// `20261123232229_add_signup_identity_availability_rpcs.sql`):
///   is_national_id_available(p_national_id text)
///   is_signup_phone_available(p_phone text)
///
/// Both are callable before authentication on purpose: the app checks the two
/// uniqueness fields while the user types, because GoTrue hides signup trigger
/// errors behind a generic 500 ("Database error saving new user") — the real
/// `NATIONAL_ID_EXISTS` / `DUPLICATE_PHONE` reason never reaches the client.
library;

Map<String, dynamic> buildNationalIdAvailabilityParams({
  required String nationalId,
}) {
  return {'p_national_id': nationalId};
}

Map<String, dynamic> buildSignupPhoneAvailabilityParams({
  required String phone,
}) {
  return {'p_phone': phone};
}
