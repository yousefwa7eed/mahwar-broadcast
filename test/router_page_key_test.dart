// إثبات أن صفحة مرتبطة بطلب جديد تُبنى بحالة جديدة.
//
// الخلل المُصلَح: مفتاح GoRouter الافتراضي هو نمط المسار (`/request/track`)،
// فبعد إلغاء طلب ثم اختيار نفس المزوّد من جديد كان `go('/request/track?
// orderId=جديد')` يعيد استخدام الشاشة القديمة بحالتها (طلب ملغى) بينما الطلب
// الجديد أُنشئ فعلًا على الخادم — فيرى العميل «انتهت المعاملة» مع أن الطلب
// وصل المزوّد. routePageKey يحمل الـ URI كاملًا فيصير لكل طلب شاشة مستقلة.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mahwar/core/router/app_router.dart';

/// شاشة تحسب كم مرة بُنيت حالتها لكل orderId — الحالة المعاد استخدامها
/// لا تعيد نداء initState.
class _Probe extends StatefulWidget {
  const _Probe({required this.orderId});

  final String orderId;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  static final Map<String, int> initCounts = <String, int>{};

  @override
  void initState() {
    super.initState();
    initCounts[widget.orderId] = (initCounts[widget.orderId] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) => Text(widget.orderId);
}

void main() {
  testWidgets('تغيير orderId على نفس المسار يبني شاشة بحالة جديدة', (
    tester,
  ) async {
    _ProbeState.initCounts.clear();
    final router = GoRouter(
      initialLocation: '/request/track?orderId=A',
      routes: [
        GoRoute(
          path: '/request/track',
          pageBuilder: (context, state) {
            final orderId = state.uri.queryParameters['orderId'] ?? '';
            return smoothPage(state, _Probe(orderId: orderId));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);

    router.go('/request/track?orderId=B');
    await tester.pumpAndSettle();

    expect(find.text('B'), findsOneWidget);
    expect(find.text('A'), findsNothing);
    // الحالة الجديدة مرّت على initState بدل إعادة استخدام حالة الطلب القديم.
    expect(_ProbeState.initCounts['B'], 1);
  });

  testWidgets('العودة لنفس orderId لا تكرر بناء الحالة', (tester) async {
    _ProbeState.initCounts.clear();
    final router = GoRouter(
      initialLocation: '/request/track?orderId=A',
      routes: [
        GoRoute(
          path: '/request/track',
          pageBuilder: (context, state) {
            final orderId = state.uri.queryParameters['orderId'] ?? '';
            return smoothPage(state, _Probe(orderId: orderId));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    router.go('/request/track?orderId=A');
    await tester.pumpAndSettle();

    expect(_ProbeState.initCounts['A'], 1);
  });
}
