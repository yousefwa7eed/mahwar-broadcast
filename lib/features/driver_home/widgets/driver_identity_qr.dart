import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// حمولة QR هوية السائق.
///
/// في المرحلة 2 الكود يُعرض للمؤسسة/العميل كوسيلة تحقق من هوية السائق، ولا
/// يُفتح به أي شاشة بعد — لذلك لا يُرمَّز على هيئة رابط `mahwar://` حتى لا
/// يُسقط مسحه المستخدم في مسار غير موجود. عندما يُبنى الملف العام للسائق
/// (المرحلة 4) يُستبدل هذا بمرمّز رابط عميق منفصل.
String buildDriverIdentityPayload(String driverId) => 'MAHWAR-DRIVER:$driverId';

class DriverIdentityQr extends StatelessWidget {
  final String driverId;
  final bool isDark;

  const DriverIdentityQr({
    super.key,
    required this.driverId,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: QrImageView(
              data: buildDriverIdentityPayload(driverId),
              version: QrVersions.auto,
              size: 88,
              backgroundColor: Colors.white,
              padding: EdgeInsets.zero,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Colors.black,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Colors.black,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.driverLabel ?? 'السائق',
                  style: TextStyle(
                    fontFamily: isArabic ? 'Zain' : 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n?.driverIdentityQrHint ??
                      'أرِ هذا الكود للعميل للتحقق من هويتك.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.45,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
