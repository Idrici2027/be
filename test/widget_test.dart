import 'package:beapp/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home screen is Arabic RTL and labels preview honestly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MantiqAlTayrApp());
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byType(Scaffold))),
      TextDirection.rtl,
    );
    expect(find.text('MANTIQ AL-TAYR'), findsOneWidget);
    expect(find.text('﴿وَعُلِّمْنَا مَنطِقَ الطَّيْرِ﴾'), findsOneWidget);
    expect(find.text('استكشف الصوت، واكتشف أنماطه'), findsOneWidget);
    expect(find.byKey(const Key('spectrum-3d-view')), findsOneWidget);
    expect(find.byKey(const Key('record-control')), findsOneWidget);
    expect(find.text('شبكة معاينة فقط · لا توجد بيانات صوتية بعد'),
        findsOneWidget);
    expect(
      find.text('المحرّك الصوتي غير مدمج بعد؛ لا يتم إنشاء صوت الآن.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('generate-control')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
