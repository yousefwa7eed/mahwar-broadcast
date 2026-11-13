/// بُناة معاملات RPC لموقع المزوّد اللحظي أثناء الطلب.
///
/// This map must match the exact PostgREST argument names of the SECURITY
/// DEFINER function in the database. PostgREST resolves an RPC by function
/// name + argument names, so a wrong/missing *required* argument fails with
/// `PGRST202 <function> not found`.
///
/// Live signature:
///   update_provider_order_location(p_order_id uuid,
///                                  p_lat double precision,
///                                  p_lng double precision,
///                                  p_accuracy double precision DEFAULT NULL)
///
/// `p_order_id`, `p_lat`, `p_lng` required. `p_accuracy` is OMITTED from the
/// map when unknown (null), so the database default (NULL) applies; the
/// function reads the provider identity from `auth.uid()` — never from a param.
library;

/// يبني خريطة معاملات `update_provider_order_location`.
Map<String, dynamic> buildUpdateProviderOrderLocationParams({
  required String orderId,
  required double latitude,
  required double longitude,
  double? accuracy,
}) {
  return {
    'p_order_id': orderId,
    'p_lat': latitude,
    'p_lng': longitude,
    'p_accuracy': ?accuracy,
  };
}
