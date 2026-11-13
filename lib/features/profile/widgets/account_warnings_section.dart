import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/report_categories.dart';
import '../../../l10n/app_localizations.dart';

/// تحذيرات الحساب — تظهر فقط لما يكون فيه تحذير مؤكد من الإدارة.
/// التحذير لا يُنشأ إلا بعد ما الأدمن يراجع الشكوى ويتأكد منها، والنص اللي
/// بيكتبه الأدمن هو اللي بيوصل هنا وفي الإشعار.
class AccountWarningsSection extends StatefulWidget {
  const AccountWarningsSection({super.key});

  @override
  State<AccountWarningsSection> createState() => _AccountWarningsSectionState();
}

class _AccountWarningsSectionState extends State<AccountWarningsSection> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _warnings = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await Supabase.instance.client.rpc(
        'get_my_warnings',
        params: {'p_limit': 20},
      );
      if (!mounted) return;
      setState(() {
        _warnings = (rows as List<dynamic>)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList(growable: false);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _warnings = const [];
      });
    }
  }

  String _formatDate(Object? raw) {
    final dt = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _warnings.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
            child: Row(
              children: [
                Text(
                  l10n?.warningsSectionTitle ?? 'تحذيرات الحساب',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '${_warnings.length}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ..._warnings.map((warning) {
            final category = reportCategoryLabel(
              warning['category']?.toString() ?? 'other',
              l10n,
            );
            final message = warning['message']?.toString().trim() ?? '';
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.gpp_maybe_rounded,
                        size: 17,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          category,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                      Text(
                        _formatDate(warning['created_at']),
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      message,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        height: 1.6,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2, top: 2),
            child: TextButton.icon(
              onPressed: () => context.push('/standards'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              icon: const Icon(Icons.rule_rounded, size: 17),
              label: Text(
                l10n?.warningsReviewHint ??
                    'راجع معايير الاستخدام والتزم بها لتجنّب حظر الحساب.',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
