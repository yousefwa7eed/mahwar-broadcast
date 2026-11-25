// حارس أساسيات لوحة المزوّد الجديدة:
//  1. بطاقة الآراء تعرض المتوسط والعدد والتعليقات، وتنادي «عرض الكل»
//  2. عند غياب الآراء تُعرض نصيحة الجذب بدل مساحة فارغة
//  3. بطاقة «إزاي تستقبل الطلبات؟» تعرض الخطوات الثلاث

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/models/provider_review.dart';
import 'package:mahwar/features/provider_home/widgets/provider_how_to_receive_card.dart';
import 'package:mahwar/features/provider_home/widgets/provider_reviews_card.dart';

ProviderReview _review({int rating = 5, String? comment = 'خدمة ممتازة'}) {
  return ProviderReview(
    ratingId: 'r1',
    rating: rating,
    comment: comment,
    createdAt: DateTime(2026, 11, 10),
    reviewerName: 'أحمد محمد',
    totalCount: 1,
  );
}

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('آراء العملاء: المتوسط والعدد وأحدث تعليق ظاهرون', (tester) async {
    var viewAllTapped = false;
    await tester.pumpWidget(
      _wrap(
        ProviderReviewsCard(
          average: 4.5,
          ratingCount: 12,
          reviews: [_review()],
          isLoading: false,
          failed: false,
          onRetry: () {},
          onViewAll: () => viewAllTapped = true,
        ),
      ),
    );

    expect(find.text('آراء العملاء'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('12 تقييم'), findsOneWidget);
    expect(find.text('أحمد محمد'), findsOneWidget);
    expect(find.text('خدمة ممتازة'), findsOneWidget);

    await tester.tap(find.text('عرض الكل'));
    expect(viewAllTapped, isTrue);
  });

  testWidgets('بلا تقييمات: تظهر نصيحة الجذب بدل قائمة فارغة', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ProviderReviewsCard(
          average: 0,
          ratingCount: 0,
          reviews: [],
          isLoading: false,
          failed: false,
          onRetry: _noop,
        ),
      ),
    );

    expect(find.text('خلي العملاء يلاقوك'), findsOneWidget);
    expect(find.text('عرض الكل'), findsNothing);
  });

  testWidgets('فشل التحميل: رسالة وزر إعادة المحاولة', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      _wrap(
        ProviderReviewsCard(
          average: 0,
          ratingCount: 0,
          reviews: const [],
          isLoading: false,
          failed: true,
          onRetry: () => retried = true,
        ),
      ),
    );

    expect(find.text('تعذّر تحميل التقييمات'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    expect(retried, isTrue);
  });

  testWidgets('كارت الإرشاد يعرض العنوان والخطوات الثلاث', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SingleChildScrollView(child: ProviderHowToReceiveCard()),
      ),
    );

    expect(find.text('إزاي تستقبل الطلبات؟'), findsOneWidget);
    expect(find.text('خلّيك متاح'), findsOneWidget);
    expect(find.text('كمّل بياناتك'), findsOneWidget);
    expect(find.text('رد بسرعة وكمّل'), findsOneWidget);
  });
}

void _noop() {}
