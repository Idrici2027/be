import 'package:beapp/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the intentionally empty BE home screen', (tester) async {
    await tester.pumpWidget(const BeApp());

    expect(find.byKey(const Key('be-mark')), findsOneWidget);
    expect(find.text('Welcome'), findsNothing);
  });
}
