import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/models/notification_model.dart';
import 'package:mahwar/core/widgets/profile_name_text.dart';

void main() {
  group('isDirectImageUrl — رابط صورة مباشر لا صفحة', () {
    test('رابط صفحة Google Images يُرفض', () {
      expect(
        NotificationModel.isDirectImageUrl(
          'https://www.google.com/imgres?imgurl=https://x/a.jpg&tbm=isch',
        ),
        isFalse,
      );
      expect(
        NotificationModel.isDirectImageUrl(
          'https://google.com/url?q=https://x/a.jpg',
        ),
        isFalse,
      );
    });

    test('صفحة نتائج Bing للصور تُرفض', () {
      expect(
        NotificationModel.isDirectImageUrl(
          'https://www.bing.com/images/search?q=car',
        ),
        isFalse,
      );
    });

    test('ملف صورة بامتداد معروف يُقبل', () {
      for (final url in [
        'https://cdn.example.com/broadcast/a.jpg',
        'https://cdn.example.com/broadcast/a.JPEG',
        'https://cdn.example.com/a.png?width=800',
        'https://cdn.example.com/a.webp',
      ]) {
        expect(NotificationModel.isDirectImageUrl(url), isTrue, reason: url);
      }
    });

    test('مسار تخزين Supabase العام يُقبل بلا فحص امتداد', () {
      expect(
        NotificationModel.isDirectImageUrl(
          'https://abc.supabase.co/storage/v1/object/public/broadcast/promo',
        ),
        isTrue,
      );
    });

    test('صفحة ويب عادية أو رابط غير http يُرفض', () {
      expect(
        NotificationModel.isDirectImageUrl('https://example.com/news/promo'),
        isFalse,
      );
      expect(NotificationModel.isDirectImageUrl('ftp://x/a.jpg'), isFalse);
      expect(NotificationModel.isDirectImageUrl('not a url'), isFalse);
    });

    test('hasUsableImage يقرأ metadata.image_url', () {
      final bad = NotificationModel(
        id: 'n1',
        userId: 'u1',
        type: 'broadcast',
        metadata: const {
          'image_url': 'https://www.google.com/imgres?imgurl=x',
        },
      );
      final good = NotificationModel(
        id: 'n2',
        userId: 'u1',
        type: 'broadcast',
        metadata: const {'image_url': 'https://cdn.example.com/a.jpg'},
      );
      expect(bad.hasUsableImage, isFalse);
      expect(good.hasUsableImage, isTrue);
    });
  });

  group('shortDisplayName — الاسم الثنائي في الترحيب', () {
    test('يقصّ إلى أول كلمتين', () {
      expect(shortDisplayName('أحمد محمد علي حسن', 2), 'أحمد محمد');
    });

    test('يتعامل مع المسافات الزائدة', () {
      expect(shortDisplayName('  أحمد   محمد  ', 2), 'أحمد محمد');
    });

    test('اسم من كلمة واحدة يبقى كما هو', () {
      expect(shortDisplayName('أحمد', 2), 'أحمد');
    });
  });
}
