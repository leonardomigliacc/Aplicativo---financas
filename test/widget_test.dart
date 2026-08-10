import 'package:app_contas/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app opens with empty state', (tester) async {
    await tester.pumpWidget(const ContaApp());
    await tester.pumpAndSettle();

    expect(find.text('Controle de contas'), findsOneWidget);
    expect(find.text('Nenhuma conta cadastrada ainda.'), findsOneWidget);
  });

  testWidgets('creates and marks a bill as paid', (tester) async {
    await tester.pumpWidget(const ContaApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nova conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nome da conta'), 'Energia');
    await tester.enterText(find.bySemanticsLabel('Valor'), '125,50');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Energia'), findsOneWidget);
    expect(find.textContaining('R\$'), findsOneWidget);

    await tester.tap(find.byTooltip('Marcar como paga'));
    await tester.pumpAndSettle();

    expect(find.textContaining('• Paga'), findsOneWidget);
    expect(find.byTooltip('Marcar como pendente'), findsOneWidget);
  });

  testWidgets('validates required name and positive amount', (tester) async {
    await tester.pumpWidget(const ContaApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nova conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Valor'), '0');
    await tester.tap(find.text('Salvar'));
    await tester.pump();

    expect(find.text('Informe o nome da conta.'), findsOneWidget);
    expect(find.text('Informe um valor maior que zero.'), findsOneWidget);
  });
}
