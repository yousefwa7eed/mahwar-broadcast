import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/profile_cubit.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/provider_details.dart';
import '../../../l10n/app_localizations.dart';
import '../provider_map_appearance.dart';
import 'provider_map_pin.dart';

/// إعدادات الخريطة كما يراها المزوّد: نسبة ظهوره (محسوبة من بياناته الفعلية)،
/// ودرجة بروز علامته بمعاينة حيّة.
///
/// كل ما هنا محلي: لا يُكتب أي شيء على الخادم، والعميل يظل يرى الشكل
/// الأساسي. تخصيص ظهور المزوّد فعليًا للعملاء (تباين/أنيميشن/رسومات) ميزة
/// باقة مدفوعة لاحقًا.
Future<void> showProviderMapSettingsSheet(
  BuildContext context, {
  required MapPinProminence initialProminence,
  required ValueChanged<MapPinProminence> onProminenceChanged,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => ProviderMapSettingsSheet(
      initialProminence: initialProminence,
      onProminenceChanged: onProminenceChanged,
    ),
  );
}

class ProviderMapSettingsSheet extends StatefulWidget {
  const ProviderMapSettingsSheet({
    super.key,
    required this.initialProminence,
    required this.onProminenceChanged,
  });

  final MapPinProminence initialProminence;
  final ValueChanged<MapPinProminence> onProminenceChanged;

  @override
  State<ProviderMapSettingsSheet> createState() =>
      _ProviderMapSettingsSheetState();
}

class _ProviderMapSettingsSheetState extends State<ProviderMapSettingsSheet> {
  late MapPinProminence _prominence;
  Map<String, dynamic>? _providerRow;
  ProviderDetails? _details;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _prominence = widget.initialProminence;
    unawaited(_load());
  }

  /// مصدران فقط، كلاهما قراءة مسموحة للمزوّد نفسه: صفّه في `providers` (موقع
  /// الورشة والنشاط) وملفه العام عبر `get_provider_details` (الصورة والتخصصات
  /// والتقييمات). عند فشل أي جلب نعرض «—» بدل رقم مخترع.
  Future<void> _load() async {
    final client = Supabase.instance.client;
    final myId = client.auth.currentUser?.id;
    if (myId == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
      return;
    }
    try {
      final results = await Future.wait<Object?>([
        client
            .from('providers')
            .select('workplace_lat, workplace_lng, is_online, support_scope')
            .eq('id', myId)
            .maybeSingle(),
        client.rpc('get_provider_details', params: {'p_provider_id': myId}),
      ]);
      if (!mounted) return;
      final row = results[0] == null
          ? null
          : Map<String, dynamic>.from(results[0] as Map);
      final list = (results[1] as List?) ?? const [];
      final details = list.isEmpty
          ? null
          : ProviderDetails.fromJson(
              Map<String, dynamic>.from(list.first as Map),
            );
      setState(() {
        _providerRow = row;
        _details = details;
        _loading = false;
        _failed = row == null && details == null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// عناصر الظهور وأوزانها: مجموعها 100، والجزء المكتمل هو النسبة المعروضة.
  List<(String, int, bool)> _factors(AppLocalizations? l10n) {
    final row = _providerRow;
    final details = _details;
    final online = (row?['is_online'] as bool?) ?? details?.isOnline ?? false;
    final hasWorkplace =
        row?['workplace_lat'] != null && row?['workplace_lng'] != null;
    final hasAvatar =
        (details?.avatarUrl ?? '').trim().isNotEmpty ||
        (details?.avatarId ?? '').trim().isNotEmpty;
    final hasServices = details?.services.isNotEmpty ?? false;
    final hasRatings = (details?.ratingCount ?? 0) > 0;
    return [
      (l10n?.providerMapFactorOnline ?? 'حسابك متاح الآن', 30, online),
      (l10n?.providerMapFactorWorkplace ?? 'موقع الورشة محدد', 30, hasWorkplace),
      (l10n?.providerMapFactorAvatar ?? 'صورة شخصية', 10, hasAvatar),
      (l10n?.providerMapFactorServices ?? 'تخصصات مسجّلة', 15, hasServices),
      (l10n?.providerMapFactorRatings ?? 'تقييمات من العملاء', 15, hasRatings),
    ];
  }

  void _selectProminence(MapPinProminence value) {
    if (value == _prominence) return;
    setState(() => _prominence = value);
    widget.onProminenceChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final card = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final profileState = context.watch<ProfileCubit>().state;
    final profile = profileState is ProfileLoaded ? profileState.profile : null;

    final showFactors = !_loading && !_failed;
    final factors = showFactors
        ? _factors(l10n)
        : const <(String, int, bool)>[];
    final percent = factors
        .where((f) => f.$3)
        .fold<int>(0, (sum, f) => sum + f.$2);

    final details = _details;
    final pinLabel = (details?.workshopName ?? '').isNotEmpty
        ? details!.workshopName
        : (details?.fullName ?? '').isNotEmpty
        ? details!.fullName
        : (l10n?.serviceProvider ?? 'مقدم الخدمة');

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n?.providerMapSettingsTitle ?? 'إعدادات الخريطة',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, size: 20, color: secondary),
                ),
              ],
            ),
            Text(
              l10n?.providerMapSettingsSubtitle ??
                  'الإعدادات هنا على جهازك فقط، والعميل لسه شايف الشكل الأساسي. بروز إضافي وأنيميشن على الخريطة جاي ضمن باقة الظهور المدفوعة.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                height: 1.6,
                color: secondary,
              ),
            ),
            const SizedBox(height: 16),

            // نسبة الظهور — محسوبة من بيانات المزوّد الحالية فقط.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 68,
                        height: 68,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 68,
                              height: 68,
                              child: CircularProgressIndicator(
                                value: _loading || _failed
                                    ? 0
                                    : percent / 100,
                                strokeWidth: 7,
                                strokeCap: StrokeCap.round,
                                backgroundColor: AppColors.orangePrimary
                                    .withValues(alpha: 0.14),
                                color: AppColors.orangePrimary,
                              ),
                            ),
                            Text(
                              _loading || _failed ? '—' : '$percent%',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                fontFamily: 'Zain',
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.orangePrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n?.providerMapVisibilityTitle ??
                                  'نسبة ظهورك',
                              style: TextStyle(
                                fontFamily: 'Zain',
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: primary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _failed
                                  ? (l10n?.providerMapVisibilityFailed ??
                                        'تعذّر حساب نسبة الظهور')
                                  : (l10n?.providerMapVisibilityHint ??
                                        'مؤشر مبني على بياناتك الحالية — كل ما كمّلت العناصر دي، زاد ظهورك للعملاء.'),
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5,
                                height: 1.55,
                                color: secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_loading) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.orangePrimary.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ],
                  for (final factor in factors) ...[
                    const SizedBox(height: 8),
                    _FactorRow(
                      label: factor.$1,
                      weight: factor.$2,
                      met: factor.$3,
                      secondary: secondary,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            // درجة البروز — اختيار محلي يُعاين داخل الشاشة فقط.
            Text(
              l10n?.providerMapProminenceTitle ?? 'بروز علامتك',
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              l10n?.providerMapProminenceHint ??
                  'شكل علامتك على شاشتك — العميل مش شايف التعديل ده دلوقتي.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                height: 1.55,
                color: secondary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (index, value) in MapPinProminence.values.indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _ProminenceOption(
                      label: switch (value) {
                        MapPinProminence.calm =>
                          l10n?.providerMapProminenceCalm ?? 'هادئ',
                        MapPinProminence.balanced =>
                          l10n?.providerMapProminenceBalanced ?? 'متوازن',
                        MapPinProminence.bold =>
                          l10n?.providerMapProminenceBold ?? 'بارز',
                      },
                      selected: _prominence == value,
                      secondary: secondary,
                      onTap: () => _selectProminence(value),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 128,
              width: double.infinity,
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Center(
                child: ProviderMapPin(
                  label: pinLabel,
                  avatarId: details?.avatarId ?? profile?.avatarId,
                  avatarUrl: details?.avatarUrl ?? profile?.avatarUrl,
                  services: details?.services ?? const [],
                  prominence: _prominence,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                l10n?.providerMapPreviewNote ?? 'معاينة على جهازك فقط',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5,
                  color: secondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orangePrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n?.providerMapSettingsDone ?? 'تم',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactorRow extends StatelessWidget {
  const _FactorRow({
    required this.label,
    required this.weight,
    required this.met,
    required this.secondary,
  });

  final String label;
  final int weight;
  final bool met;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Icon(
          met
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 16,
          color: met ? AppColors.success : secondary.withValues(alpha: 0.55),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: met
                  ? (isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary)
                  : secondary,
            ),
          ),
        ),
        Text(
          '+$weight',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: secondary.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}

class _ProminenceOption extends StatelessWidget {
  const _ProminenceOption({
    required this.label,
    required this.selected,
    required this.secondary,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color secondary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.orangePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.orangePrimary
                : secondary.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.bold : FontWeight.w600,
            color: selected ? Colors.white : secondary,
          ),
        ),
      ),
    );
  }
}
