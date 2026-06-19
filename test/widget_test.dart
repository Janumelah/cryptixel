import 'package:flutter_test/flutter_test.dart';
import 'package:cryptixel/main.dart';

void main() {

  testWidgets(
    'Cryptixel app loads successfully',
    (WidgetTester tester) async {

      await tester.pumpWidget(
        const CryptixelApp(),
      );

      expect(find.text('CRYPTIXEL'),
          findsOneWidget);
    },
  );
}