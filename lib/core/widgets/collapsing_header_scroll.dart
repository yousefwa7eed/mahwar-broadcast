import 'package:flutter/material.dart';

/// صفحة تمرير بهيدر يتقلّص مع السحب بدل أن يحتجز ربع الشاشة.
///
/// الهيدر نفسه أول عنصر داخل التمرير، فيصعد مع المحتوى ويصغر تدريجياً حتى
/// يختفي؛ وفوقه — في طبقة أعلى — شريط رفيع بنفس تدرّجه يظهر أول ما يبدأ
/// السحب، فيبقى زر الرجوع ورقم الخطوة ظاهرين دائماً وتعود بقية المساحة
/// للنموذج أو القائمة.
class CollapsingHeaderScroll extends StatefulWidget {
  const CollapsingHeaderScroll({
    super.key,
    required this.header,
    required this.pinnedBar,
    required this.slivers,
    this.collapseDistance = 96,
  });

  /// البطاقة الكبيرة كاملة (بخلفيتها وهوامشها) — أول عنصر في التمرير.
  final Widget header;

  /// الشريط الرفيع كامل (بخلفيته وهوامشه) — يُرسم فوق المحتوى المتدحرج.
  final Widget pinnedBar;

  /// بقية الصفحة بعد الهيدر.
  final List<Widget> slivers;

  /// مسافة السحب التي يكتمل عندها ظهور الشريط الرفيع.
  final double collapseDistance;

  @override
  State<CollapsingHeaderScroll> createState() =>
      _CollapsingHeaderScrollState();
}

class _CollapsingHeaderScrollState extends State<CollapsingHeaderScroll> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _onScroll() {
    final raw =
        (_scroll.hasClients ? _scroll.offset : 0) / widget.collapseDistance;
    final value = raw.clamp(0.0, 1.0);
    if (value != 0 && value != 1 && (value - _progress.value).abs() < 0.01) {
      return;
    }
    _progress.value = value;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: ListenableBuilder(
                listenable: _progress,
                builder: (context, child) => Transform.scale(
                  alignment: AlignmentDirectional.topCenter,
                  scale: 1 - 0.08 * _progress.value,
                  child: child,
                ),
                child: widget.header,
              ),
            ),
            ...widget.slivers,
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ListenableBuilder(
            listenable: _progress,
            builder: (context, child) {
              final t = _progress.value;
              return IgnorePointer(
                ignoring: t < 0.5,
                child: ExcludeSemantics(
                  excluding: t == 0,
                  child: Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, -8 * (1 - t)),
                      child: child,
                    ),
                  ),
                ),
              );
            },
            child: widget.pinnedBar,
          ),
        ),
      ],
    );
  }
}
