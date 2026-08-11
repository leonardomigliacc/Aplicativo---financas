import 'package:app_contas/main.dart';
import 'package:app_contas/models/bill.dart';
import 'package:app_contas/repositories/bill_repository.dart';
import 'package:app_contas/repositories/debt_repository.dart';
import 'package:app_contas/repositories/family_repository.dart';
import 'package:app_contas/screens/family_dashboard_page.dart';
import 'package:app_contas/screens/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app opens with empty state', (tester) async {
    await tester.pumpWidget(ContaApp(home: _testHome()));
    await tester.pumpAndSettle();

    expect(find.text('Família Teste'), findsOneWidget);
    expect(find.text('Nenhuma conta cadastrada ainda.'), findsOneWidget);
  });

  testWidgets('creates and marks a bill as paid', (tester) async {
    await tester.pumpWidget(ContaApp(home: _testHome()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nova conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nome da conta'), 'Energia');
    await tester.enterText(find.bySemanticsLabel('Valor'), '125,50');
    await tester.ensureVisible(find.text('Salvar'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Conta adicionada'), findsOneWidget);
    expect(find.textContaining('R\$'), findsWidgets);
    expect(find.text('Resumo do mês'), findsOneWidget);
    expect(find.text('A pagar'), findsOneWidget);
    expect(find.text('Pago'), findsOneWidget);
    expect(find.text('Total do mês'), findsOneWidget);
    expect(find.text('Gastos por categoria'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(find.text('Energia'), findsOneWidget);

    await tester.tap(find.byTooltip('Marcar como paga'));
    await tester.pumpAndSettle();

    expect(find.textContaining('• Paga'), findsOneWidget);
    expect(find.byTooltip('Marcar como pendente'), findsOneWidget);
  });

  testWidgets('shows monthly category breakdown', (tester) async {
    final repository = MemoryBillRepository();
    await tester.pumpWidget(
      ContaApp(
        home: HomePage(
          repository: repository,
          familyId: 'family-test',
          familyName: 'Família Teste',
          currentUserId: 'user-owner',
          userEmail: 'teste@example.com',
          membersStream: Stream.value(_testMembers),
          onSignOut: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nova conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nome da conta'), 'Mercado');
    await tester.enterText(find.bySemanticsLabel('Valor'), '250,00');
    await tester.tap(find.text('Casa').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alimentação').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Salvar'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(find.text('Mercado'), findsOneWidget);
    expect(find.textContaining('Alimentação'), findsWidgets);
    expect(find.textContaining('250,00'), findsWidgets);
  });

  testWidgets('validates required name and positive amount', (tester) async {
    await tester.pumpWidget(ContaApp(home: _testHome()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nova conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Valor'), '0');
    await tester.tap(find.text('Salvar'));
    await tester.pump();

    expect(find.text('Informe o nome da conta.'), findsOneWidget);
    expect(find.text('Informe um valor maior que zero.'), findsOneWidget);
  });

  testWidgets('shows the family member list', (tester) async {
    await tester.pumpWidget(ContaApp(home: _testHome()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Membros e convite'));
    await tester.pumpAndSettle();

    expect(find.text('Membros (2)'), findsOneWidget);
    expect(find.text('teste@example.com'), findsWidgets);
    expect(find.text('familiar@example.com'), findsOneWidget);
    expect(find.textContaining('Administrador • Você'), findsOneWidget);
    expect(find.text('Membro'), findsOneWidget);
  });

  testWidgets('creates monthly installments for future months', (tester) async {
    final repository = MemoryBillRepository();
    await tester.pumpWidget(ContaApp(home: _testHome(repository: repository)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nova conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Nome da conta'), 'Notebook');
    await tester.enterText(find.bySemanticsLabel('Valor'), '300,00');
    await tester.tap(find.text('Não repetir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parcelado').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Número de parcelas'), '3');
    await tester.ensureVisible(find.text('Salvar'));
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    final bills = await repository.watchBills().first;
    expect(bills, hasLength(3));
    expect(bills.map((bill) => bill.occurrenceNumber), [1, 2, 3]);
    expect(bills.every((bill) => bill.recurrenceType == 'installment'), isTrue);
    expect(find.text('3 contas adicionadas'), findsOneWidget);
  });

  testWidgets('lists bills in due-date order', (tester) async {
    final repository = MemoryBillRepository();
    final now = DateTime.now();
    await repository.saveAll([
      Bill(
        id: 'later',
        title: 'Conta do dia 20',
        amount: 200,
        dueDate: DateTime(now.year, now.month, 20),
      ),
      Bill(
        id: 'earlier',
        title: 'Conta do dia 05',
        amount: 100,
        dueDate: DateTime(now.year, now.month, 5),
      ),
    ]);

    await tester.pumpWidget(ContaApp(home: _testHome(repository: repository)));
    await tester.pumpAndSettle();
    expect(find.text('Contas por data'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    final earlierY = tester.getTopLeft(find.text('Conta do dia 05')).dy;
    final laterY = tester.getTopLeft(find.text('Conta do dia 20')).dy;
    expect(earlierY, lessThan(laterY));
  });

  testWidgets('opens debts menu and creates a debt', (tester) async {
    final debtRepository = MemoryDebtRepository();
    await tester.pumpWidget(
      ContaApp(home: _testDashboard(debtRepository: debtRepository)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Contas'), findsOneWidget);
    expect(find.text('Dívidas'), findsOneWidget);

    await tester.tap(find.text('Dívidas'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma dívida cadastrada.'), findsOneWidget);

    await tester.tap(find.text('Nova dívida'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.bySemanticsLabel('Nome da dívida'),
      'Empréstimo',
    );
    await tester.enterText(find.bySemanticsLabel('Valor da dívida'), '1500,00');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Empréstimo'), findsOneWidget);
    expect(find.textContaining('1.500,00'), findsWidgets);
    expect(find.text('Dívida adicionada'), findsOneWidget);
    expect(await debtRepository.watchDebts().first, hasLength(1));
  });
}

const _testMembers = [
  FamilyMember(userId: 'user-owner', email: 'teste@example.com', role: 'owner'),
  FamilyMember(
    userId: 'user-member',
    email: 'familiar@example.com',
    role: 'member',
  ),
];

HomePage _testHome({BillRepository? repository}) {
  return HomePage(
    repository: repository ?? MemoryBillRepository(),
    familyId: 'family-test',
    familyName: 'Família Teste',
    currentUserId: 'user-owner',
    userEmail: 'teste@example.com',
    membersStream: Stream.value(_testMembers),
    onSignOut: () async {},
  );
}

FamilyDashboardPage _testDashboard({DebtRepository? debtRepository}) {
  return FamilyDashboardPage(
    billRepository: MemoryBillRepository(),
    debtRepository: debtRepository ?? MemoryDebtRepository(),
    familyId: 'family-test',
    familyName: 'Família Teste',
    currentUserId: 'user-owner',
    userEmail: 'teste@example.com',
    membersStream: Stream.value(_testMembers),
    onSignOut: () async {},
  );
}
