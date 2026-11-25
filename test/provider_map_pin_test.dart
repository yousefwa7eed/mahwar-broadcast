// حارس شكل علامة المزوّد على خريطة الخدمات:
// اسم مقروء تحت العلامة، وجه افتراضي واضح لمزوّد بلا صورة، والنقر يفتح
// التفاصيل. البروز هنا عرض محلي فقط ولا يغيّر شيئًا عند العميل.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/features/provider_map/provider_map_appearance.dart';
import 'package:mahwar/features/provider_map/widgets/provider_map_pin.dart';

void main() {
  testWidgets('علامة المزوّد تعرض الاسم والوجه الافتراضي وتستجيب للنقر', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ProviderMapPin(
              label: 'ورشة النور',
              isOnline: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('ورشة النور'), findsOneWidget);
    // بلا صورة: أيقونة الورشة بدل دائرة رمادية بلا ملامح.
    expect(find.byIcon(Icons.storefront_rounded), findsOneWidget);

    await tester.tap(find.byType(ProviderMapPin));
    expect(tapped, isTrue);
  });

  test('أي قيمة بروز غائبة أو غير معروفة ترجع للمتوازن', () {
    expect(MapPinProminence.parse(null), MapPinProminence.balanced);
    expect(MapPinProminence.parse('unexpected'), MapPinProminence.balanced);
    expect(MapPinProminence.parse('bold'), MapPinProminence.bold);
  });
}
