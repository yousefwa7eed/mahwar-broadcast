// بطاقة الطلب النشط في الرئيسية: الإقرار الصريح بكلام المزوّد قبل القبول،
// وسطر يوضّح على مَن ننتظر (بند 1 و8 في قائمة إصلاحات الطلب).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/models/order.dart';
import 'package:mahwar/features/owner_home/widgets/active_order_widget.dart';

Order _order(
  String status, {
  String? notes,
  List<String>? photos,
  double? price,
  bool consent = false,
  DateTime? deadline,
}) {
  return Order.fromJson({
    'id': '00000000-0000-0000-0000-000000000001',
    'car_owner_id': '00000000-0000-0000-0000-000000000002',
    'provider_id': '00000000-0000-0000-0000-000000000003',
    'service_type_id': 'crane',
    'status': status,
    'offered_price': price,
    'latitude': 30.0,
    'longitude': 31.0,
    'car_make': 'Toyota',
    'car_model': 'Corolla',
    'car_year': 2020,
    'provider_notes': notes,
    'provider_attachments': photos,
    'owner_offer_consent_at': consent
        ? DateTime.now().toUtc().toIso8601String()
        : null,
    'respond_deadline': deadline?.toUtc().toIso8601String(),
    'created_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 1))
        .toIso8601String(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  });
}

Widget _wrap(Widget child) =>
    MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('الإقرار قبل قبول العرض', () {
    testWidgets('قبول مقفول حين أرسل المزوّد ملاحظات ولم يُقرّ العميل', (
      tester,
    ) async {
      var acknowledged = false;
      await tester.pumpWidget(
        _wrap(
          ActiveOrderWidget(
            order: _order('priced', price: 500, notes: 'الكوبلن محتاج تغيير'),
            onAccept: () async {},
            onAcknowledge: () async => acknowledged = true,
          ),
        ),
      );

      final accept = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'قبول العرض'),
      );
      expect(accept.onPressed, isNull);

      await tester.tap(find.text('أوافق على ما ذكره المزوّد'));
      await tester.pump();
      expect(acknowledged, isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('بعد تسجيل الإقرار يُفتح القبول ويظهر نص التسجيل', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ActiveOrderWidget(
            order: _order(
              'priced',
              price: 500,
              notes: 'الكوبلن محتاج تغيير',
              consent: true,
            ),
            onAccept: () async {},
          ),
        ),
      );

      final accept = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'قبول العرض'),
      );
      expect(accept.onPressed, isNotNull);
      expect(find.text('تم تسجيل موافقتك على كلام المزوّد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('بدون ملاحظات أو صور لا يُطلب إقرار ويبقى القبول متاحاً', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          ActiveOrderWidget(
            order: _order('priced', price: 500),
            onAccept: () async {},
          ),
        ),
      );

      expect(find.text('أوافق على ما ذكره المزوّد'), findsNothing);
      final accept = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'قبول العرض'),
      );
      expect(accept.onPressed, isNotNull);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('سطر الانتظار', () {
    testWidgets('pending يوضّح أننا بانتظار رد المزوّد', (tester) async {
      await tester.pumpWidget(_wrap(ActiveOrderWidget(order: _order('pending'))));
      expect(find.text('بانتظار رد المزوّد'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('pending مع مهلة تلقائية يعرض العدّاد', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ActiveOrderWidget(
            order: _order(
              'pending',
              deadline: DateTime.now().add(const Duration(minutes: 4)),
            ),
          ),
        ),
      );
      expect(find.text('مهلة رد المزوّد'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('confirmed يوضّح أننا بانتظار تنفيذ المزوّد', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ActiveOrderWidget(
            order: _order('confirmed', price: 500, consent: true),
          ),
        ),
      );
      expect(find.text('بانتظار المزوّد لإتمام الطلب'), findsOneWidget);
      expect(
        find.text('تتابع موقعه ووصوله من شاشة الطلب'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  });
}
