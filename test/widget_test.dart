import 'package:app_contas/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app opens with empty state', (tester) async {
    await tester.pumpWidget(const ContaApp());

    expect(find.text('Controle de contas'), findsOneWidget);
    expect(find.text('Nenhuma conta cadastrada ainda.'), findsOneWidget);
  });
}
