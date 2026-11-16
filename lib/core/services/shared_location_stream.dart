import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../settings/app_settings_cubit.dart';
import 'shared_location_settings.dart';

/// تيار موقع واحد مشترك بين العميل والمزوّد.
///
/// سبب وجوده: المشاركون (`OwnerLocationSharer` / `ProviderOrderLocationSharer`)
/// يطلبون بثّاً واحداً لا بثّين، فتبقى خدمة الموقع الأمامية واحدة على أندرويد
/// ويصل نفس التحديث للجميع. كل من يبدأ المشاركة يستدعي [acquire]، وينتهي بـ
/// [release] — والتيار يُوقف نفسه حين لا يبقى مستهلك.
class SharedLocationStream {
  SharedLocationStream._();

  static final SharedLocationStream instance = SharedLocationStream._();

  /// آخر تحديد وصل من النظام؛ null قبل أول تحديث أو بعد التوقّف.
  final ValueNotifier<Position?> lastFix = ValueNotifier<Position?>(null);

  StreamSubscription<Position>? _sub;
  int _refs = 0;
  bool _starting = false;

  bool get active => _sub != null;

  Future<void> acquire() async {
    _refs++;
    if (_sub != null || _starting) return;
    await _start();
  }

  void release() {
    if (_refs > 0) _refs--;
    if (_refs == 0) _stop();
  }

  /// إعادة محاولة بعد فشل (إذن رُفض ثم مُنح، أو خدمة أُعيد تشغيلها). يستدعيها
  /// المؤقّت الدوري في المشاركين، فلا حاجة لحلقة إعادة محاولة خاصة.
  Future<void> ensureActive() async {
    if (_refs == 0 || _sub != null || _starting) return;
    await _start();
  }

  Future<void> _start() async {
    _starting = true;
    try {
      final l10n = await _loadL10n();
      final settings = buildSharedLocationSettings(
        notificationTitle: l10n?.foregroundLocationTitle ?? 'محور — في طلب جاري',
        notificationText:
            l10n?.foregroundLocationBody ??
            'بنشارك موقعك مع الطرف الآخر لحد ما الطلب يخلص.',
        notificationChannelName:
            l10n?.foregroundLocationTitle ?? 'محور — في طلب جاري',
      );
      _sub = Geolocator.getPositionStream(locationSettings: settings).listen(
        (position) => lastFix.value = position,
        onError: (_) {
          // إذن مرفوض أو خدمة مقفولة: نتوقّف بلا حلقة إعادة — المؤقّت الدوري
          // في المشارك يعيد المحاولة بعد دقيقة عبر ensureActive.
          _sub?.cancel();
          _sub = null;
        },
        cancelOnError: true,
      );
    } catch (_) {
      _sub = null;
    } finally {
      _starting = false;
    }
  }

  void _stop() {
    _sub?.cancel();
    _sub = null;
    lastFix.value = null;
  }

  Future<AppLocalizations?> _loadL10n() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(AppSettingsCubit.localeStorageKey);
      return await AppLocalizations.delegate.load(
        Locale(code == 'en' ? 'en' : 'ar'),
      );
    } catch (_) {
      return null;
    }
  }
}
