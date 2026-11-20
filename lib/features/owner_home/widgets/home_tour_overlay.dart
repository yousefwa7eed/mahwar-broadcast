import 'dart:async';

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// خطوة واحدة في الجولة التعريفية: عنصر في الرئيسية + شرح وظيفته.
class HomeTourStep {
  final GlobalKey target;
  final String title;
  final String body;

  /// هامش تصميمي داخل صندوق العنصر المقاس (المسافات البيضاء حول البطاقة)
  /// حتى تقع الفتحة على الشكل المرئي نفسه لا على عرض الصفحة كاملة.
  final EdgeInsets inset;

  const HomeTourStep({
    required this.target,
    required this.title,
    required this.body,
    this.inset = EdgeInsets.zero,
  });
}

/// جولة تعريفية عند أول فتح للرئيسية: تعتيم الشاشة كاملة مع فتحة حول العنصر
/// المشروح، وشرح نصّي أبيض كبير في الربع السفلي من الشاشة المعتمة بلا بطاقة.
///
/// تُدخل في `Overlay` الجذري فوق كل شيء — الجولة تغطي شريط التبويب أيضاً
/// وتستهلك اللمس حتى لا ينتقل المستخدم خارجها بضغطة عابرة. ملفوفة في
/// `Material` شفاف لأن نصوص `Overlay` الجذري ترث من `WidgetsApp` خطأً نمط
/// النص التشخيصي (خط أصفر تحت النص) حين لا تكون داخل Material.
class HomeTourOverlay extends StatefulWidget {
  static const String storageKey = 'home_tour_seen_v1';

  final List<HomeTourStep> steps;
  final VoidCallback onFinished;

  const HomeTourOverlay({
    super.key,
    required this.steps,
    required this.onFinished,
  });

  @override
  State<HomeTourOverlay> createState() => _HomeTourOverlayState();
}

class _HomeTourOverlayState extends State<HomeTourOverlay> {
  int _index = 0;
  Rect? _hole;

  /// يلغي الحسابات المتأخرة لو تغيّرت الخطوة أثناء انتظار التمرير.
  int _navToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(0));
  }

  Future<void> _goTo(int index) async {
    final token = ++_navToken;
    setState(() {
      _index = index;
      _hole = null;
    });

    // الخطوة قد تكون خارج الشاشة: نرفعها لأعلى الجزء العلوي من الشاشة كي
    // يبقى الربع السفلي فاضياً لنص الشرح.
    final targetContext = widget.steps[index].target.currentContext;
    if (targetContext != null) {
      await Scrollable.ensureVisible(
        targetContext,
        alignment: 0.1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted || token != _navToken) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || token != _navToken) return;
    _measure();
  }

  void _measure() {
    final box = widget.steps[_index].target.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final raw = box.localToGlobal(Offset.zero) & box.size;
    final inset = widget.steps[_index].inset;
    final rect = Rect.fromLTRB(
      raw.left + inset.left,
      raw.top + inset.top,
      raw.right - inset.right,
      raw.bottom - inset.bottom,
    );
    setState(() => _hole = rect.inflate(6));
  }

  void _skip() {
    _navToken++;
    widget.onFinished();
  }

  void _next() {
    if (_index >= widget.steps.length - 1) {
      _skip();
      return;
    }
    unawaited(_goTo(_index + 1));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final hole = _hole;

    // الشرح يسكن الربع السفلي؛ ولو العنصر المشروح نازل لحد هناك ننقله لأعلى
    // الصفحة بدل أن يغطي النص عنصراً مضيئاً.
    final captionZoneTop = size.height * 0.58;
    final fitsBelowHole = hole == null || hole.bottom + 14 <= captionZoneTop;
    final fitsAboveHole = hole == null || hole.top >= 330;

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _SpotlightPainter(hole: hole)),
            ),
            // «تخطي» في زاوية الصفحة العليا — خارج مساحة الشرح تماماً.
            PositionedDirectional(
              top: padding.top + 4,
              end: 6,
              child: TextButton(
                onPressed: _skip,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(48, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n?.homeTourSkip ?? 'تخطي',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            if (hole != null)
              Positioned(
                left: 24,
                right: 24,
                bottom: fitsBelowHole ? padding.bottom + 18 : null,
                top: fitsBelowHole
                    ? null
                    : (fitsAboveHole ? padding.top + 54 : null),
                child: _TourCaption(
                  stepLabel: '${_index + 1} / ${widget.steps.length}',
                  title: widget.steps[_index].title,
                  body: widget.steps[_index].body,
                  actionLabel: _index >= widget.steps.length - 1
                      ? (l10n?.homeTourDone ?? 'تم')
                      : (l10n?.homeTourNext ?? 'التالي'),
                  onAction: _next,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// نص الشرح نفسه: بلا بطاقة، أبيض كبير فوق العتمة، وزر أبيض بنص أسود تحته.
class _TourCaption extends StatelessWidget {
  final String stepLabel;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  const _TourCaption({
    required this.stepLabel,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          stepLabel,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: Colors.white.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Zain',
            fontSize: 24,
            height: 1.2,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15,
            height: 1.55,
            color: Colors.white.withValues(alpha: 0.92),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: onAction,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// عتمة متدرجة فوق الشاشة كاملة — أغمق في الأسفل تحت نص الشرح — مع فتحة
/// مستديرة حول العنصر المشروح.
class _SpotlightPainter extends CustomPainter {
  final Rect? hole;

  const _SpotlightPainter({required this.hole});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()..addRect(rect);
    final hole = this.hole;
    if (hole != null) {
      path.addRRect(
        RRect.fromRectAndRadius(hole, const Radius.circular(18)),
      );
    }
    path.fillType = PathFillType.evenOdd;
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x8C000000), Color(0xAB000000), Color(0xF0000000)],
          stops: [0.0, 0.45, 1.0],
        ).createShader(rect),
    );

    if (hole != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole, const Radius.circular(18)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(_SpotlightPainter oldDelegate) => oldDelegate.hole != hole;
}
