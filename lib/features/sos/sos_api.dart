import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/order.dart';
import '../../core/utils/supabase_time.dart';
import 'sos_params.dart';

/// مزوّد نجدة كما يعيده الخادم في `sos_preview` / `sos_status`.
///
/// الرقم يصل فقط بعد القبول (status = confirmed) — نفس لحظة فتح الرقم عبر
/// `get_order_contact`. قبل ذلك يكون `phoneNumber` فارغاً دائماً من الخادم.
class SosProviderInfo {
  final String id;
  final String? fullName;
  final String? workshopName;
  final String? avatarId;
  final String? avatarUrl;
  final double? avgRating;
  final int ratingCount;
  final String? phoneNumber;
  final double? distanceMeters;
  final int? etaMinutes;
  final int completedOrders;

  const SosProviderInfo({
    required this.id,
    this.fullName,
    this.workshopName,
    this.avatarId,
    this.avatarUrl,
    this.avgRating,
    this.ratingCount = 0,
    this.phoneNumber,
    this.distanceMeters,
    this.etaMinutes,
    this.completedOrders = 0,
  });

  factory SosProviderInfo.fromJson(Map<String, dynamic> json) {
    return SosProviderInfo(
      id: json['id'] as String,
      fullName: json['full_name'] as String?,
      workshopName: json['workshop_name'] as String?,
      avatarId: json['avatar_id'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      avgRating: (json['avg_rating'] as num?)?.toDouble(),
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      phoneNumber: json['phone_number'] as String?,
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
      etaMinutes: (json['eta_minutes'] as num?)?.toInt(),
      completedOrders: (json['completed_orders'] as num?)?.toInt() ?? 0,
    );
  }

  /// الاسم المعروض: اسم الورشة إن وُجد، ثم الاسم الشخصي.
  String? get displayName {
    final workshop = workshopName?.trim();
    if (workshop != null && workshop.isNotEmpty) return workshop;
    final name = fullName?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }
}

/// رقم ونش مسجّل في التطبيق يُعرض كخيار أخير عند تعذّر العثور على مزوّد.
class SosFallbackProvider {
  final String? fullName;
  final String? workshopName;
  final String phoneNumber;
  final double? distanceMeters;

  const SosFallbackProvider({
    this.fullName,
    this.workshopName,
    required this.phoneNumber,
    this.distanceMeters,
  });

  factory SosFallbackProvider.fromJson(Map<String, dynamic> json) {
    return SosFallbackProvider(
      fullName: json['full_name'] as String?,
      workshopName: json['workshop_name'] as String?,
      phoneNumber: (json['phone_number'] as String?) ?? '',
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
    );
  }

  String? get displayName {
    final workshop = workshopName?.trim();
    if (workshop != null && workshop.isNotEmpty) return workshop;
    final name = fullName?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }
}

/// نافذة العرض الحالية (محاولة من محاولتين، بدقيقتين لكل منهما).
class SosDispatchInfo {
  final int attempt;
  final int attemptsMax;
  final String? outcome;
  final DateTime? expiresAt;
  final int windowSeconds;
  final int secondsLeft;

  const SosDispatchInfo({
    required this.attempt,
    this.attemptsMax = sosMaxAttempts,
    this.outcome,
    this.expiresAt,
    this.windowSeconds = sosWindowSeconds,
    this.secondsLeft = 0,
  });

  factory SosDispatchInfo.fromJson(Map<String, dynamic> json) {
    return SosDispatchInfo(
      attempt: (json['attempt'] as num?)?.toInt() ?? 1,
      attemptsMax: (json['attempts_max'] as num?)?.toInt() ?? sosMaxAttempts,
      outcome: json['outcome'] as String?,
      expiresAt: parseSupabaseTimestamp(json['expires_at']),
      windowSeconds:
          (json['window_seconds'] as num?)?.toInt() ?? sosWindowSeconds,
      secondsLeft: (json['seconds_left'] as num?)?.toInt() ?? 0,
    );
  }
}

/// الحالة الموحّدة لطلب نجدة كما يعيدها `sos_status` / `request_sos`.
class SosStatusSnapshot {
  final Order order;
  final SosDispatchInfo? dispatch;
  final SosProviderInfo? provider;
  final List<SosFallbackProvider> fallback;

  const SosStatusSnapshot({
    required this.order,
    this.dispatch,
    this.provider,
    this.fallback = const [],
  });

  factory SosStatusSnapshot.fromJson(Map<String, dynamic> json) {
    final orderJson = json['order'];
    if (orderJson is! Map) {
      throw const FormatException('sos_status: order missing');
    }
    return SosStatusSnapshot(
      order: Order.fromJson(Map<String, dynamic>.from(orderJson)),
      dispatch: json['dispatch'] is Map
          ? SosDispatchInfo.fromJson(
              Map<String, dynamic>.from(json['dispatch'] as Map),
            )
          : null,
      provider: json['provider'] is Map
          ? SosProviderInfo.fromJson(
              Map<String, dynamic>.from(json['provider'] as Map),
            )
          : null,
      fallback: _parseFallback(json['fallback']),
    );
  }

  bool get isSearching =>
      order.status == OrderStatus.pending && order.providerId != null;

  bool get isAccepted => order.status == OrderStatus.confirmed;

  bool get isFailed =>
      order.status == OrderStatus.cancelled ||
      order.status == OrderStatus.rejectedByProvider ||
      order.status == OrderStatus.rejectedByOwner;
}

/// نتيجة `sos_preview`: المزوّد الذي سيُرسل إليه الطلب (أو لا أحد) قبل إنشاءه.
class SosPreview {
  final SosProviderInfo? provider;
  final List<SosFallbackProvider> fallback;
  final int windowSeconds;
  final int attemptsMax;

  const SosPreview({
    this.provider,
    this.fallback = const [],
    this.windowSeconds = sosWindowSeconds,
    this.attemptsMax = sosMaxAttempts,
  });

  factory SosPreview.fromJson(Map<String, dynamic> json) {
    return SosPreview(
      provider: json['provider'] is Map
          ? SosProviderInfo.fromJson(
              Map<String, dynamic>.from(json['provider'] as Map),
            )
          : null,
      fallback: _parseFallback(json['fallback']),
      windowSeconds:
          (json['window_seconds'] as num?)?.toInt() ?? sosWindowSeconds,
      attemptsMax: (json['attempts_max'] as num?)?.toInt() ?? sosMaxAttempts,
    );
  }
}

List<SosFallbackProvider> _parseFallback(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((row) => SosFallbackProvider.fromJson(Map<String, dynamic>.from(row)))
      .where((p) => p.phoneNumber.isNotEmpty)
      .toList(growable: false);
}

/// عميل دوال النجدة الفورية — كل القرارات (اختيار المزوّد، النوافذ، التوزيع)
/// على الخادم؛ هذا الملف ينقل النتيجة فقط.
class SosApi {
  SosApi(this._client);

  final SupabaseClient _client;

  /// ما سيراه العميل قبل الإنشاء. لا يُنشئ أي صف. [serviceTypeId] يوجّه
  /// التوزيع لمزوّدي تلك الخدمة (ونش افتراضيًا) — انظر `sos_params.dart`.
  Future<SosPreview> preview({
    required double latitude,
    required double longitude,
    String? serviceTypeId,
  }) async {
    final response = await _client.rpc(
      'sos_preview',
      params: buildSosPreviewParams(
        latitude: latitude,
        longitude: longitude,
        serviceTypeId: serviceTypeId,
      ),
    );
    return SosPreview.fromJson(Map<String, dynamic>.from(response as Map));
  }

  /// موافقة العميل النهائية: يُنشأ الطلب ويُعرض على أول مزوّد.
  Future<SosStatusSnapshot> request({
    required double latitude,
    required double longitude,
    String? problem,
    String? addressText,
    String? vehicleId,
    String? serviceTypeId,
  }) async {
    final response = await _client.rpc(
      'request_sos',
      params: buildRequestSosParams(
        latitude: latitude,
        longitude: longitude,
        problem: problem,
        addressText: addressText,
        vehicleId: vehicleId,
        serviceTypeId: serviceTypeId,
      ),
    );
    return SosStatusSnapshot.fromJson(
      Map<String, dynamic>.from(response as Map),
    );
  }

  Future<SosStatusSnapshot> status(String orderId) async {
    final response = await _client.rpc(
      'sos_status',
      params: buildSosStatusParams(orderId),
    );
    return SosStatusSnapshot.fromJson(
      Map<String, dynamic>.from(response as Map),
    );
  }

  /// قبول المزوّد. قد يعيد طلباً بحالة جديدة (pending لمزوّد آخر) لو صار
  /// المزوّد مشغولاً في اللحظة نفسها — لذلك تُقرأ الحالة بعده دائماً.
  Future<Order> accept(String orderId, {int? etaMinutes}) async {
    final response = await _client.rpc(
      'sos_accept',
      params: buildSosAcceptParams(orderId: orderId, etaMinutes: etaMinutes),
    );
    return Order.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<void> decline(String orderId) async {
    await _client.rpc(
      'sos_decline',
      params: buildSosOrderActionParams(orderId),
    );
  }

  Future<void> cancel(String orderId) async {
    await _client.rpc(
      'sos_cancel',
      params: buildSosOrderActionParams(orderId),
    );
  }

  Future<Order> withdraw(String orderId) async {
    final response = await _client.rpc(
      'sos_provider_withdraw',
      params: buildSosOrderActionParams(orderId),
    );
    return Order.fromJson(Map<String, dynamic>.from(response as Map));
  }

  /// رقم العميل للمزوّد المعيَّن بعد القبول — عبر الدالة القائمة وحدها
  /// (لا يُقرأ الهاتف من الجداول مباشرة أبداً).
  Future<String?> ownerContact(String orderId) async {
    final response = await _client.rpc(
      'get_order_contact',
      params: buildSosOrderActionParams(orderId),
    );
    final phone = response?.toString().trim() ?? '';
    return phone.isEmpty ? null : phone;
  }

  /// أرقام أوناش مسجّلة في التطبيق — الخيار الأخير عند نفاد المحاولتين.
  Future<List<SosFallbackProvider>> fallbackProviders({
    required double latitude,
    required double longitude,
  }) async {
    final response = await _client.rpc(
      'sos_fallback_providers',
      params: buildSosFallbackParams(latitude: latitude, longitude: longitude),
    );
    return _parseFallback(response);
  }
}
