import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/phone_utils.dart';

/// موقع الورشة المختار أثناء تسجيل مزوّد جديد.
///
/// `handle_new_user` لا يقرأ إحداثيات الورشة من `user_metadata`، وصفحة
/// التسجيل لا تملك جلسة بعد. لذلك نخزّن الاختيار محلياً ونطبّقه عبر
/// `set_provider_workplace` أول ما تُفتح لوحة المزوّد بجلسة صاحبه.
class PendingWorkplaceStore {
  PendingWorkplaceStore._();

  static final PendingWorkplaceStore instance = PendingWorkplaceStore._();

  static const String _key = 'pending_workplace_v1';

  /// يحفظ اختيار [phone] (المطبَّع) فوق أي اختيار سابق.
  Future<void> save({
    required String phone,
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    final normalized = PhoneUtils.normalize(phone);
    if (normalized.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'phone': normalized,
          'lat': latitude,
          'lng': longitude,
          'address': address,
        }),
      );
    } catch (e) {
      debugPrint('[PendingWorkplaceStore] save failed: $e');
    }
  }

  /// اختيار [phone] المخزَّن، أو null إن لم يوجد أو كان لرقم آخر.
  Future<PendingWorkplace?> readFor(String phone) async {
    final normalized = PhoneUtils.normalize(phone);
    if (normalized.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      if (map['phone']?.toString() != normalized) return null;
      final lat = (map['lat'] as num?)?.toDouble();
      final lng = (map['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      final address = map['address']?.toString();
      return PendingWorkplace(
        latitude: lat,
        longitude: lng,
        address: (address == null || address.isEmpty) ? null : address,
      );
    } catch (e) {
      debugPrint('[PendingWorkplaceStore] read failed: $e');
      return null;
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (e) {
      debugPrint('[PendingWorkplaceStore] clear failed: $e');
    }
  }
}

class PendingWorkplace {
  const PendingWorkplace({
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final double latitude;
  final double longitude;
  final String? address;
}
