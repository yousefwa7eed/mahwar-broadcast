import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/notification_model.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/device_identity.dart';
import '../../core/widgets/grouped_card.dart';
import '../../core/widgets/osm_tile_layer.dart';
import '../../l10n/app_localizations.dart';

/// تفاصيل حدث «تسجيل الدخول من جهاز جديد»: وقت الحدث ومنصّة الجهاز ومعرّفه،
/// وخريطة بموقع الدخول (أيقونة هاتف) إن كانت الصلاحية ممنوحة على الجهاز الجديد.
///
/// من هنا يستطيع صاحب الحساب على جهازه الأصلي إنهاء جلسة الجهاز الآخر
/// (`revoke_device_session`) وتغيير كلمة المرور إن لم يعرف الجهاز.
///
/// تُفتح بالمعرّف من شاشة الإشعارات أو من إشعار الدفع، وتجلب الصفّ مقيّدًا
/// بـ `user_id` الجلسة الحالية — فلا تُفتح تفاصيل إشعار حساب آخر.
class DeviceLoginDetailsScreen extends StatefulWidget {
  const DeviceLoginDetailsScreen({super.key, required this.notificationId});

  final String notificationId;

  @override
  State<DeviceLoginDetailsScreen> createState() =>
      _DeviceLoginDetailsScreenState();
}

class _DeviceLoginDetailsScreenState extends State<DeviceLoginDetailsScreen> {
  NotificationModel? _notification;
  String? _myDeviceId;
  bool _isLoading = true;
  bool _failed = false;
  bool _isSigningOut = false;
  bool _signedOut = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _failed = true;
        });
      }
      return;
    }
    try {
      final row = await client
          .from('notifications')
          .select()
          .eq('id', widget.notificationId)
          .eq('user_id', userId)
          .maybeSingle();
      final myDeviceId = await DeviceIdentity.instance.get();
      if (!mounted) return;
      final model = row == null ? null : NotificationModel.fromJson(row);
      setState(() {
        _notification = model;
        _myDeviceId = myDeviceId;
        _isLoading = false;
        _failed = model == null;
      });
      if (model != null && !model.isRead) {
        context.read<NotificationCubit>().markAsRead(model.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _failed = true;
      });
    }
  }

  /// الحدث نفسه من الجهاز الذي يحمله المستخدم الآن؟ في هذه الحالة لا معنى
  /// لعرض «تسجيل خروج الجهاز».
  bool get _isOwnDevice {
    final id = _notification?.deviceId;
    return id != null && id == _myDeviceId;
  }

  bool get _canSignOut {
    final id = _notification?.deviceId;
    return !_isOwnDevice && id != null && id.isNotEmpty;
  }

  Future<void> _confirmSignOut() async {
    final deviceId = _notification?.deviceId;
    if (deviceId == null || _isSigningOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l = AppLocalizations.of(dialogContext);
        return AlertDialog(
          title: Text(
            l?.deviceLoginSignOutConfirmTitle ?? 'تسجيل خروج الجهاز؟',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            l?.deviceLoginSignOutConfirmBody ??
                'هيتم إنهاء الجلسة على الجهاز التاني خلال دقيقة. الطلبات اللي '
                    'اتعملت من الجهاز ده هتفضل مربوطة بيه.',
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l?.cancel ?? 'إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                l?.deviceLoginSignOutConfirm ?? 'تسجيل الخروج',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSigningOut = true);
    try {
      await Supabase.instance.client.rpc(
        'revoke_device_session',
        params: {
          'p_device_id': deviceId,
          'p_my_device_id': _myDeviceId,
        },
      );
      if (!mounted) return;
      setState(() {
        _isSigningOut = false;
        _signedOut = true;
      });
      AppMessenger.showSuccessToast(
        context,
        AppLocalizations.of(context)?.deviceLoginSignedOut ??
            'تم إنهاء الجلسة على الجهاز الآخر',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSigningOut = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
        background: AppColors.error,
      );
    }
  }

  String _formatDateTime(DateTime? value) {
    final local = value?.toLocal();
    if (local == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String _platformLabel(String? platform) {
    final l = AppLocalizations.of(context);
    switch (platform) {
      case 'android':
        return l?.deviceLoginPlatformAndroid ?? 'أندرويد';
      case 'ios':
        return l?.deviceLoginPlatformIos ?? 'آيفون';
      case 'web':
        return l?.deviceLoginPlatformWeb ?? 'متصفح';
      default:
        return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: primary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.deviceLoginDetailsTitle ?? 'تفاصيل تسجيل الدخول',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.orangePrimary,
                ),
              )
            : _failed || _notification == null
                ? _buildFailure(l10n, secondary)
                : _buildDetails(isDark, l10n, primary, secondary),
      ),
    );
  }

  Widget _buildFailure(AppLocalizations? l10n, Color secondary) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.info_outline_rounded, size: 48, color: secondary),
            const SizedBox(height: 12),
            Text(
              l10n?.deviceLoginLoadFailed ??
                  'تعذّر تحميل تفاصيل الدخول. حاول مرة أخرى.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Cairo', fontSize: 14, color: secondary),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _failed = false;
                });
                _load();
              },
              child: Text(l10n?.retry ?? 'إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetails(
    bool isDark,
    AppLocalizations? l10n,
    Color primary,
    Color secondary,
  ) {
    final notification = _notification!;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        0,
        8,
        0,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.notifPending.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.devices_rounded,
                  color: AppColors.notifPending,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.localizedTitle(l10n),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.localizedBody(l10n),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        height: 1.6,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      notification.timeAgo(null, l10n),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: secondary.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GroupedCard(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            _infoRow(
              icon: Icons.smartphone_rounded,
              label: l10n?.deviceLoginDeviceRow ?? 'الجهاز',
              value: _platformLabel(notification.devicePlatform),
              primary: primary,
              secondary: secondary,
              isDark: isDark,
            ),
            _infoRow(
              icon: Icons.fingerprint_rounded,
              label: l10n?.deviceLoginDeviceIdRow ?? 'معرّف الجهاز',
              value: _shortDeviceId(notification.deviceId),
              primary: primary,
              secondary: secondary,
              isDark: isDark,
            ),
            _infoRow(
              icon: Icons.schedule_rounded,
              label: l10n?.deviceLoginTimeRow ?? 'وقت الدخول',
              value: _formatDateTime(notification.createdAt),
              primary: primary,
              secondary: secondary,
              isDark: isDark,
            ),
          ],
        ),
        const SizedBox(height: 18),
        GroupedCard(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            if (_canSignOut && !_signedOut)
              ListTile(
                leading: _rowIcon(Icons.logout_rounded, AppColors.error),
                title: Text(
                  l10n?.deviceLoginSignOutDevice ?? 'تسجيل خروج هذا الجهاز',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
                trailing: _isSigningOut
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.error,
                        ),
                      )
                    : null,
                onTap: _isSigningOut ? null : _confirmSignOut,
              ),
            if (_signedOut)
              ListTile(
                leading: _rowIcon(Icons.check_circle_rounded, AppColors.success),
                title: Text(
                  l10n?.deviceLoginSignedOut ?? 'تم إنهاء الجلسة على الجهاز الآخر',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
                ),
              ),
            ListTile(
              leading: _rowIcon(Icons.lock_reset_rounded, AppColors.orangePrimary),
              title: Text(
                l10n?.deviceLoginChangePassword ?? 'تغيير كلمة المرور',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
              trailing: Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: secondary,
              ),
              onTap: () => context.push('/profile/change-password'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _isOwnDevice
                ? (l10n?.deviceLoginThisDevice ??
                    'الدخول ده حصل من نفس الجهاز اللي بتستخدمه دلوقتي.')
                : (l10n?.deviceLoginIfUnknown ??
                    'لو مش عارف الجهاز ده، غيّر كلمة المرور على طول وسجّل خروجه.'),
            textAlign: TextAlign.start,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              height: 1.6,
              color: secondary,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildMap(context, notification, l10n, secondary),
        ),
      ],
    );
  }

  /// خريطة ثابتة (بلا سحب) بموقع لحظة الدخول — أو البديل الهادئ إن غاب الموقع
  /// (الصلاحية كانت مقفولة على الجهاز الجديد وقت الدخول).
  Widget _buildMap(
    BuildContext context,
    NotificationModel notification,
    AppLocalizations? l10n,
    Color secondary,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final lat = notification.loginLatitude;
    final lng = notification.loginLongitude;
    final title = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        l10n?.deviceLoginLocationSection ?? 'مكان الدخول',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        ),
      ),
    );

    if (lat == null || lng == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          Container(
            height: 132,
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              borderRadius: BorderRadius.circular(GroupedCard.radius),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off_rounded, size: 30, color: secondary),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    l10n?.deviceLoginLocationUnknown ??
                        'مكان التسجيل غير متاح — صلاحية الموقع كانت مقفولة وقت '
                            'الدخول.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final point = LatLng(lat, lng);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        Container(
          height: 190,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GroupedCard.radius),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: FlutterMap(
            options: MapOptions(
              initialCenter: point,
              initialZoom: 15,
              interactionOptions:
                  const InteractionOptions(flags: InteractiveFlag.none),
            ),
            children: [
              const OsmTileLayer(),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point,
                    width: 54,
                    height: 54,
                    child: Stack(
                      alignment: Alignment.center,
                      children: const [
                        Icon(
                          Icons.location_on_rounded,
                          size: 54,
                          color: AppColors.orangePrimary,
                        ),
                        Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: Icon(
                            Icons.smartphone_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rowIcon(IconData icon, Color color) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color primary,
    required Color secondary,
    required bool isDark,
  }) {
    return ListTile(
      leading: _rowIcon(icon, AppColors.orangePrimary),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          color: secondary,
        ),
      ),
      subtitle: Text(
        value,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: primary,
        ),
      ),
    );
  }

  /// المعرّف الخام UUID عشوائي وغير مفيد للقراءة — نعرض أول 8 خانات فقط.
  String _shortDeviceId(String? id) {
    if (id == null || id.isEmpty) return '—';
    final short = id.replaceAll('-', '');
    return short.length <= 8 ? short.toUpperCase() : '${short.substring(0, 8).toUpperCase()}…';
  }
}
