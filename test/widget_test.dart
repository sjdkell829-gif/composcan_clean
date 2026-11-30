import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:composcan_clean/main.dart';

void main() {
  testWidgets('CompoScan abre y muestra buscador', (WidgetTester tester) async {
    await tester.pumpWidget(const CompoScanApp());
    expect(find.text('CompoScan'), findsWidgets);
    expect(find.text('¿Qué vas a soldar hoy?'), findsOneWidget);
  });

  testWidgets('Buscador encuentra IRFZ44N con la letra m',
      (WidgetTester tester) async {
    await tester.pumpWidget(const CompoScanApp());
    await tester.enterText(find.byType(TextField), 'm');
    await tester.pump();
    expect(find.text('IRFZ44N'), findsWidgets);
  });
}
