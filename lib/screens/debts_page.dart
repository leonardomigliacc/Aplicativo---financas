import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/debt.dart';
import '../repositories/debt_repository.dart';

class DebtsPage extends StatefulWidget {
  const DebtsPage({
    required this.repository,
    required this.familyName,
    required this.onSignOut,
    super.key,
  });

  final DebtRepository repository;
  final String familyName;
  final Future<void> Function() onSignOut;

  @override
  State<DebtsPage> createState() => _DebtsPageState();
}

class _DebtsPageState extends State<DebtsPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  StreamSubscription<List<Debt>>? _subscription;
  List<Debt> _debts = [];
  bool _isLoading = true;
  Debt? _editingDebt;

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.watchDebts().listen(
      (debts) {
        if (!mounted) return;
        setState(() {
          _debts = debts;
          _isLoading = false;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showMessage('Não foi possível sincronizar as dívidas.');
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _openDebtForm([Debt? debt]) async {
    _editingDebt = debt;
    _titleController.text = debt?.title ?? '';
    _amountController.text = debt == null ? '' : debt.amount.toStringAsFixed(2);

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(debt == null ? 'Nova dívida' : 'Editar dívida'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _titleController,
                  autofocus: debt == null,
                  decoration: const InputDecoration(
                    labelText: 'Nome da dívida',
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Informe o nome da dívida.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Valor da dívida',
                    prefixText: 'R\$ ',
                  ),
                  validator: (value) {
                    final amount = _parseAmount(value ?? '');
                    return amount == null || !amount.isFinite || amount <= 0
                        ? 'Informe um valor maior que zero.'
                        : null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(onPressed: _submitDebt, child: const Text('Salvar')),
        ],
      ),
    );

    _editingDebt = null;
    _titleController.clear();
    _amountController.clear();
  }

  Future<void> _submitDebt() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final wasEditing = _editingDebt != null;
    final debt =
        (_editingDebt ??
                Debt(
                  id: widget.repository.newId(),
                  title: _titleController.text.trim(),
                  amount: _parseAmount(_amountController.text)!,
                ))
            .copyWith(
              title: _titleController.text.trim(),
              amount: _parseAmount(_amountController.text)!,
            );

    try {
      await widget.repository.save(debt);
      if (!mounted) return;
      Navigator.pop(context);
      _showMessage(wasEditing ? 'Dívida atualizada' : 'Dívida adicionada');
    } on Object {
      if (mounted) _showMessage('Não foi possível salvar a dívida.');
    }
  }

  Future<void> _deleteDebt(Debt debt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir dívida?'),
        content: Text(
          'A dívida “${debt.title}” será removida para toda a família.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.repository.delete(debt.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Dívida excluída'),
            action: SnackBarAction(
              label: 'Desfazer',
              onPressed: () => widget.repository.save(debt),
            ),
          ),
        );
    } on Object {
      if (mounted) _showMessage('Não foi possível excluir a dívida.');
    }
  }

  double? _parseAmount(String value) {
    final normalized = value.trim().replaceAll(RegExp(r'\s'), '');
    if (normalized.contains(',') && normalized.contains('.')) {
      return double.tryParse(
        normalized.replaceAll('.', '').replaceAll(',', '.'),
      );
    }
    return double.tryParse(normalized.replaceAll(',', '.'));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final total = _debts.fold<double>(0, (sum, debt) => sum + debt.amount);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dívidas'),
            Text(
              widget.familyName,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sair',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.red.shade50,
                          child: Icon(
                            Icons.account_balance_outlined,
                            color: Colors.red.shade700,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total das dívidas',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _currencyFormat.format(total),
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Lista de dívidas',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (_debts.isEmpty) _emptyState() else ..._debts.map(_debtCard),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDebtForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nova dívida'),
      ),
    );
  }

  Widget _debtCard(Debt debt) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: Colors.red.shade50,
          child: Icon(Icons.receipt_long_outlined, color: Colors.red.shade700),
        ),
        title: Text(debt.title),
        subtitle: const Text('Dívida familiar'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _currencyFormat.format(debt.amount),
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            IconButton(
              tooltip: 'Excluir dívida',
              onPressed: () => _deleteDebt(debt),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        onTap: () => _openDebtForm(debt),
      ),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 56,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          Text(
            'Nenhuma dívida cadastrada.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          const Text('Toque em “Nova dívida” para começar.'),
        ],
      ),
    );
  }
}
