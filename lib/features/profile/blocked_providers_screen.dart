import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/avatar_config.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/services/app_messenger.dart';
import '../../core/utils/link_opener.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../l10n/app_localizations.dart';

/// المزوّدون الذين حظرهم صاحب السيارة. الحظر يُخفي المزوّد من قوائم الإسناد
/// والخريطة على الخادم (`user_blocks` + `block_user`)، وهذه الشاشة هي المسار
/// الوحيد لإلغائه.
class BlockedProvidersScreen extends StatefulWidget {
  const BlockedProvidersScreen({super.key});

  @override
  State<BlockedProvidersScreen> createState() => _BlockedProvidersScreenState();
}

class _BlockedProvider {
  final String providerId;
  final String fullName;
  final String? workshopName;
  final String? avatarId;
  final String? avatarUrl;

  const _BlockedProvider({
    required this.providerId,
    required this.fullName,
    this.workshopName,
    this.avatarId,
    this.avatarUrl,
  });

  factory _BlockedProvider.fromJson(Map<String, dynamic> json) {
    return _BlockedProvider(
      providerId: json['provider_id'] as String,
      fullName: json['full_name'] as String? ?? '',
      workshopName: json['workshop_name'] as String?,
      avatarId: json['avatar_id'] as String?,
      avatarUrl: json['avatar_url'] as String?,
    );
  }

  String get displayName {
    final workshop = workshopName?.trim();
    if (workshop != null && workshop.isNotEmpty) return workshop;
    return fullName.isNotEmpty ? fullName : providerId;
  }
}

class _BlockedProvidersScreenState extends State<BlockedProvidersScreen> {
  final SupabaseClient _client = Supabase.instance.client;

  List<_BlockedProvider> _providers = [];
  bool _isLoading = true;
  String? _error;
  String? _busyProviderId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await _client.rpc('get_my_blocks');
      final rows = (response as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _providers = rows.map(_BlockedProvider.fromJson).toList();
        _isLoading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error =
            AppLocalizations.of(context)?.blockedProvidersLoadFailed ??
            'تعذّر تحميل قائمة المحظورين.';
      });
    }
  }

  Future<void> _unblock(_BlockedProvider provider) async {
    if (_busyProviderId != null) return;
    final l10n = AppLocalizations.of(context);

    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.unblockConfirmTitle ?? 'إلغاء حظر المزوّد؟',
      message: l10n?.unblockConfirmBody ?? 'هيظهر لك تاني في القوائم والخريطة.',
      confirmLabel: l10n?.unblockAction ?? 'إلغاء الحظر',
      confirmColor: AppColors.error,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busyProviderId = provider.providerId);
    try {
      await _client.rpc(
        'unblock_user',
        params: {'p_target': provider.providerId},
      );
      if (!mounted) return;
      setState(() {
        _providers = _providers
            .where((p) => p.providerId != provider.providerId)
            .toList();
        _busyProviderId = null;
      });
      AppMessenger.showToast(context, l10n?.unblockDone ?? 'تم إلغاء الحظر');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyProviderId = null);
      AppMessenger.showToast(
        context,
        l10n?.unblockFailed ?? 'تعذّر إلغاء الحظر. حاول مرة أخرى.',
        background: AppColors.error,
      );
      debugPrint('unblock_user failed: ${RpcErrorTranslator.translate(e, l10n)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: primary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.blockedProvidersTitle ?? 'المحظورون',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.orangePrimary,
                    ),
                  )
                : _error != null
                ? _buildMessage(
                    context,
                    isDark,
                    icon: Icons.error_outline,
                    text: _error!,
                  )
                : _providers.isEmpty
                ? _buildEmpty(context, isDark, l10n)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    itemCount: _providers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _buildRow(context, isDark, _providers[index]),
                  ),
          ),
          // تفاصيل سياسة الإبلاغ والحظر بنصّها الكامل على الموقع، تُفتح داخل
          // المتصفح المضمّن بدل الخروج من التطبيق.
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  final isEnglish =
                      Localizations.localeOf(context).languageCode == 'en';
                  LinkOpener.openInApp(
                    '${AppConfig.siteBaseUrl}'
                    '${isEnglish ? '/en' : ''}/standards#report',
                  );
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.orangePrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(
                  l10n?.blockedLearnMore ?? 'تفاصيل الإبلاغ والحظر',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.orangePrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, bool isDark, AppLocalizations? l10n) {
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.block_rounded,
              size: 46,
              color: secondary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 14),
            Text(
              l10n?.blockedProvidersEmptyTitle ?? 'مفيش حد محظور',
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n?.blockedProvidersEmptyBody ??
                  'لو حظرت مزوّدًا هيختفي من القوائم والخريطة، وتقدر تلغي الحظر من هنا في أي وقت.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                height: 1.6,
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required String text,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 44, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, bool isDark, _BlockedProvider provider) {
    final l10n = AppLocalizations.of(context);
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final busy = _busyProviderId == provider.providerId;

    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
        child: Row(
          children: [
            AvatarWidget(
              avatarId: provider.avatarId,
              role: 'provider',
              size: 44,
              photoUrl: provider.avatarUrl,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    provider.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  if (provider.workshopName != null &&
                      provider.fullName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        provider.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: secondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: busy ? null : () => _unblock(provider),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.orangePrimary,
                      ),
                    )
                  : Text(
                      l10n?.unblockAction ?? 'إلغاء الحظر',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.orangePrimary,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
