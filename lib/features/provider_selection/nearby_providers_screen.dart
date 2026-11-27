import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/provider_details.dart';
import '../../core/services/provider_verification_service.dart';
import '../../core/services/server_clock.dart';
import '../../core/services/service_type_directory.dart';
import '../../core/utils/distance_format.dart';
import '../../core/widgets/collapsing_header_scroll.dart';
import '../../core/widgets/verified_badge.dart';
import '../../l10n/app_localizations.dart';
import 'nearby_providers_params.dart';

class NearbyProvidersScreen extends StatefulWidget {
  final String serviceId;
  final double lat;
  final double lng;

  const NearbyProvidersScreen({
    super.key,
    required this.serviceId,
    required this.lat,
    required this.lng,
  });

  /// "آخر ظهور" للمزوّد محسوباً ضد زمن الخادم (ServerClock) لا ساعة الجهاز.
  /// [asOf] معرَّض للاختبار فقط — عند الغياب يُستخدم ServerClock.instance.now.
  static String formatLastSeen(
    DateTime? updatedAt, {
    DateTime? asOf,
    AppLocalizations? l10n,
  }) {
    if (updatedAt == null) return '';
    final now = (asOf ?? ServerClock.instance.now).toUtc();
    final diff = now.isBefore(updatedAt)
        ? Duration.zero
        : now.difference(updatedAt);
    final String relative;
    if (diff.inMinutes < 1) {
      relative = l10n?.notificationTimeNow ?? 'الآن';
    } else if (diff.inMinutes < 60) {
      relative =
          l10n?.notificationTimeMinutes(diff.inMinutes) ??
          'منذ ${diff.inMinutes} دقيقة';
    } else if (diff.inHours < 24) {
      relative =
          l10n?.notificationTimeHours(diff.inHours) ??
          'منذ ${diff.inHours} ساعة';
    } else {
      relative =
          l10n?.notificationTimeDays(diff.inDays) ?? 'منذ ${diff.inDays} يوم';
    }
    return l10n?.providerLastSeen(relative) ?? 'آخر ظهور: $relative';
  }

  /// المطابق للفلتر أولاً، وداخل كل مجموعة المتاح قبل المشغول، ثم الأقرب.
  /// المشغول لا يتقدّم أبداً حتى لو كان الأقرب — لكنه لا يختفي من القائمة.
  static List<ProviderDetails> orderForDisplay(
    List<ProviderDetails> providers, {
    required bool Function(ProviderDetails) matches,
  }) {
    final matched = <ProviderDetails>[];
    final rest = <ProviderDetails>[];
    for (final p in providers) {
      (matches(p) ? matched : rest).add(p);
    }
    int compare(ProviderDetails a, ProviderDetails b) {
      if (a.isBusy != b.isBusy) return a.isBusy ? 1 : -1;
      return (a.distanceMeters ?? double.infinity).compareTo(
        b.distanceMeters ?? double.infinity,
      );
    }

    matched.sort(compare);
    rest.sort(compare);
    return [...matched, ...rest];
  }

  @override
  State<NearbyProvidersScreen> createState() => _NearbyProvidersScreenState();
}

class _NearbyProvidersScreenState extends State<NearbyProvidersScreen>
    with WidgetsBindingObserver {
  /// الاستطلاع كل ١٠ ثوانٍ يكفي لتحديث حالة الانشغال؛ الخمس ثوانٍ السابقة كانت
  /// تضاعف البيانات المستهلكة بلا فرق يلاحظه العميل.
  static const Duration _refreshInterval = Duration(seconds: 10);

  final SupabaseClient _client = Supabase.instance.client;

  List<ProviderDetails> _providers = [];
  Map<String, String> _serviceNames = {};
  bool _isLoading = true;
  bool _isFetching = false;
  bool _backgrounded = false;
  String? _error;
  Timer? _timer;
  String _searchQuery = '';

  bool _availableOnly = false;
  double? _minRating;
  double? _maxDistanceMeters;

  bool get _hasFilter =>
      _availableOnly || _minRating != null || _maxDistanceMeters != null;

  bool _matchesFilter(ProviderDetails p) {
    if (_availableOnly && p.isBusy) return false;
    if (_minRating != null && p.avgRating < _minRating!) return false;
    if (_maxDistanceMeters != null &&
        (p.distanceMeters ?? double.infinity) > _maxDistanceMeters!) {
      return false;
    }
    return true;
  }

  /// عدّاد فشل الاستطلاع المتتالي: بعد فشلين متتاليين نُظهر تلميحاً صغيراً
  /// غير حاجب مع زر إعادة المحاولة (لا نُقاطع المستخدم ولا نُغرق الشاشة).
  int _consecutiveFailures = 0;
  bool _showPollHint = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ServerClock.instance.refresh();
    _loadServiceNames();
    _loadProviders();
    _timer = Timer.periodic(_refreshInterval, (_) => _handlePoll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _backgrounded = true;
    } else if (state == AppLifecycleState.resumed) {
      final wasBackgrounded = _backgrounded;
      _backgrounded = false;
      if (wasBackgrounded && mounted) {
        _loadProviders(showLoading: false);
      }
    }
  }

  void _handlePoll() {
    if (!mounted || _backgrounded || _isFetching) return;
    _loadProviders(showLoading: false);
  }

  /// إعادة محاولة استطلاع واحدة عند ضغط المستخدم على تلميح الفشل.
  void _retryPoll() {
    _loadProviders(showLoading: false);
  }

  Future<void> _loadServiceNames() async {
    // نفس ذاكرة service_types المشتركة التي تُحمَّل عند الإقلاع — لا استعلام
    // مكرر في كل فتحة للشاشة.
    await ServiceTypeDirectory.instance.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _serviceNames = {
        for (final type in ServiceTypeDirectory.instance.all)
          type.id: type.nameAr,
      };
    });
  }

  Future<void> _loadProviders({bool showLoading = true}) async {
    if (_isFetching) return;
    _isFetching = true;

    if (showLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final response = await _client.rpc(
        'get_nearest_providers',
        params: buildNearestProvidersParams(
          userLat: widget.lat,
          userLng: widget.lng,
          serviceFilter: widget.serviceId,
        ),
      );

      final providers = (response as List)
          .map(
            (json) => ProviderDetails.fromJson(
              Map<String, dynamic>.from(json as Map),
            ),
          )
          .toList();

      unawaited(
        ProviderVerificationService.instance
            .ensureLoaded(providers.map((p) => p.providerId))
            .then((_) {
              if (mounted) setState(() {});
            }),
      );

      _consecutiveFailures = 0;
      if (mounted) {
        setState(() {
          _providers = providers;
          _isLoading = false;
          _showPollHint = false;
        });
      }
    } catch (e) {
      _consecutiveFailures++;
      if (mounted && showLoading) {
        setState(() {
          _error =
              AppLocalizations.of(context)?.providersLoadFailed(e.toString()) ??
              'تعذّر تحميل المزودين: $e';
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() {
          _isLoading = false;
          if (_consecutiveFailures >= 2) _showPollHint = true;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    final searched = _providers.where((p) {
      if (_searchQuery.isEmpty) return true;
      final query = _searchQuery.toLowerCase();
      final displayName =
          (p.workshopName.isNotEmpty ? p.workshopName : p.fullName)
              .toLowerCase();
      final fullName = p.fullName.toLowerCase();
      return displayName.contains(query) || fullName.contains(query);
    });
    final filteredProviders = NearbyProvidersScreen.orderForDisplay(
      searched.toList(),
      matches: _matchesFilter,
    );

    final searchField = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: TextField(
        decoration: InputDecoration(
          hintText: l10n?.searchProviderHint ?? 'ابحث عن مزوّد بالاسم',
          hintStyle: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
          filled: true,
          fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14,
          color: isDark
              ? AppColors.darkTextPrimary
              : AppColors.lightTextPrimary,
        ),
        onChanged: (value) => setState(() => _searchQuery = value),
      ),
    );

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: SafeArea(
        bottom: false,
        child: CollapsingHeaderScroll(
          header: _buildHeaderCard(context, isDark, l10n),
          pinnedBar: _buildPinnedBar(context, isDark, l10n),
          slivers: [
            SliverToBoxAdapter(child: searchField),
            if (_showPollHint && !_isLoading && _error == null)
              SliverToBoxAdapter(child: _buildPollHint(context, isDark)),
            if (_isLoading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: _accent),
                ),
              )
            else if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildError(context, isDark),
              )
            else if (_providers.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmpty(context, isDark),
              )
            else if (filteredProviders.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildNoMatch(context, isDark),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.separated(
                  itemCount: filteredProviders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _buildProviderCard(
                    context,
                    isDark,
                    filteredProviders[index],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// لون هوية المجال المختار — نفس لون بطاقة الخدمة في الرئيسية وشاشة
  /// إنشاء الطلب، فيبدو المسار كله امتداداً واحداً بدل شاشات متنافرة.
  Color get _accent => AppColors.serviceAccent(widget.serviceId);

  String _serviceTitle(AppLocalizations? l10n) {
    switch (widget.serviceId) {
      case 'crane':
        return l10n?.crane ?? 'ونش S.O.S';
      case 'tire':
      case 'tires':
        return l10n?.tire ?? 'خدمات الإطارات';
      case 'fuel':
        return l10n?.fuel ?? 'تزويد بنزين';
      case 'battery':
        return l10n?.battery ?? 'بطاريات / كهرباء';
      case 'mechanical':
      case 'mechanic':
        return l10n?.mechanical ?? 'ميكانيكي طوارئ';
      default:
        return l10n?.selectProvider ?? 'اختر المزوّد';
    }
  }

  IconData _serviceIcon() {
    switch (widget.serviceId) {
      case 'crane':
        return Icons.fire_truck_rounded;
      case 'tire':
      case 'tires':
        return Icons.tire_repair_rounded;
      case 'fuel':
        return Icons.local_gas_station_rounded;
      case 'battery':
        return Icons.battery_charging_full_rounded;
      case 'mechanical':
      case 'mechanic':
        return Icons.build_rounded;
      default:
        return Icons.handyman_rounded;
    }
  }

  /// تدرّج الشاشة على نمط بانر إنشاء الطلب: نفس اللون والظل للبطاقة والشريط
  /// الرفيع، فيبدو المسار كله امتداداً واحداً.
  BoxDecoration _headerDecoration(
    Color accent,
    bool isDark, {
    double radius = 24,
  }) {
    final gradientStart = Color.lerp(const Color(0xFF17171B), accent, 0.20)!;
    final gradientEnd = Color.lerp(const Color(0xFF17171B), accent, 0.62)!;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: [gradientStart, gradientEnd],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: isDark ? 0.22 : 0.16),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  /// الصف العلوي الثابت: رجوع + «الخطوة 2 من 2» + الفلتر. يُعرض داخل البطاقة
  /// وفي الشريط الرفيع معاً حتى يبقى الفلتر والخطوة متاحين بعد التمرير.
  Widget _buildTopRow(AppLocalizations? l10n) {
    return Row(
      children: [
        _HeaderCircleButton(
          icon: Icons.arrow_back_ios_rounded,
          onTap: () => context.pop(),
          tooltip: l10n?.backLabel ?? 'رجوع',
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              l10n?.chooseProviderStepLabel ?? 'الخطوة 2 من 2',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 17,
                fontWeight: FontWeight.bold,
                height: 1.2,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _HeaderCircleButton(
          icon: Icons.tune_rounded,
          onTap: _openFilterSheet,
          tooltip: l10n?.filterProvidersTitle ?? 'فلتر المزوّدين',
          active: _hasFilter,
        ),
      ],
    );
  }

  /// بانر علوي بنفس هندسة بانر إنشاء الطلب: تدرّج بلون المجال، صف رجوع
  /// وخطوة وفلتر، ثم أيقونة المجال واسمه وحالة التوفّر الحيّة.
  Widget _buildHeaderCard(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final available = _providers.where((p) => !p.isBusy).length;
    final busy = _providers.length - available;
    final subtitle = _providers.isEmpty
        ? (l10n?.providersHeaderHint ??
              'اختر مزوّداً قريباً منك — الأسعار تختلف بينهم')
        : [
            l10n?.providersAvailableNow(available) ?? 'متاح الآن: $available',
            if (busy > 0) l10n?.providersBusyNow(busy) ?? 'مشغول: $busy',
          ].join(' · ');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 16, 18),
      decoration: _headerDecoration(_accent, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow(l10n),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withValues(alpha: 0.14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(_serviceIcon(), size: 25, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _serviceTitle(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        height: 1.4,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// الشريط الرفيع الذي يثبت بعد تمرير البطاقة: رجوع + خطوة + فلتر فقط.
  Widget _buildPinnedBar(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      height: 52,
      padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 10, 7),
      decoration: _headerDecoration(_accent, isDark, radius: 18),
      child: _buildTopRow(l10n),
    );
  }

  /// تلميح صغير غير حاجب بعد فشل الاستطلاع مرتين متتاليتين — لا يغطّي القائمة
  /// ولا يمنع التفاعل، مع زر إعادة محاولة فوري.
  Widget _buildPollHint(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Row(
        children: [
          const Icon(
            Icons.sync_problem_rounded,
            size: 16,
            color: AppColors.error,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              l10n?.providerListUpdateFailed ?? 'تعذّر تحديث القائمة',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: _retryPoll,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.orangePrimary,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              l10n?.retry ?? 'إعادة المحاولة',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadProviders,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
              ),
              child: Text(
                l10n?.retry ?? 'إعادة المحاولة',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.location_off_rounded,
            size: 64,
            color: AppColors.orangePrimary,
          ),
          const SizedBox(height: 16),
          Text(
            l10n?.noNearbyProviders ?? 'لا يوجد مزودون متاحون قريباً',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 20,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoMatch(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 64,
            color: AppColors.orangePrimary,
          ),
          const SizedBox(height: 16),
          Text(
            l10n?.noProvidersMatch ?? 'لا يوجد مزوّدون مطابقون للبحث',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 20,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilterSheet() async {
    final result = await showModalBottomSheet<_ProviderFilter>(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkCard
          : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ProviderFilterSheet(
        initial: _ProviderFilter(
          availableOnly: _availableOnly,
          minRating: _minRating,
          maxDistanceMeters: _maxDistanceMeters,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _availableOnly = result.availableOnly;
      _minRating = result.minRating;
      _maxDistanceMeters = result.maxDistanceMeters;
    });
  }

  Widget _buildProviderCard(
    BuildContext context,
    bool isDark,
    ProviderDetails p,
  ) {
    final l10n = AppLocalizations.of(context);

    final serviceLabels = p.services.map((s) => _serviceNames[s] ?? s).toList();

    final dimmed = p.isBusy || (_hasFilter && !_matchesFilter(p));
    final statusColor = p.isBusy ? AppColors.warning : AppColors.success;
    final statusLabel = p.isBusy
        ? (l10n?.providerBusyNow ?? 'مشغول بطلب الآن')
        : (l10n?.availableNow ?? 'متاح الآن');

    return AnimatedOpacity(
      opacity: dimmed ? 0.55 : 1,
      duration: const Duration(milliseconds: 200),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final blocked = await context.push<bool>(
            '/request/provider-details?providerId=${p.providerId}',
            extra: p,
          );
          if (blocked == true) await _loadProviders(showLoading: false);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.orangePrimary.withValues(
                  alpha: 0.12,
                ),
                child: const Icon(
                  Icons.business_rounded,
                  color: AppColors.orangePrimary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.workshopName.isNotEmpty
                                ? p.workshopName
                                : p.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Zain',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                        ),
                        if (ProviderVerificationService.instance.isVerified(
                          p.providerId,
                        )) ...[
                          const SizedBox(width: 5),
                          const VerifiedBadge(size: 15),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (serviceLabels.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: serviceLabels
                            .map(
                              (s) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.orangePrimary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  s,
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11,
                                    color: AppColors.orangePrimary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            p.ratingLabel(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (p.locationUpdatedAt != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              NearbyProvidersScreen.formatLastSeen(
                                p.locationUpdatedAt,
                                l10n: l10n,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          formatApproxDistance(
                            p.distanceMeters,
                            meterUnit: l10n?.m ?? 'م',
                            kmUnit: l10n?.km ?? 'كم',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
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

class _ProviderFilter {
  final bool availableOnly;
  final double? minRating;
  final double? maxDistanceMeters;

  const _ProviderFilter({
    required this.availableOnly,
    this.minRating,
    this.maxDistanceMeters,
  });
}

class _ProviderFilterSheet extends StatefulWidget {
  final _ProviderFilter initial;

  const _ProviderFilterSheet({required this.initial});

  @override
  State<_ProviderFilterSheet> createState() => _ProviderFilterSheetState();
}

class _ProviderFilterSheetState extends State<_ProviderFilterSheet> {
  late bool _availableOnly = widget.initial.availableOnly;
  late double? _minRating = widget.initial.minRating;
  late double? _maxDistanceMeters = widget.initial.maxDistanceMeters;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final allLabel = l10n?.allTab ?? 'الكل';
    final kmUnit = l10n?.km ?? 'كم';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n?.filterProvidersTitle ?? 'فلتر المزوّدين',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(height: 18),
            _section(l10n?.filterAvailability ?? 'التوفر', primary, [
              _chip(
                allLabel,
                !_availableOnly,
                () => setState(() => _availableOnly = false),
                isDark,
                secondary,
              ),
              _chip(
                l10n?.filterAvailableOnly ?? 'متاح فقط',
                _availableOnly,
                () => setState(() => _availableOnly = true),
                isDark,
                secondary,
              ),
            ]),
            _section(l10n?.filterMinRating ?? 'أقل تقييم', primary, [
              _chip(
                allLabel,
                _minRating == null,
                () => setState(() => _minRating = null),
                isDark,
                secondary,
              ),
              _chip(
                '4.0+',
                _minRating == 4.0,
                () => setState(() => _minRating = 4.0),
                isDark,
                secondary,
              ),
              _chip(
                '4.5+',
                _minRating == 4.5,
                () => setState(() => _minRating = 4.5),
                isDark,
                secondary,
              ),
            ]),
            _section(l10n?.filterMaxDistance ?? 'أقصى مسافة', primary, [
              _chip(
                allLabel,
                _maxDistanceMeters == null,
                () => setState(() => _maxDistanceMeters = null),
                isDark,
                secondary,
              ),
              _chip(
                '5 $kmUnit',
                _maxDistanceMeters == 5000,
                () => setState(() => _maxDistanceMeters = 5000),
                isDark,
                secondary,
              ),
              _chip(
                '10 $kmUnit',
                _maxDistanceMeters == 10000,
                () => setState(() => _maxDistanceMeters = 10000),
                isDark,
                secondary,
              ),
              _chip(
                '25 $kmUnit',
                _maxDistanceMeters == 25000,
                () => setState(() => _maxDistanceMeters = 25000),
                isDark,
                secondary,
              ),
            ]),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _availableOnly = false;
                      _minRating = null;
                      _maxDistanceMeters = null;
                    }),
                    style: TextButton.styleFrom(foregroundColor: secondary),
                    child: Text(
                      l10n?.filterClear ?? 'مسح الفلتر',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(
                      _ProviderFilter(
                        availableOnly: _availableOnly,
                        minRating: _minRating,
                        maxDistanceMeters: _maxDistanceMeters,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orangePrimary,
                    ),
                    child: Text(
                      l10n?.apply ?? 'تطبيق',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, Color titleColor, List<Widget> chips) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback onTap,
    bool isDark,
    Color labelColor,
  ) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          color: selected ? AppColors.orangePrimary : labelColor,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      backgroundColor: Colors.transparent,
      selectedColor: AppColors.orangePrimary.withValues(alpha: 0.12),
      side: BorderSide(
        color: selected
            ? AppColors.orangePrimary.withValues(alpha: 0.45)
            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (_) => onTap(),
    );
  }
}

/// زر دائري داخل البانر (رجوع/فلتر) — قاعدته شفافة بيضاء ليقرأ كعنصر
/// داخل التدرّج لا كزر عائم فوقه.
class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: active ? 0.22 : 0.09),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, size: 17, color: Colors.white),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
