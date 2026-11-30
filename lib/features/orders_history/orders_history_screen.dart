import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/order.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/order_prefetch_service.dart';
import '../../core/widgets/offline_view.dart';
import '../../core/widgets/order_history_card.dart';
import '../../core/widgets/skeletons.dart';
import '../../l10n/app_localizations.dart';

/// هل تاريخ المعاملة (created_at) في نفس اليوم المختار للفلترة؟
bool orderMatchesDay(Order order, DateTime day) {
  final local = order.createdAt?.toLocal();
  if (local == null) return false;
  return local.year == day.year &&
      local.month == day.month &&
      local.day == day.day;
}

class OrdersHistoryScreen extends StatefulWidget {
  const OrdersHistoryScreen({super.key, this.forProvider = false});

  /// عرض سجل طلبات المزوّد (فلترة على provider_id) بدل سجل العميل
  /// (فلترة على car_owner_id) — مع بقاء الشكل والتبويبات وفلترة التاريخ
  /// نفسها، لأن بطاقة الطلب (الحالة/التاريخ/السيارة/الخدمة/السعر) صالحة
  /// للطرفين. النقر على أي طلب يفتح شاشة التتبع (وفيها «ملخّص المعاملة»).
  final bool forProvider;

  @override
  State<OrdersHistoryScreen> createState() => _OrdersHistoryScreenState();
}

class _OrdersHistoryScreenState extends State<OrdersHistoryScreen>
    with SkeletonGate<OrdersHistoryScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  int _selectedTab = 0;

  /// فلترة حسب يوم المعاملة — null يعني كل الأيام.
  DateTime? _filterDate;

  List<Order> _orders = [];

  /// هل اكتمل تحميل ناجح (أو وُجدت لقطة جلب مسبق)؟ يمنع مسح رسالة الفشل
  /// عند تحديث سجل فارغ معروض.
  bool _ordersLoaded = false;

  /// سبب فشل آخر تحميل — null بعد أي نجاح؛ لا يُعرض نص استثناء خام.
  LoadFailure? _failure;

  /// حجم الصفحة الواحدة — يُحمَّل المزيد عند الوصول لأسفل القائمة، فلا يضيع
  /// أي طلب ملغى قديم وراء حدّ ثابت.
  static const int _pageSize = 50;
  bool _hasMore = true;
  bool _loadingMore = false;
  bool _loadMoreFailed = false;

  /// ممثل حدث الإلغاء لكل طلب ملغى محمَّل: قيمة null تعني إلغاءً تلقائيًا
  /// (المشغّل يعمل بلا مستخدم)، وأي uuid يعني إلغاءً يدويًا. غياب المفتاح
  /// يعني أن الحدث غير مسجَّل (طلب قديم قبل إضافة order_events).
  final Map<String, String?> _cancelActors = {};

  /// سبب الإلغاء التلقائي لكل طلب ملغى: `timeout` لمهلة الانتظار،
  /// `provider_unresponsive` لإغلاق طلب مؤكَّد هجره مزوّده.
  final Map<String, String> _cancelReasons = {};

  @override
  void initState() {
    super.initState();
    // لقطة الجلب المسبق: تُعرض فورًا ثم يُحدَّث السجل من الخادم في الخلفية.
    final prefetch = OrderPrefetchService.instance;
    final userId = _client.auth.currentUser?.id;
    final cached = widget.forProvider
        ? prefetch.providerOrdersFor(userId)
        : prefetch.ownerOrdersFor(userId);
    if (cached != null) {
      _orders = cached;
      _ordersLoaded = true;
    }
    unawaited(runWithSkeleton(_loadOrders));
  }

  Future<void> _loadOrders({bool append = false}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    if (append && (_loadingMore || !_hasMore)) return;

    if (append) {
      if (mounted) setState(() => _loadingMore = true);
    } else if (!_ordersLoaded && mounted) {
      setState(() => _failure = null);
    }

    final from = append ? _orders.length : 0;
    try {
      final response = await _client
          .from('orders')
          .select()
          .eq(widget.forProvider ? 'provider_id' : 'car_owner_id', userId)
          .order('created_at', ascending: false)
          .range(from, from + _pageSize - 1);

      final page = response.map((json) => Order.fromJson(json)).toList();
      await _loadCancelActors(page);

      if (!append) {
        final prefetch = OrderPrefetchService.instance;
        if (widget.forProvider) {
          prefetch.setProviderOrders(userId, page);
        } else {
          prefetch.setOwnerOrders(userId, page);
        }
      }

      if (mounted) {
        setState(() {
          if (append) {
            final known = _orders.map((o) => o.id).toSet();
            _orders = [
              ..._orders,
              ...page.where((o) => !known.contains(o.id)),
            ];
          } else {
            _orders = page;
          }
          _hasMore = page.length == _pageSize;
          _ordersLoaded = true;
          _failure = null;
          _loadingMore = false;
          _loadMoreFailed = false;
        });
      }
    } catch (_) {
      final failure = await classifyLoadFailure();
      if (mounted) {
        setState(() {
          _loadingMore = false;
          if (append) {
            _loadMoreFailed = true;
          } else if (_orders.isEmpty) {
            // سجل قديم معروض أفضل من شاشة خطأ — يبقى ويُحدَّث في المحاولة التالية.
            _failure = failure;
          }
        });
      }
    }
  }

  /// من ألغى الطلب فعليًا؟ صفحة واحدة لكل الطلبات الملغاة المحمَّلة، بدل
  /// استعلام لكل بطاقة. العمود `actor_id` يعطينا التمييز الوحيد الموثوق بين
  /// الإلغاء التلقائي (cron بلا مستخدم) والإلغاء اليدوي، والعمود `reason`
  /// يفرّق بين انتهاء مهلة الانتظار وإغلاق طلب مؤكَّد هجره مزوّده.
  Future<void> _loadCancelActors(List<Order> page) async {
    final ids = page
        .where((o) => o.status == OrderStatus.cancelled)
        .map((o) => o.id)
        .toList();
    if (ids.isEmpty) return;
    try {
      final rows = await _client
          .from('order_events')
          .select('order_id, actor_id, reason')
          .inFilter('order_id', ids)
          .eq('event', 'cancelled');
      for (final row in rows) {
        final id = row['order_id'] as String;
        _cancelActors[id] = row['actor_id'] as String?;
        final reason = row['reason'] as String?;
        if (reason != null) _cancelReasons[id] = reason;
      }
    } catch (_) {
      // بلا بيانات الممثل نكتفي بعدم عرض سطر السبب — لا نُخمّن.
    }
  }

  bool _matchesTab(Order order, int tab) {
    switch (tab) {
      case 1:
        return order.status == OrderStatus.pending ||
            order.status == OrderStatus.priced ||
            (order.isAwaitingCompletion && !order.isCompletionOverdue);
      // الأرشيف: طلب انتظار إغلاق مرّت عليه ساعة بلا رد العميل — ينتقل هنا
      // من «النشطة» مع بقاء إجراء التأكيد/البلاغ متاحاً من بطاقته.
      case 4:
        return order.isAwaitingCompletion && order.isCompletionOverdue;
      case 2:
        return order.status == OrderStatus.completed;
      case 3:
        return order.status == OrderStatus.cancelled ||
            order.status == OrderStatus.rejectedByProvider ||
            order.status == OrderStatus.rejectedByOwner;
      default:
        return true;
    }
  }

  List<Order> get _tabOrders =>
      _orders.where((o) => _matchesTab(o, _selectedTab)).toList();

  List<Order> get _filteredOrders {
    final byTab = _tabOrders;
    if (_filterDate == null) return byTab;
    return byTab.where((o) => orderMatchesDay(o, _filterDate!)).toList();
  }

  /// عدد كل تبويب داخل فلتر التاريخ الحالي، حتى يطابق الرقم ما سيظهر عند فتحه.
  int _countForTab(int tab) => _orders
      .where(
        (o) =>
            _matchesTab(o, tab) &&
            (_filterDate == null || orderMatchesDay(o, _filterDate!)),
      )
      .length;

  Future<void> _pickFilterDate() async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      helpText: l10n?.selectTransactionDate ?? 'اختر تاريخ المعاملة',
      cancelText: l10n?.cancel ?? 'إلغاء',
      confirmText: l10n?.apply ?? 'تطبيق',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AppColors.orangePrimary,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _filterDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.orderHistory ?? 'سجل الطلبات',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: skeletonVisible
          ? const OrdersHistorySkeleton()
          : _orders.isEmpty && _failure != null
          ? _failure == LoadFailure.offline
                ? OfflineView(onRetry: _loadOrders)
                : LoadFailedView(
                    message: l10n?.ordersLoadFailed ?? 'تعذّر تحميل الطلبات',
                    onRetry: _loadOrders,
                  )
          : Column(
              children: [
                _buildFilterBar(l10n, isDark),

                // Orders List
                Expanded(
                  child: _filteredOrders.isEmpty
                      ? _buildEmpty(context, isDark, l10n)
                      : RefreshIndicator(
                          onRefresh: () => runWithSkeleton(_loadOrders),
                          color: AppColors.orangePrimary,
                          child: ListView.builder(
                            // لا يوجد bottomNavigationBar هنا، فالـ Scaffold لا
                            // يخصم مساحة شريط الإيماءات — نضيفها بأنفسنا.
                            padding: EdgeInsets.fromLTRB(
                              20,
                              4,
                              20,
                              8 + MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount:
                                _filteredOrders.length +
                                (_hasMore || _loadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= _filteredOrders.length) {
                                return _buildLoadMoreFooter(l10n, isDark);
                              }
                              final order = _filteredOrders[index];
                              return OrderHistoryCard(
                                order: order,
                                caption: _captionFor(order, l10n),
                                onTap: () => context.push(
                                  widget.forProvider
                                      ? '/orders/provider/detail?orderId=${order.id}'
                                      : '/request/track?orderId=${order.id}',
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  /// سطر توضيحي في بطاقة الطلب الملغى: تلقائي (انتهت مدة الرد) أم يدوي.
  /// الغياب مقصود حين لا يوجد حدث مسجَّل أو حين لا تكون الحالة إلغاءً.
  String? _captionFor(Order order, AppLocalizations? l10n) {
    if (order.status != OrderStatus.cancelled) return null;
    if (!_cancelActors.containsKey(order.id)) return null;
    if (_cancelReasons[order.id] == 'provider_unresponsive') {
      return l10n?.cancelledUnresponsiveCaption ??
          'لم يستجب المزوّد — أُغلق تلقائياً';
    }
    if (_cancelActors[order.id] == null) {
      return l10n?.cancelledAutoCaption ?? 'انتهت مدة الرد — أُلغي تلقائيًا';
    }
    return l10n?.cancelledManualCaption ?? 'أُلغي يدويًا';
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    if (_loadMoreFailed && mounted) {
      setState(() => _loadMoreFailed = false);
    }
    await _loadOrders(append: true);
  }

  /// ذيل القائمة: يظهر فقط ما دام في الخادم صفحات أخرى، ويطلب التالية بمجرد
  /// ظهوره — فيصل المستخدم لكل طلباته القديمة بالتمرير وحده.
  Widget _buildLoadMoreFooter(AppLocalizations? l10n, bool isDark) {
    final failed = _loadMoreFailed;
    if (!failed && !_loadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadMore());
      });
    }
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: failed
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _loadMore,
                child: Text(
                  l10n?.historyLoadMoreFailed ?? 'تعذّر تحميل المزيد — اضغط للمحاولة',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    color: AppColors.orangePrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.orangePrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n?.historyLoadingMore ?? 'جارٍ تحميل المزيد…',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      color: secondary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildEmpty(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    // تبويب فارغ داخل الصفحة الأولى لا يعني أن لا طلبات: قد تكون هناك صفحات
    // لم تُحمَّل بعد؛ نجلب التالية تلقائيًا بدل الإعلان كذبًا «لا توجد طلبات».
    if (!_loadMoreFailed && (_hasMore || _loadingMore)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadMore());
      });
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.orangePrimary,
          ),
        ),
      );
    }

    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    return RefreshIndicator(
      onRefresh: () => runWithSkeleton(_loadOrders),
      color: AppColors.orangePrimary,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkCard
                          : AppColors.lightCard,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      size: 34,
                      color: secondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n?.noOrders ?? 'لا توجد طلبات',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: Text(
                      l10n?.noOrdersHint ?? 'طلباتك هتظهر هنا',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: secondary,
                      ),
                    ),
                  ),
                  if (_loadMoreFailed) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _loadMore,
                      child: Text(
                        l10n?.historyLoadMoreFailed ??
                            'تعذّر تحميل المزيد — اضغط للمحاولة',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          color: AppColors.orangePrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// شريط فلترة واحد: تبويبات مقسّمة بعدّاد لكل فئة، وزر تاريخ في طرفه.
  Widget _buildFilterBar(AppLocalizations? l10n, bool isDark) {
    final segments = <(String, int)>[
      (l10n?.allTab ?? 'الكل', 0),
      (l10n?.activeTab ?? 'النشطة', 1),
      (l10n?.completionArchiveTab ?? 'الأرشيف', 4),
      (l10n?.completedTab ?? 'المكتملة', 2),
      (l10n?.cancelledTab ?? 'الملغاة', 3),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 42,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                children: [
                  for (final (index, segment) in segments.indexed) ...[
                    if (index > 0) const SizedBox(width: 3),
                    Expanded(
                      child: _buildSegment(
                        segment.$1,
                        segment.$2,
                        isDark,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildDateButton(l10n, isDark),
        ],
      ),
    );
  }

  Widget _buildSegment(String label, int index, bool isDark) {
    final isSelected = _selectedTab == index;
    final count = _countForTab(index);
    final mutedColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_selectedTab == index) return;
        HapticFeedback.selectionClick();
        setState(() => _selectedTab = index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.orangePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.orangePrimary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : mutedColor,
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.85)
                          : mutedColor.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// زر تقويم مضغوط: أيقونة وحدها بلا تاريخ، ويتحول لشرائح قصيرة عند التفعيل.
  Widget _buildDateButton(AppLocalizations? l10n, bool isDark) {
    final hasDate = _filterDate != null;
    final mutedColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Tooltip(
      message: l10n?.filterByDateAllDays ?? 'فلترة بحث بالتاريخ: كل الأيام',
      child: Material(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: _pickFilterDate,
          child: Container(
            height: 42,
            constraints: const BoxConstraints(minWidth: 42),
            padding: EdgeInsetsDirectional.only(
              start: hasDate ? 10 : 0,
              end: hasDate ? 4 : 0,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: hasDate
                    ? AppColors.orangePrimary.withValues(alpha: 0.45)
                    : (isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: hasDate ? 18 : 19,
                  color: AppColors.orangePrimary,
                ),
                if (hasDate) ...[
                  const SizedBox(width: 6),
                  Text(
                    _formatDay(context, _filterDate!),
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.orangePrimary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _filterDate = null),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: mutedColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// تاريخ مختصر (يوم/شهر/سنة) — اليوم فقط بلا وقت، فمساحة الشريط محسوبة.
  String _formatDay(BuildContext context, DateTime date) {
    return MaterialLocalizations.of(context).formatShortDate(date.toLocal());
  }
}
