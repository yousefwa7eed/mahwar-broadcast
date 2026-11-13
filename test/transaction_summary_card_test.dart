import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/order.dart';
import 'package:mahwar/core/models/price_revision.dart';
import 'package:mahwar/features/orders_history/orders_history_screen.dart';
import 'package:mahwar/features/request_tracking/widgets/order_timeline_card.dart';
import 'package:mahwar/features/request_tracking/widgets/transaction_summary_card.dart';

Order _order(
  OrderStatus status, {
  DateTime? createdAt,
  DateTime? updatedAt,
  double? price,
  String? providerId,
}) {
  return Order(
    id: 'order-1',
    carOwnerId: 'owner-1',
    providerId: providerId,
    serviceTypeId: 'roadside',
    status: status,
    offeredPrice: price,
    latitude: 30.0,
    longitude: 31.0,
    carMake: 'Toyota',
    carModel: 'Corolla',
    carYear: 2022,
    createdAt: createdAt ?? DateTime.utc(2026, 9, 10, 10, 0),
    updatedAt: updatedAt,
  );
}

PriceRevision _revision({
  PriceRevisionStatus status = PriceRevisionStatus.pending,
  String? providerChoice,
  DateTime? createdAt,
  DateTime? decidedAt,
  DateTime? respondDeadline,
  double oldPrice = 400,
  double newPrice = 500,
}) {
  return PriceRevision(
    id: 'rev-1',
    orderId: 'order-1',
    providerId: 'p1',
    oldPrice: oldPrice,
    newPrice: newPrice,
    reason: 'قطع غيار إضافية',
    status: status,
    providerChoice: providerChoice,
    respondDeadline: respondDeadline ?? DateTime.utc(2026, 9, 10, 10, 10),
    decidedAt: decidedAt,
    createdAt: createdAt ?? DateTime.utc(2026, 9, 10, 10, 0),
  );
}

void main() {
  group('buildTransactionPath — مسار المعاملة', () {
    test('طلبا مكتمل: كل أحداث الاكتمال بالترتيب', () {
      final created = DateTime.utc(2026, 9, 10, 9);
      final closed = DateTime.utc(2026, 9, 10, 12);
      final events = buildTransactionPath(
        _order(OrderStatus.completed,
            createdAt: created, updatedAt: closed, price: 500, providerId: 'p1'),
        null,
      );

      expect(events.first.label, 'تم إرسال الطلب');
      expect(events.first.time, created);
      expect(
        events.map((e) => e.label),
        containsAll([
          'استلم المزوّد الطلب',
          'قدّم المزوّد عرض السعر (500 EGP)',
          'تم تأكيد العرض',
          'تم إتمام المعاملة',
        ]),
      );
      expect(events.last.kind, TransactionEventKind.success);
      expect(events.last.time, closed);
    });

    test('رفض من العميل: آخر حدث failure والسبب يوضّح الجهة', () {
      final events = buildTransactionPath(
        _order(OrderStatus.rejectedByOwner,
            price: 500, providerId: 'p1', updatedAt: DateTime.utc(2026, 9, 10, 11)),
        null,
      );

      expect(events.last.label, 'رفض العميل عرض السعر');
      expect(events.last.kind, TransactionEventKind.failure);
      expect(transactionFailureReason(_order(OrderStatus.rejectedByOwner), null),
          'رفض من جهة العميل');
    });

    test('رفض من المزوّد بلا عرض سعر سابق: مسار قصير وسبب واضح', () {
      final events = buildTransactionPath(
        _order(OrderStatus.rejectedByProvider, providerId: 'p1'),
        null,
      );

      expect(events.last.label, 'رفض المزوّد المعاملة');
      expect(
        events.map((e) => e.label),
        isNot(contains('قدّم المزوّد عرض السعر')),
      );
      expect(
          transactionFailureReason(
              _order(OrderStatus.rejectedByProvider), null),
          'رفض من جهة المزوّد');
    });

    test('الإلغاء: إلغاء تلقائي (مهلة الاستجابة)', () {
      final events = buildTransactionPath(_order(OrderStatus.cancelled), null);
      expect(events.last.label, 'أُلغي الطلب (انتهت مهلة الاستجابة)');
      expect(transactionFailureReason(_order(OrderStatus.cancelled), null),
          'إلغاء تلقائي (انتهت مهلة الاستجابة)');
    });

    test('الطلبات غير المنتهية لا تحمل حدث ختامي', () {
      for (final s in [OrderStatus.pending, OrderStatus.priced, OrderStatus.confirmed]) {
        final events = buildTransactionPath(_order(s), null);
        expect(
          events.last.kind,
          isNot(anyOf(TransactionEventKind.success, TransactionEventKind.failure)),
          reason: 'الحالة $s يجب ألا تعطي حدث ختامي',
        );
      }
    });
  });

  group('TransactionSummaryCard — بطاقة الملخص', () {
    testWidgets('مكتمل: عنوان، شارة النجاح، اسم المزوّد والمسار', (tester) async {
      final order = _order(OrderStatus.completed,
          price: 500, providerId: 'p1', updatedAt: DateTime.utc(2026, 9, 10, 12));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionSummaryCard(
              order: order,
              providerName: 'ورشة أحمد',
              workshopName: 'ورشة أحمد',
            ),
          ),
        ),
      );

      expect(find.text('ملخّص المعاملة'), findsOneWidget);
      expect(find.text('تمت المعاملة بنجاح'), findsOneWidget);
      expect(find.text('ورشة أحمد'), findsOneWidget);
      expect(find.text('مسار المعاملة'), findsOneWidget);
      expect(find.text('تم إتمام المعاملة'), findsOneWidget);
      expect(find.text('تاريخ المعاملة'), findsOneWidget);
      expect(find.text('تاريخ الإنهاء'), findsOneWidget);
    });

    testWidgets('رفض من العميل: شارة فشل + توضيح الجهة الرافضة', (tester) async {
      final order = _order(OrderStatus.rejectedByOwner,
          price: 500, providerId: 'p1', updatedAt: DateTime.utc(2026, 9, 10, 11));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionSummaryCard(
              order: order,
              providerName: 'ورشة أحمد',
            ),
          ),
        ),
      );

      expect(find.text('لم تُنجز المعاملة'), findsOneWidget);
      expect(find.text('رفض من جهة العميل'), findsOneWidget);
      expect(find.text('رفض العميل عرض السعر'), findsOneWidget);
    });
  });

  group('أحداث تعديل السعر بعد الكشف — مسار الطلب', () {
    test('مراجعة معلّقة: حدث الطلب وحدث الانتظار بلا حسم نهائي', () {
      final events = buildTransactionPath(
        _order(OrderStatus.confirmed, price: 400, providerId: 'p1'),
        null,
        revision: _revision(),
      );

      expect(
        events.map((e) => e.label),
        containsAll([
          'طلب المزوّد تعديل السعر بعد الكشف (400 ← 500 EGP)',
          'بانتظار الرد على السعر الجديد',
        ]),
      );
      expect(events.last.kind, TransactionEventKind.waiting);
      expect(
        events.map((e) => e.kind),
        isNot(anyOf(TransactionEventKind.success, TransactionEventKind.failure)),
      );
    });

    test('موافقة العميل: حدث نجاح بتوقيت القرار قبل الإتمام', () {
      final decided = DateTime.utc(2026, 9, 10, 10, 4);
      final events = buildTransactionPath(
        _order(OrderStatus.completed,
            price: 500, providerId: 'p1', updatedAt: DateTime.utc(2026, 9, 10, 12)),
        null,
        revision: _revision(
          status: PriceRevisionStatus.approved,
          decidedAt: decided,
        ),
      );

      final approved = events.firstWhere(
        (e) => e.label == 'تمت الموافقة على السعر الجديد',
      );
      expect(approved.kind, TransactionEventKind.success);
      expect(approved.time, decided);
      expect(
        events.indexOf(approved),
        lessThan(events.indexWhere((e) => e.label == 'تم إتمام المعاملة')),
      );
    });

    test('رفض ثم إكمال بالسعر الأصلي: حدثان بلا فشل للمعاملة', () {
      final decided = DateTime.utc(2026, 9, 10, 10, 3);
      final events = buildTransactionPath(
        _order(OrderStatus.confirmed,
            price: 400, providerId: 'p1', updatedAt: decided),
        null,
        revision: _revision(
          status: PriceRevisionStatus.rejected,
          providerChoice: RevisionChoice.continueOriginal,
          decidedAt: decided,
        ),
      );

      expect(
        events.map((e) => e.label),
        containsAll([
          'رُفض السعر الجديد',
          'قرّر المزوّد الإكمال بالسعر الأصلي (400 EGP)',
        ]),
      );
      expect(events.last.kind, TransactionEventKind.accent);
      expect(
        transactionFailureReason(
          _order(OrderStatus.confirmed, price: 400, providerId: 'p1'),
          null,
          revision: _revision(
            status: PriceRevisionStatus.rejected,
            providerChoice: RevisionChoice.continueOriginal,
            decidedAt: decided,
          ),
        ),
        isNull,
      );
    });

    test('رفض ثم انسحاب: حدث انسحاب نهائي بلا تكرار «رفض المزوّد»', () {
      final order = _order(OrderStatus.rejectedByProvider,
          price: 400,
          providerId: 'p1',
          updatedAt: DateTime.utc(2026, 9, 10, 10, 8));
      final revision = _revision(
        status: PriceRevisionStatus.rejected,
        providerChoice: RevisionChoice.withdraw,
        decidedAt: DateTime.utc(2026, 9, 10, 10, 3),
      );
      final events = buildTransactionPath(order, null, revision: revision);

      expect(events.last.label, 'انسحب المزوّد بعد رفض السعر الجديد');
      expect(events.last.kind, TransactionEventKind.failure);
      expect(
        events.map((e) => e.label),
        isNot(contains('رفض المزوّد المعاملة')),
      );
      expect(
        transactionFailureReason(order, null, revision: revision),
        'انسحاب المزوّد بعد رفض السعر الجديد',
      );
    });

    test('انتهاء المهلة: يُفرَّق عن رفض العميل بالوقت ويبقى بانتظار المزوّد', () {
      final deadline = DateTime.utc(2026, 9, 10, 10, 10);
      final events = buildTransactionPath(
        _order(OrderStatus.confirmed, price: 400, providerId: 'p1'),
        null,
        revision: _revision(
          status: PriceRevisionStatus.rejected,
          respondDeadline: deadline,
          decidedAt: deadline.add(const Duration(seconds: 40)),
        ),
      );

      expect(
        events.map((e) => e.label),
        containsAll([
          'انتهت مهلة الرد — اعتُبر السعر الجديد مرفوضاً',
          'بانتظار قرار المزوّد: الإكمال بالسعر الأصلي أو الانسحاب',
        ]),
      );
    });

    testWidgets('بطاقة تتبّع الطلب تعرض أحداث المراجعة وهي جارية',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderTimelineCard(
              order: _order(OrderStatus.confirmed, price: 400, providerId: 'p1'),
              revision: _revision(),
            ),
          ),
        ),
      );

      expect(find.text('تتبّع الطلب'), findsOneWidget);
      expect(
        find.text('طلب المزوّد تعديل السعر بعد الكشف (400 ← 500 EGP)'),
        findsOneWidget,
      );
      expect(find.text('بانتظار الرد على السعر الجديد'), findsOneWidget);
      expect(find.text('تم تأكيد العرض'), findsOneWidget);
    });
  });

  group('orderMatchesDay — فلترة التاريخ', () {
    final order = _order(OrderStatus.completed,
        createdAt: DateTime.utc(2026, 9, 10, 20, 30));

    test('يطابق نفس اليوم المحلي', () {
      expect(orderMatchesDay(order, DateTime.utc(2026, 9, 10)), isTrue);
    });

    test('لا يطابق يوماً آخر', () {
      expect(orderMatchesDay(order, DateTime.utc(2026, 9, 11)), isFalse);
      expect(orderMatchesDay(order, DateTime.utc(2026, 8, 10)), isFalse);
    });
  });
}