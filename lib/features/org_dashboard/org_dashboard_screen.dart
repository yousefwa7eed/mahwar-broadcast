import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/notification_model.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/services/service_type_directory.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../l10n/app_localizations.dart';
import 'org_dashboard_data.dart';
import 'widgets/org_account_type_card.dart';
import 'widgets/org_code_card.dart';
import 'widgets/org_requests_section.dart';
import 'widgets/org_readiness_card.dart';
import 'widgets/org_section_card.dart';
import 'widgets/org_settings_card.dart';
import 'widgets/org_unit_editor_sheet.dart';
import 'widgets/org_units_section.dart';
import 'widgets/org_workshop_header.dart';
import 'widgets/specializations_card.dart';
import 'widgets/workshop_info_card.dart';

/// صفحة «ورشتي»: لوحة المؤسسة وبيانات الورشة وتخصصاتها في صفحة واحدة.
///
/// القراءات عبر `get_my_org` / `list_org_units` / `list_org_join_requests`،
/// والكتابات عبر RPCs مغلقة داخل بطاقاتها؛ بيانات الورشة وتخصصاتها تُحفظ من
/// بطاقتيهما بنفس مسارات الشاشتين السابقتين.
class OrgDashboardScreen extends StatefulWidget {
  const OrgDashboardScreen({super.key});

  @override
  State<OrgDashboardScreen> createState() => _OrgDashboardScreenState();
}

class _OrgDashboardScreenState extends State<OrgDashboardScreen>
    with WidgetsBindingObserver {
  final SupabaseClient _client = Supabase.instance.client;

  /// إشعارات تغيّر أرقام/قوائم المؤسسة — نعيد الجلب بدل انتظار السحب.
  StreamSubscription<NotificationModel>? _orgNotifs;

  /// قنوات البيانات القابلة للقراءة المباشرة (ورشة/تخصصات/مواعيد/مركبات):
  /// أي تعديل من جهاز آخر يعيد جلب اللوحة فوراً.
  final List<RealtimeChannel> _orgChannels = [];
  Timer? _reloadDebounce;

  static const Set<String> _orgNotificationTypes = {
    'join_request',
    'driver_left',
  };

  MyOrg? _org;
  List<OrgUnit> _units = const [];
  List<OrgJoinRequest> _requests = const [];
  bool _loading = true;
  bool _failed = false;

  /// أهداف التمرير من بطاقة الجاهزية إلى مكان الحل في نفس الصفحة.
  final GlobalKey _codeCardKey = GlobalKey();
  final GlobalKey _specsKey = GlobalKey();
  final GlobalKey _unitsKey = GlobalKey();
  final GlobalKey _requestsKey = GlobalKey();

  String? get _viewerId => _client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ServiceTypeDirectory.instance.ensureLoaded();
    _load();
    _subscribeToOrgChanges();
    _orgNotifs = context
        .read<NotificationCubit>()
        .incoming
        .where((n) => _orgNotificationTypes.contains(n.type))
        .listen((_) => unawaited(_load(silent: true)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reloadDebounce?.cancel();
    for (final channel in _orgChannels) {
      try {
        channel.unsubscribe();
      } catch (_) {}
    }
    _orgNotifs?.cancel();
    super.dispose();
  }

  /// وحدات/طلبات الانضمام مغلقة على القراءة المباشرة (RPC فقط)، فالعودة من
  /// الخلفية تعيد الجلب — يغطي تعديل جهاز آخر بينما الشاشة معلّقة.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_load(silent: true));
    }
  }

  void _subscribeToOrgChanges() {
    final userId = _viewerId;
    if (userId == null) return;

    void listen(String table, {String column = 'provider_id'}) {
      try {
        _orgChannels.add(
          _client
              .channel('org-$table-$userId')
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: table,
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: column,
                  value: userId,
                ),
                callback: (_) => _scheduleReload(),
              )
              .subscribe(),
        );
      } catch (e) {
        debugPrint('[OrgDashboard] realtime subscribe $table failed: $e');
      }
    }

    listen('providers', column: 'id');
    listen('provider_specializations');
    listen('provider_schedules');
    listen('provider_car_details');
  }

  void _scheduleReload() {
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) unawaited(_load(silent: true));
    });
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final results = await Future.wait([
        _client.rpc('get_my_org'),
        _client.rpc('list_org_units'),
        _client.rpc('list_org_join_requests'),
      ]);
      if (!mounted) return;

      final orgRaw = results[0];
      if (orgRaw is! Map<String, dynamic>) {
        throw StateError('unexpected get_my_org payload');
      }
      setState(() {
        _org = MyOrg.fromJson(orgRaw);
        _units = _parseList(results[1], OrgUnit.fromJson);
        _requests = _parseList(results[2], OrgJoinRequest.fromJson);
        _loading = false;
        _failed = false;
      });
    } catch (e) {
      if (!mounted) return;
      debugPrint('[OrgDashboard] load failed: $e');
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  static List<T> _parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(fromJson)
        .toList(growable: false);
  }

  /// كل بند ناقص في بطاقة الجاهزية يفتح مكان حله بالظبط.
  Future<void> _onReadinessAction(String code) async {
    final org = _org;
    if (org == null) return;

    if (code == 'declare_work_mode') {
      final saved = await showWorkModeSheet(context, org: org);
      if (saved) await _load(silent: true);
      return;
    }

    if (code == 'add_unit') {
      if (!org.isCompany) return;
      final saved = await showOrgUnitEditorSheet(context, org: org);
      if (saved) await _load(silent: true);
      return;
    }

    if (code == 'unit_vehicle' || code == 'unit_specializations') {
      OrgUnit? primary;
      for (final unit in _units) {
        if (unit.id == org.primaryUnitId) {
          primary = unit;
          break;
        }
      }
      if (org.isCompany && primary != null) {
        final saved = await showOrgUnitEditorSheet(
          context,
          org: org,
          unit: primary,
        );
        if (saved) await _load(silent: true);
        return;
      }
      if (!org.isCompany && code == 'unit_vehicle') {
        final saved = await showWorkModeSheet(context, org: org);
        if (saved) await _load(silent: true);
        return;
      }
      _scrollTo(code == 'unit_specializations' ? _specsKey : _unitsKey);
      return;
    }

    if (code == 'assign_driver') {
      // السواق بينضم بكود الورشة ويظهر طلبه في القسم ده؛ لو فيه طلبات نوديه عليها.
      _scrollTo(org.pendingRequests > 0 ? _requestsKey : _codeCardKey);
    }
  }

  void _scrollTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0.05,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isDark = settings.themeMode == ThemeMode.dark;
    final isArabic = settings.locale.languageCode == 'ar';
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        elevation: 0,
        title: Text(
          l10n?.myWorkshop ?? 'ورشتي',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : const Color(0xFF1E1E1E),
          ),
        ),
        actions: [
          IconButton(
            tooltip: l10n?.driverRefresh ?? 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _load(),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_failed || _org == null)
            ? _buildErrorState(isDark, l10n)
            : _buildBody(isDark, l10n),
      ),
    );
  }

  Widget _buildBody(bool isDark, AppLocalizations? l10n) {
    final org = _org!;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          OrgWorkshopHeader(org: org, isDark: isDark),
          const SizedBox(height: 14),
          if (org.hasReadiness) ...[
            OrgReadinessCard(
              org: org,
              isDark: isDark,
              onAction: _onReadinessAction,
            ),
            const SizedBox(height: 14),
          ],
          WorkshopInfoCard(
            isDark: isDark,
            onChanged: () => _load(silent: true),
          ),
          const SizedBox(height: 14),
          SpecializationsCard(
            key: _specsKey,
            isDark: isDark,
            onChanged: () => _load(silent: true),
          ),
          const SizedBox(height: 14),
          if (org.isCompany) ...[
            OrgCodeCard(
              key: _codeCardKey,
              org: org,
              isDark: isDark,
              onChanged: () => _load(silent: true),
            ),
            const SizedBox(height: 14),
            OrgSettingsCard(
              org: org,
              isDark: isDark,
              onChanged: () => _load(silent: true),
            ),
          ] else ...[
            OrgSectionCard(
              isDark: isDark,
              children: [
                OrgSectionHeader(
                  icon: Icons.info_outline_rounded,
                  title: l10n?.orgDashboardTitle ?? 'لوحة المؤسسة',
                ),
                const SizedBox(height: 8),
                Text(
                  l10n?.orgIndividualSingleUnitHint ??
                      'المؤسسة الفردية لها وحدة واحدة فقط، وتُدار من حساب المزوّد.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.6,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          OrgAccountTypeCard(
            org: org,
            isDark: isDark,
            onChanged: () => _load(silent: true),
          ),
          const SizedBox(height: 22),
          OrgUnitsSection(
            key: _unitsKey,
            org: org,
            units: _units,
            isDark: isDark,
            viewerId: _viewerId,
            onChanged: () => _load(silent: true),
          ),
          if (org.isCompany) ...[
            const SizedBox(height: 22),
            OrgRequestsSection(
              key: _requestsKey,
              requests: _requests,
              units: _units,
              isDark: isDark,
              onChanged: () => _load(silent: true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorState(bool isDark, AppLocalizations? l10n) {
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.error,
                size: 34,
              ),
              const SizedBox(height: 10),
              Text(
                l10n?.orgLoadError ??
                    'تعذّر تحميل بيانات المؤسسة. حاول التحديث مرة أخرى.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => _load(),
                child: Text(
                  l10n?.retry ?? 'إعادة المحاولة',
                  style: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
