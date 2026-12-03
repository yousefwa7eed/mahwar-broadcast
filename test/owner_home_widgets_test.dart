// اختبارات شاشة المالك الجديدة:
//  1. شريط التقدّم العمودي (OrderProgressStepper) بملصقات العميل
//  2. بطاقة الطلب النشط (ActiveOrderWidget) — المحتوى وفتح التتبع عند النقر
// لا تتطلب أي plugin (Firebase/Supabase) لتشغيلها.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/constants/app_colors.dart';
import 'package:mahwar/core/models/order.dart';
import 'package:mahwar/features/owner_home/widgets/active_order_widget.dart';
import 'package:mahwar/features/owner_home/widgets/provider_rating_dialog.dart';
import 'package:mahwar/features/provider_home/widgets/order_live_badge.dart';
import 'package:mahwar/features/provider_home/widgets/order_progress_stepper.dart';

Order orderWith(
  OrderStatus status, {
  double? price,
  int elapsedMinutes = 0,
  int? confirmedMinutesAgo,
  String? notes,
  List<String>? photos,
}) {
  return Order.fromJson({
    'id': '00000000-0000-0000-0000-000000000001',
    'car_owner_id': '00000000-0000-0000-0000-000000000002',
    'provider_id': '00000000-0000-0000-0000-000000000003',
    'service_type_id': 'crane',
    'status': _statusWire(status),
    'offered_price': price,
    'owner_phone': '01000000000',
    'latitude': 30.0,
    'longitude': 31.0,
    'car_make': 'Toyota',
    'car_model': 'Corolla',
    'car_year': 2020,
    'provider_notes': notes,
    'provider_attachments': photos,
    'updated_at': confirmedMinutesAgo == null
        ? null
        : DateTime.now()
              .toUtc()
              .subtract(Duration(minutes: confirmedMinutesAgo))
              .toIso8601String(),
    'created_at':
        DateTime.now().toUtc().subtract(Duration(minutes: elapsedMinutes)).toIso8601String(),
  });
}

String _statusWire(OrderStatus status) {
  switch (status) {
    case OrderStatus.priced:
      return 'priced';
    case OrderStatus.confirmed:
      return 'confirmed';
    case OrderStatus.completed:
      return 'completed';
    case OrderStatus.rejectedByProvider:
      return 'rejected_by_provider';
    case OrderStatus.rejectedByOwner:
      return 'rejected_by_owner';
    case OrderStatus.cancelled:
      return 'cancelled';
    case OrderStatus.pending:
      return 'pending';
    case OrderStatus.awaitingCompletion:
      return 'awaiting_completion';
  }
}

void main() {
  group('OrderProgressStepper — النسخة العمودية بملصقات العميل', () {
    Widget buildStepper(OrderStatus status) {
      return OrderProgressStepperWrapper(status: status);
    }

    testWidgets('يعرض المراحل الأربع بترتيب العميل', (tester) async {
      await tester.pumpWidget(buildStepper(OrderStatus.pending));

      expect(find.text('تم الإرسال'), findsOneWidget);
      expect(find.text('استجابة المزوّد'), findsOneWidget);
      expect(find.text('التأكيد'), findsOneWidget);
      expect(find.text('الإتمام'), findsOneWidget);
    });

    testWidgets('استجابة المزوّد (priced) تعتبر المرحلة الأولى مكتملة', (tester) async {
      await tester.pumpWidget(buildStepper(OrderStatus.priced));

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('التأكيد (confirmed) يعتبر أول مرحلتين مكتملتين', (tester) async {
      await tester.pumpWidget(buildStepper(OrderStatus.confirmed));

      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    });

    // ألوان الواصل: أخضر لكل واصل مؤدٍّ لمرحلة منتهية، ولون الخدمة لما يؤدّي
    // للمرحلة الجارية. الواصل العمودي مبنيّ على FractionallySizedBox بارتفاع
    // نسبي — نقرأ لون الجزء الملآن فقط، ونستبعد الواصل الفارغ (heightFactor 0)
    // المؤدّي لمرحلة لم تُبدأ بعد.
    List<Color?> visibleConnectorColors(WidgetTester tester) {
      return tester
          .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
          .where((box) => (box.heightFactor ?? 0) > 0)
          .map(
            (box) => ((box.child! as DecoratedBox).decoration as BoxDecoration)
                .color,
          )
          .toList();
    }

    testWidgets('واصل المرحلتين المنتهيتين أخضر والواصل للجارية بلون الخدمة',
        (tester) async {
      await tester.pumpWidget(buildStepper(OrderStatus.confirmed));

      expect(
        visibleConnectorColors(tester),
        [AppColors.success, AppColors.orangePrimary],
      );
    });

    testWidgets('عند اكتمال مرحلة إضافية يتحوّل الواصل الذي قبلها للأخضر',
        (tester) async {
      await tester.pumpWidget(buildStepper(OrderStatus.priced));
      expect(visibleConnectorColors(tester), [AppColors.orangePrimary]);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(buildStepper(OrderStatus.completed));

      expect(
        visibleConnectorColors(tester),
        [
          AppColors.success,
          AppColors.success,
          AppColors.orangePrimary,
        ],
      );
    });
  });

  group('ActiveOrderWidget — بطاقة حالة الطلب النشط', () {
    testWidgets('يعرض بيانات الطلب والسعر وشريط التقدّم العمودي', (tester) async {
      final order = orderWith(OrderStatus.priced, price: 500);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
      );

      expect(find.text('تم تقديم عرض'), findsOneWidget);
      expect(find.text('Toyota Corolla 2020'), findsOneWidget);
      expect(find.text('500 EGP'), findsOneWidget);
      expect(find.text('تم الإرسال'), findsOneWidget);
      expect(find.text('استجابة المزوّد'), findsOneWidget);
      expect(find.text('التأكيد'), findsOneWidget);
      expect(find.text('الإتمام'), findsOneWidget);

      // إفراغ الشجرة لإيقاف المؤقّت الحي قبل نهاية الاختبار
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('يعرض الكرة الصفراء + التوقيت أثناء الانتظار', (tester) async {
      final order = orderWith(OrderStatus.priced, price: 500, elapsedMinutes: 3);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
      );

      expect(find.text('منذ 3 دقيقة'), findsOneWidget);
      expect(
        tester.widget<OrderLiveBadge>(find.byType(OrderLiveBadge)).dotColor,
        AppColors.warning,
      );

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('تتحوّل الكرة إلى خضراء عند التأكيد (خطوة قبل الإتمام) والاكتمال',
        (tester) async {
      for (final status in [OrderStatus.confirmed, OrderStatus.completed]) {
        final order = orderWith(status, price: 500, elapsedMinutes: 3);
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
        );

        expect(
          tester.widget<OrderLiveBadge>(find.byType(OrderLiveBadge)).dotColor,
          AppColors.success,
        );
      }

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('النقر على البطاقة يستدعي فتح التتبع', (tester) async {
      final order = orderWith(OrderStatus.confirmed, price: 500);
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveOrderWidget(order: order, onTap: () => tapped = true),
          ),
        ),
      );

      await tester.tap(find.byType(ActiveOrderWidget));
      expect(tapped, isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('عرض السعر يعرض أزرار قبول/رفض في البطاقة مباشرة', (tester) async {
      final order = orderWith(OrderStatus.priced, price: 500);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
      );

      expect(find.text('قبول العرض'), findsOneWidget);
      expect(find.text('رفض'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('بانر العرض يوضّح أن السعر من المزوّد ويتغيّر بعد التأكيد',
        (tester) async {
      final priced = orderWith(OrderStatus.priced, price: 500);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: priced))),
      );

      // أثناء انتظار القرار: رسالة «رد المزوّد» مع السعر
      expect(find.text('ردّ المزوّد على طلبك بعرض سعر'), findsOneWidget);
      expect(find.text('500 EGP'), findsOneWidget);
      expect(find.byIcon(Icons.request_quote_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox());

      final confirmed = orderWith(OrderStatus.confirmed, price: 500);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: confirmed))),
      );

      // بعد التأكيد: «السعر المتفق عليه» بعلامة توثيق
      expect(find.text('السعر المُتفق عليه'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('التأكيد يخفي أزرار القبول/الرفض', (tester) async {
      final order = orderWith(OrderStatus.confirmed, price: 500);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
      );

      expect(find.text('قبول العرض'), findsNothing);
      expect(find.text('رفض'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('النقر على قبول يستدعي onAccept', (tester) async {
      final order = orderWith(OrderStatus.priced, price: 500);
      var accepted = false;
      var rejected = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveOrderWidget(
              order: order,
              onAccept: () async => accepted = true,
              onReject: () async => rejected = true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('قبول العرض'));
      await tester.pump();

      expect(accepted, isTrue);
      expect(rejected, isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('النقر على رفض يستدعي onReject دون قبول', (tester) async {
      final order = orderWith(OrderStatus.priced, price: 500);
      var accepted = false;
      var rejected = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveOrderWidget(
              order: order,
              onAccept: () async => accepted = true,
              onReject: () async => rejected = true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('رفض'));
      await tester.pump();

      expect(rejected, isTrue);
      expect(accepted, isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('بانتظار الإغلاق يعرض أزرار التأكيد والبلاغ ويستدعي كل callback',
        (tester) async {
      final order = orderWith(OrderStatus.awaitingCompletion, price: 500);
      var confirmed = false;
      var reported = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveOrderWidget(
                order: order,
                onConfirmCompletion: () async => confirmed = true,
                onReportProblem: () async => reported = true,
              ),
            ),
          ),
        ),
      );

      // الإغلاق متاح من البطاقة نفسها — لا حاجة لفتح شاشة التتبع.
      expect(find.text('تمّت بشكل مرضي'), findsOneWidget);
      expect(find.text('عندي مشكلة'), findsOneWidget);

      await tester.tap(find.text('تمّت بشكل مرضي'));
      await tester.pump();
      expect(confirmed, isTrue);
      expect(reported, isFalse);

      await tester.tap(find.text('عندي مشكلة'));
      await tester.pump();
      expect(reported, isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('الحالات غير المنتظرة لا تعرض أزرار الإغلاق', (tester) async {
      final order = orderWith(OrderStatus.confirmed, price: 500);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveOrderWidget(
                order: order,
                onConfirmCompletion: () async {},
                onReportProblem: () async {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('تمّت بشكل مرضي'), findsNothing);
      expect(find.text('عندي مشكلة'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('ActiveOrderWidget — ملاحظات وصور المزوّد في البطاقة', () {
    testWidgets('عرض السعر مع ملاحظات وصور يعرضهما مع سطر الإقرار', (tester) async {
      final order = orderWith(
        OrderStatus.priced,
        price: 500,
        notes: 'الكوبلن الخلفي محتاج تغيير',
        photos: const ['https://example.com/a.jpg'],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveOrderWidget(order: order),
            ),
          ),
        ),
      );
      await tester.pump();

      // الملاحظات النصية بنصّها الكامل داخل البطاقة (لا صفحة التفاصيل فقط).
      expect(find.text('ملاحظات المزوّد'), findsOneWidget);
      expect(find.text('الكوبلن الخلفي محتاج تغيير'), findsOneWidget);

      // صور المزوّد مع عنوانها، في معرض أفقي داخل البطاقة.
      expect(find.text('صور أرسلها المزوّد'), findsOneWidget);
      expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);

      // إقرار صريح قبل القبول: زر «أوافق» داخل البطاقة نفسها.
      expect(find.text('أوافق على ما ذكره المزوّد'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsWidgets);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('بعد التأكيد تبقى الملاحظات ويختفي سطر الإقرار', (tester) async {
      final order = orderWith(
        OrderStatus.confirmed,
        price: 500,
        notes: 'الكوبلن الخلفي محتاج تغيير',
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
      );

      expect(find.text('الكوبلن الخلفي محتاج تغيير'), findsOneWidget);
      expect(find.text('صور أرسلها المزوّد'), findsNothing);
      expect(find.text('أوافق على ما ذكره المزوّد'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('بدون ملاحظات أو صور لا يُرسم صندوق الرد أصلاً', (tester) async {
      final order = orderWith(OrderStatus.priced, price: 500);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ActiveOrderWidget(order: order))),
      );

      expect(find.text('ملاحظات المزوّد'), findsNothing);
      expect(find.text('صور أرسلها المزوّد'), findsNothing);
      expect(find.byIcon(Icons.fact_check_outlined), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('ActiveOrderWidget — تحذير صمت المزوّد', () {
    Widget host(Order order) => MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ActiveOrderWidget(order: order)),
          ),
        );

    testWidgets('طلب مؤكَّد منذ 10 دقائق بلا أي نقطة موقع يعرض التحذير',
        (tester) async {
      await tester.pumpWidget(
        host(orderWith(OrderStatus.confirmed, price: 500, confirmedMinutesAgo: 10)),
      );

      expect(
        find.text('لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.location_off_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('طلب مؤكَّد للتو لا يعرض تحذير الصمت', (tester) async {
      await tester.pumpWidget(
        host(orderWith(OrderStatus.confirmed, price: 500, confirmedMinutesAgo: 1)),
      );

      expect(
        find.text('لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.'),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('طلب غير مؤكَّد لا يعرض تحذير الصمت', (tester) async {
      await tester.pumpWidget(
        host(orderWith(OrderStatus.priced, price: 500, confirmedMinutesAgo: 30)),
      );

      expect(
        find.text('لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.'),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('OrderLiveBadge — الدائرة والتوقيت الحي', () {
    test('تنسيق المدة المنقضية', () {
      final now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      expect(OrderLiveBadge.formatElapsed(null), '');
      expect(OrderLiveBadge.formatElapsed(now, asOf: now), 'الآن');
      expect(
        OrderLiveBadge.formatElapsed(now.subtract(const Duration(seconds: 30)), asOf: now),
        'الآن',
      );
      expect(
        OrderLiveBadge.formatElapsed(now.subtract(const Duration(minutes: 5)), asOf: now),
        'منذ 5 دقيقة',
      );
      expect(
        OrderLiveBadge.formatElapsed(now.subtract(const Duration(hours: 2)), asOf: now),
        'منذ 2 ساعة',
      );
      expect(
        OrderLiveBadge.formatElapsed(now.subtract(const Duration(days: 3)), asOf: now),
        'منذ 3 يوم',
      );
    });

    testWidgets('تظهر مدة مثل «منذ 4 دقيقة» للطلب المنشأ حديثاً', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderLiveBadge(
              createdAt: DateTime.now().toUtc().subtract(const Duration(minutes: 4)),
              dotColor: AppColors.success,
            ),
          ),
        ),
      );

      expect(find.text('منذ 4 دقيقة'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('ProviderRatingDialog — نافذة تقييم المزوّد', () {
    testWidgets('تعرض العنوان والنجوم وحقل التعليق والأزرار', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const ProviderRatingDialog(
                      orderId: '00000000-0000-0000-0000-000000000001',
                      providerName: 'أحمد',
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('قيّم تجربتك مع المزوّد'), findsOneWidget);
      expect(find.text('كيف كانت خدمة «أحمد»؟'), findsOneWidget);
      expect(find.byIcon(Icons.star_border_rounded), findsNWidgets(5));
      expect(find.text('أضف تعليقاً (اختياري)...'), findsOneWidget);
      expect(find.text('إرسال التقييم'), findsOneWidget);
      expect(find.text('التقييم لاحقاً'), findsOneWidget);
    });

    testWidgets('اختيار نجمة يملؤها، و«التقييم لاحقاً» يغلق النافذة', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const ProviderRatingDialog(
                      orderId: '00000000-0000-0000-0000-000000000001',
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.star_rounded), findsNothing);

      // اختر النجمة الثالثة
      await tester.tap(find.byIcon(Icons.star_border_rounded).at(2));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));

      // إغلاق النافذة بدون إرسال
      await tester.tap(find.text('التقييم لاحقاً'));
      await tester.pumpAndSettle();
      expect(find.text('قيّم تجربتك مع المزوّد'), findsNothing);
    });
  });
}

class OrderProgressStepperWrapper extends StatelessWidget {
  final OrderStatus status;
  const OrderProgressStepperWrapper({super.key, required this.status});

  static const List<String> _ownerLabels = [
    'تم الإرسال',
    'استجابة المزوّد',
    'التأكيد',
    'الإتمام',
  ];

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: OrderProgressStepper(
          status: status,
          direction: Axis.vertical,
          labels: _ownerLabels,
        ),
      ),
    );
  }
}