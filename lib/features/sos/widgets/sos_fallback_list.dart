import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/distance_format.dart';
import '../../../l10n/app_localizations.dart';
import '../sos_api.dart';

/// قائمة أرقام أوناش مسجّلة في التطبيق — الخيار الأخير عند تعذّر قبول أي
/// مزوّد ضمن المحاولتين. الاتصال مباشر بين العميل وصاحب الونش.
class SosFallbackList extends StatelessWidget {
  const SosFallbackList({super.key, required this.providers});

  final List<SosFallbackProvider> providers;

  Future<void> _call(BuildContext context, String phone) async {
    try {
      await launchUrl(Uri.parse('tel:$phone'));
    } catch (_) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      AppMessengerFallback.show(
        context,
        l10n?.sosCallFailed ?? 'تعذّر فتح تطبيق الاتصال',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (providers.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.sosFallbackTitle ?? 'أرقام أوناش مسجّلة',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 10),
        ...providers.map((provider) {
          final name = provider.displayName ??
              (l10n?.sosProviderFallbackName ?? 'مزوّد النجدة');
          final distance = formatApproxDistance(
            provider.distanceMeters,
            meterUnit: l10n?.m ?? 'م',
            kmUnit: l10n?.km ?? 'كم',
          );
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.local_shipping_outlined,
                  size: 22,
                  color: AppColors.sosBlue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$distance · ${provider.phoneNumber}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _call(context, provider.phoneNumber),
                  icon: const Icon(Icons.call_rounded, size: 16),
                  label: Text(
                    l10n?.sosCall ?? 'اتصال',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

/// توست محايد بلا اعتماد على Overlay — يعمل حتى داخل بطاقة صغيرة.
class AppMessengerFallback {
  static void show(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text, style: const TextStyle(fontFamily: 'Cairo')),
      ),
    );
  }
}
