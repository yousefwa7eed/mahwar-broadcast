import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

class ServiceCategory {
  final String id;
  final String nameAr;
  final String nameEn;
  final IconData icon;
  final Color color;

  const ServiceCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.icon,
    required this.color,
  });
}

const List<ServiceCategory> kServiceCategories = [
  ServiceCategory(
    id: 'crane',
    nameAr: 'ونش S.O.S',
    nameEn: 'Crane S.O.S',
    icon: Icons.fire_truck_rounded,
    color: Color(0xFFFF6B00),
  ),
  ServiceCategory(
    id: 'tires',
    nameAr: 'خدمات الإطارات',
    nameEn: 'Tire Services',
    icon: Icons.tire_repair_rounded,
    color: Color(0xFF28A745),
  ),
  ServiceCategory(
    id: 'fuel',
    nameAr: 'تزويد بنزين',
    nameEn: 'Fuel Delivery',
    icon: Icons.local_gas_station_rounded,
    color: Color(0xFF007BFF),
  ),
  ServiceCategory(
    id: 'battery',
    nameAr: 'بطاريات / كهرباء',
    nameEn: 'Battery / Electric',
    icon: Icons.battery_charging_full_rounded,
    color: Color(0xFF6F42C1),
  ),
  ServiceCategory(
    id: 'mechanic',
    nameAr: 'ميكانيكي طوارئ',
    nameEn: 'Emergency Mechanic',
    icon: Icons.build_rounded,
    color: Color(0xFFDC3545),
  ),
];

class ServicesGrid extends StatelessWidget {
  final Function(ServiceCategory) onServiceTap;

  const ServicesGrid({super.key, required this.onServiceTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // العنوان خارج الإطار — الإطار يضمّ شبكة الأزرار وحدها.
          Text(
            l10n?.emergencyServices ?? 'خدمات الطوارئ',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // على التابلت يبقى صفّان بثلاثة أعمدة لكن بخلايا أعرض وأقصر
                // وأيقونات أكبر — لا صفّ واحد بستة أعمدة مضغوطة.
                final wide = constraints.maxWidth >= 560;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: wide ? 12 : 8,
                    crossAxisSpacing: wide ? 12 : 8,
                    childAspectRatio: wide ? 1.9 : 0.95,
                  ),
                  // خمس خدمات + مربع «قريباً»: صفّان بثلاثة أعمدة دائمًا.
                  itemCount: kServiceCategories.length + 1,
                  itemBuilder: (context, index) {
                    if (index == kServiceCategories.length) {
                      return _ComingSoonCard(
                        isDark: isDark,
                        l10n: l10n,
                        large: wide,
                        onTap: () => context.push('/more-services'),
                      );
                    }
                    final service = kServiceCategories[index];
                    return _ServiceCard(
                      service: service,
                      isDark: isDark,
                      large: wide,
                      onTap: () => onServiceTap(service),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final ServiceCategory service;
  final bool isDark;
  final VoidCallback onTap;

  /// حجم كبير لخلايا التابلت: أيقونة أوسع وخط أوضح.
  final bool large;

  const _ServiceCard({
    required this.service,
    required this.isDark,
    required this.onTap,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: _TileSurface(
        isDark: isDark,
        child: LayoutBuilder(
          builder: (context, constraints) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: constraints.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: EdgeInsets.all(large ? 16 : 12),
                    decoration: BoxDecoration(
                      // نمط iOS: أيقونة بيضاء فوق تدرّج مطفي بلون الخدمة نفسه —
                      // التمييز يأتي من درجة اللون، لا من لمعانه.
                      borderRadius: BorderRadius.circular(large ? 16 : 13),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _mutedGradient(service.color, isDark: isDark),
                      ),
                    ),
                    child: Icon(
                      service.icon,
                      color: Colors.white,
                      size: large ? 36 : 28,
                    ),
                  ),
                  SizedBox(height: large ? 10 : 8),
                  Text(
                    Localizations.localeOf(context).languageCode == 'ar'
                        ? service.nameAr
                        : service.nameEn,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: large ? 13 : 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// سطح الزر: حافة بتدرّج فاتح أعلى-يسار وغامق أسفل-يمين توحي بالبروز،
/// وتعبئة بتدرّج خفيف من الداخل. عمق بالضوء والظل فقط — بلا gloss ولا ظل قوي.
class _TileSurface extends StatelessWidget {
  final bool isDark;
  final Widget child;

  const _TileSurface({required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF45484D), Color(0xFF26282B)]
              : const [Color(0xFFFFFFFF), Color(0xFFDFE3E8)],
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF26292D), Color(0xFF1A1C1F)]
                : const [Color(0xFFFFFFFF), Color(0xFFF2F4F7)],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// مربع «قريباً المزيد من الخدمات»: يكمل شكل الشبكة صفّين بثلاثة أعمدة،
/// ولا يُنقر — لونه وأيقونته أهدأ من الخدمات الفعلية حتى لا يبدو خدمة متاحة.
class _ComingSoonCard extends StatelessWidget {
  final bool isDark;
  final AppLocalizations? l10n;
  final VoidCallback? onTap;
  final bool large;

  const _ComingSoonCard({
    required this.isDark,
    required this.l10n,
    this.onTap,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _TileSurface(
        isDark: isDark,
        child: LayoutBuilder(
          builder: (context, constraints) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: constraints.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: EdgeInsets.all(large ? 16 : 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(large ? 16 : 13),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          muted.withValues(alpha: isDark ? 0.18 : 0.12),
                          muted.withValues(alpha: 0.05),
                        ],
                      ),
                      border: Border.all(
                        color: muted.withValues(alpha: isDark ? 0.18 : 0.12),
                      ),
                    ),
                    child: Icon(
                      Icons.more_horiz_rounded,
                      color: muted,
                      size: large ? 36 : 28,
                    ),
                  ),
                  SizedBox(height: large ? 10 : 8),
                  Text(
                    l10n?.comingSoonMoreServices ?? 'قريباً المزيد من الخدمات',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: large ? 13 : 11,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// تدرّج مطفي مشتق من لون الخدمة: نُطفئ التشبّع ونرفع الإضاءة في الطرف الفاتح،
/// فيبقى لكل خدمة لونها المميّز دون لمعان — والأبيض هو ما يبرز فوقه.
List<Color> _mutedGradient(Color base, {required bool isDark}) {
  final hsl = HSLColor.fromColor(base);
  final light = hsl
      .withLightness((hsl.lightness + 0.18).clamp(0.0, 1.0))
      .withSaturation((hsl.saturation * 0.78).clamp(0.0, 1.0))
      .toColor();
  final deep = hsl
      .withLightness((hsl.lightness + 0.03).clamp(0.0, 1.0))
      .withSaturation((hsl.saturation * 0.70).clamp(0.0, 1.0))
      .toColor();

  // في الوضع الداكن نهدّئ الشفافية قليلاً ليندمج التدرّج مع سطح الزر الداكن.
  if (!isDark) return [light, deep];
  return [
    light.withValues(alpha: 0.85),
    deep.withValues(alpha: 0.85),
  ];
}
