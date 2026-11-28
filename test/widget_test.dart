
import 'package:flutter_test/flutter_test.dart';
import 'package:project_clinic/main.dart';

void main() {
  testWidgets('MEDIPRO app test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('MEDIPRO TEST'), findsOneWidget);
  });
}
