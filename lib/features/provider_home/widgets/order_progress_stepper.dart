import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/order.dart';
import '../../../l10n/app_localizations.dart';

/// شريط تقدّم لمراحل الطلب النشط (أفقي أو عمودي):
/// الاسناد ← عرض السعر ← التأكيد ← الإتمام.
/// الدوائر متّصلة بخطوط تعبيراً عن المراحل المقطوعة، والمرحلة الحالية
/// مميّزة بنقطة بيضاء وسط دائرة البرتقالي. الاتجاه والملصقات قابلان
/// للتخصيص — تستخدمه شاشة المزوّد أفقياً بملصقاته الافتراضية، وشاشة
/// المالك عمودياً بملصقات من منظور العميل (تم الإرسال ← استجابة المزوّد).
///
/// [animate] مخصّص لبطاقة الرئيسية: عند صعود مرحلة يُملأ الواصل بين
/// النقطتين ثم تظهر الدائرة الجديدة بحلقة خفيفة، وأثناء الانتظار تنبض
/// الكرة البيضاء داخل دائرة المرحلة الحالية بصدى ناعم. يبقى الشريط ساكناً
/// في شاشة المزوّد.
///
/// [accent] هو لون الخدمة المختارة (برتقالي/أخضر/أزرق/موف/أحمر) — يُستخدم
/// للدائرة الحالية والواصل المؤدّي إليها والملصق المكتمل، بينما تُعلَّم
/// المراحل المنتهية بأخضر التطبيق وعلامة صح بيضاء عريضة، وكل واصل بين
/// مرحلتين منتهيتين يتحوّل للأخضر بمجرد اكتمال المرحلة التالية له.
class OrderProgressStepper extends StatefulWidget {
  final OrderStatus status;
  final Axis direction;
  final List<String>? labels;
  final bool animate;
  final Color accent;

  const OrderProgressStepper({
    super.key,
    required this.status,
    this.direction = Axis.horizontal,
    this.labels,
    this.animate = false,
    this.accent = AppColors.orangePrimary,
  });

  @override
  State<OrderProgressStepper> createState() => _OrderProgressStepperState();
}

class _OrderProgressStepperState extends State<OrderProgressStepper>
    with TickerProviderStateMixin {
  static const double _nodeSize = 26;
  static const double _verticalConnectorHeight = 24;

  late final AnimationController _fill;
  late final AnimationController _ripple;
  late final CurvedAnimation _ease;

  /// المرحلة المعروضة الآن، والمرحلة التي انطلقنا منها في آخر انتقال.
  late int _active;
  late int _from;

  int get _target {
    switch (widget.status) {
      case OrderStatus.priced:
        return 1;
      case OrderStatus.confirmed:
        return 2;
      case OrderStatus.awaitingCompletion:
        return 2;
      case OrderStatus.completed:
        return 3;
      case OrderStatus.pending:
      default:
        return 0;
    }
  }

  /// الانتظار = لم يُحسم الطلب بعد (بانتظار المزوّد أو بانتظار قرار العميل).
  bool get _waiting =>
      widget.status == OrderStatus.pending ||
      widget.status == OrderStatus.priced;

  @override
  void initState() {
    super.initState();
    _active = _target;
    _from = _active;
    _fill = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
      value: 1,
    );
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _ease = CurvedAnimation(parent: _fill, curve: Curves.easeInOutCubic);
    _syncRipple();
  }

  @override
  void didUpdateWidget(OrderProgressStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _target;
    if (next != _active) {
      final forward = widget.animate && next > _active;
      _from = forward ? _active : next;
      _active = next;
      if (forward) {
        _fill.forward(from: 0);
      } else {
        _fill.value = 1;
      }
    }
    _syncRipple();
  }

  void _syncRipple() {
    if (widget.animate && _waiting) {
      if (!_ripple.isAnimating) _ripple.repeat();
    } else if (_ripple.isAnimating) {
      _ripple.stop();
      _ripple.value = 0;
    }
  }

  @override
  void dispose() {
    _ease.dispose();
    _fill.dispose();
    _ripple.dispose();
    super.dispose();
  }

  /// موضع تقدّم مستمر بين المرحلتين — يتحرّك أثناء الانتقال ويستقر بعده.
  double get _position => widget.animate
      ? _from + _ease.value * (_active - _from)
      : _active.toDouble();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final l10n = AppLocalizations.of(context);
    final stepLabels = widget.labels ??
        [
          l10n?.stepAssigned ?? 'الإسناد',
          l10n?.stepPriceOffer ?? 'عرض السعر',
          l10n?.stepConfirmation ?? 'التأكيد',
          l10n?.stepCompletion ?? 'الإتمام',
        ];

    return widget.direction == Axis.vertical
        ? _buildVertical(stepLabels, muted)
        : _buildHorizontal(stepLabels, muted);
  }

  Widget _buildHorizontal(List<String> stepLabels, Color muted) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < stepLabels.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    if (i > 0) Expanded(child: _connectorLine(i - 1, muted)),
                    _node(i, muted),
                    if (i < stepLabels.length - 1)
                      Expanded(child: _connectorLine(i, muted)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  stepLabels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10,
                    fontWeight:
                        i <= _active ? FontWeight.bold : FontWeight.normal,
                    color: i <= _active ? widget.accent : muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildVertical(List<String> stepLabels, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < stepLabels.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  _node(i, muted),
                  if (i < stepLabels.length - 1) _verticalConnector(i, muted),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    stepLabels[i],
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight:
                          i <= _active ? FontWeight.bold : FontWeight.normal,
                      color: i <= _active ? widget.accent : muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  bool _isDone(int index) =>
      index < _active && _position >= index + 1 - 0.001;

  Widget _node(int index, Color muted) {
    if (!widget.animate) {
      return _nodeBody(
        done: _isDone(index),
        active: index == _active,
        muted: muted,
      );
    }

    // تُحسب الحالة داخل الباني لأنها تتغيّر مع كل إطار من إطارات الملء.
    return AnimatedBuilder(
      animation: _fill,
      builder: (context, _) {
        final body = _nodeBody(
          done: _isDone(index),
          active: index == _active,
          muted: muted,
        );

        final moving = _from != _active && index > _from && index <= _active;
        final t = (_position - index + 1).clamp(0.0, 1.0);
        final scale =
            moving ? 0.72 + 0.28 * Curves.easeOutBack.transform(t) : 1.0;

        return SizedBox(
          width: _nodeSize,
          height: _nodeSize,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (moving && t < 1)
                Container(
                  width: _nodeSize + 10 * t,
                  height: _nodeSize + 10 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.accent.withValues(alpha: 0.45 * (1 - t)),
                      width: 2,
                    ),
                  ),
                ),
              Transform.scale(scale: scale, child: body),
            ],
          ),
        );
      },
    );
  }

  Widget _nodeBody({
    required bool done,
    required bool active,
    required Color muted,
  }) {
    return Container(
      width: _nodeSize,
      height: _nodeSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // الاكتمال أخضر التطبيق وعلامة صح عريضة، والمرحلة الجارية بلون
        // الخدمة نفسها.
        color: done
            ? AppColors.success
            : active
            ? widget.accent
            : Colors.transparent,
        border: (done || active)
            ? null
            : Border.all(color: muted.withValues(alpha: 0.6), width: 2),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
          : active
          ? Center(
              child: widget.animate && _waiting
                  ? _pulsingBall()
                  : _whiteBall(),
            )
          : null,
    );
  }

  Widget _whiteBall() {
    return Container(
      width: 9,
      height: 9,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
    );
  }

  /// الكرة البيضاء في المرحلة الجارية: تنبض بهدوء ويخرج منها صدى أبيض
  /// يتسع ويتلاشى — حركة مستمرة بلا ارتداد حاد.
  Widget _pulsingBall() {
    return AnimatedBuilder(
      animation: _ripple,
      builder: (context, _) {
        final v = _ripple.value;
        final wave = 1 - (2 * (v - 0.5)).abs();
        final scale = 0.9 + 0.22 * wave;

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 9 + 9 * wave,
              height: 9 + 9 * wave,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.22 * (1 - wave)),
              ),
            ),
            Transform.scale(scale: scale, child: _whiteBall()),
          ],
        );
      },
    );
  }

  Widget _connectorLine(int index, Color muted) {
    return Container(
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: muted.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(2),
      ),
      child: AnimatedBuilder(
        animation: _fill,
        builder: (context, _) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: (_position - index).clamp(0.0, 1.0),
            heightFactor: 1,
            child: DecoratedBox(
              // الواصل المؤدّي لمرحلة منتهية أخضر مثل دائرتها، والذي يؤدّي
              // للمرحلة الجارية يبقى بلون الخدمة.
              decoration: BoxDecoration(
                color: _isDone(index + 1) ? AppColors.success : widget.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _verticalConnector(int index, Color muted) {
    return Container(
      width: 3,
      height: _verticalConnectorHeight,
      margin: EdgeInsets.symmetric(horizontal: (_nodeSize - 3) / 2),
      decoration: BoxDecoration(
        color: muted.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(2),
      ),
      child: AnimatedBuilder(
        animation: _fill,
        builder: (context, _) => Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(
            heightFactor: (_position - index).clamp(0.0, 1.0),
            widthFactor: 1,
            child: DecoratedBox(
              // نفس قاعدة الأفقي: ما قبل المرحلة المنجزة يتحوّل للأخضر
              // بمجرد اكتمالها.
              decoration: BoxDecoration(
                color: _isDone(index + 1) ? AppColors.success : widget.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}