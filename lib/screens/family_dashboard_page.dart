import 'package:flutter/material.dart';

import '../repositories/bill_repository.dart';
import '../repositories/debt_repository.dart';
import '../repositories/family_repository.dart';
import 'debts_page.dart';
import 'home_page.dart';

class FamilyDashboardPage extends StatefulWidget {
  const FamilyDashboardPage({
    required this.billRepository,
    required this.debtRepository,
    required this.familyId,
    required this.familyName,
    required this.currentUserId,
    required this.userEmail,
    required this.membersStream,
    required this.onSignOut,
    super.key,
  });

  final BillRepository billRepository;
  final DebtRepository debtRepository;
  final String familyId;
  final String familyName;
  final String currentUserId;
  final String userEmail;
  final Stream<List<FamilyMember>> membersStream;
  final Future<void> Function() onSignOut;

  @override
  State<FamilyDashboardPage> createState() => _FamilyDashboardPageState();
}

class _FamilyDashboardPageState extends State<FamilyDashboardPage> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomePage(
            repository: widget.billRepository,
            familyId: widget.familyId,
            familyName: widget.familyName,
            currentUserId: widget.currentUserId,
            userEmail: widget.userEmail,
            membersStream: widget.membersStream,
            onSignOut: widget.onSignOut,
          ),
          DebtsPage(
            repository: widget.debtRepository,
            familyName: widget.familyName,
            onSignOut: widget.onSignOut,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Contas',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_outlined),
            selectedIcon: Icon(Icons.account_balance),
            label: 'Dívidas',
          ),
        ],
      ),
    );
  }
}
