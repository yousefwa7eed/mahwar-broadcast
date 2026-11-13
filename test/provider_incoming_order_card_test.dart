// بطاقة الطلب الواصل في رئيسية المزوّد: يجب أن تحمل ملخّصاً كاملاً
// (الخدمة، العميل، السيارة، العنوان، ملاحظات العميل، المسافة) وأن تفتح
// الطلب بالضغط عليها أو بزر «عرض الطلب»، مع رفض مستقل.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/features/provider_home/widgets/nearby_request_card.dart';

void main() {
  Widget buildCard({
    String? notes,
    VoidCallback? onOpen,
    VoidCallback? onReject,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: NearbyRequestCard(
          customerName: 'أحمد',
          carMake: 'هيونداي',
          carModel: 'إلنترا',
          carYear: 2016,
          carTrim: 'فل أوبشن',
          carColor: 'أبيض',
          carPlate: 'س ط ص 1234',
          issueType: 'إطارات',
          distanceMeters: 1500,
          address: 'شارع التحرير',
          notes: notes,
          onOpen: onOpen,
          onReject: onReject,
        ),
      ),
    );
  }

  testWidgets('يعرض ملخّص الطلب: الخدمة والعميل والسيارة والعنوان', (
    tester,
  ) async {
    await tester.pumpWidget(buildCard());

    expect(find.text('طلب جديد'), findsOneWidget);
    expect(find.text('إطارات'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('هيونداي إلنترا 2016'), findsOneWidget);
    expect(find.text('فل أوبشن · أبيض · س ط ص 1234'), findsOneWidget);
    expect(find.text('شارع التحرير'), findsOneWidget);
    expect(find.textContaining('1.5'), findsOneWidget);
    expect(find.text('عرض الطلب'), findsOneWidget);
    expect(find.text('رفض'), findsOneWidget);
  });

  testWidgets('يعرض ملاحظات العميل عند وجودها ويخفيها عند غيابها', (
    tester,
  ) async {
    await tester.pumpWidget(buildCard(notes: 'العجلة الخلفية يمين'));
    expect(find.text('العجلة الخلفية يمين'), findsOneWidget);
    expect(find.byIcon(Icons.sticky_note_2_outlined), findsOneWidget);

    await tester.pumpWidget(buildCard(notes: '   '));
    expect(find.byIcon(Icons.sticky_note_2_outlined), findsNothing);
  });

  testWidgets('الضغط على البطاقة يفتح الطلب', (tester) async {
    var opened = 0;
    await tester.pumpWidget(buildCard(onOpen: () => opened++));

    await tester.tap(find.text('طلب جديد'));
    expect(opened, 1);
  });

  testWidgets('زر «عرض الطلب» يفتح الطلب وزر «رفض» يرفضه', (tester) async {
    var opened = 0;
    var rejected = 0;
    await tester.pumpWidget(
      buildCard(onOpen: () => opened++, onReject: () => rejected++),
    );

    await tester.tap(find.text('عرض الطلب'));
    expect(opened, 1);
    expect(rejected, 0);

    await tester.tap(find.text('رفض'));
    expect(rejected, 1);
    expect(opened, 1);
  });
}
