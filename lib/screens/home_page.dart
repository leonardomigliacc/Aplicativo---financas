import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/bill.dart';
import '../repositories/bill_repository.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.repository,
    required this.familyId,
    required this.familyName,
    required this.userEmail,
    required this.onSignOut,
    super.key,
  });

  final BillRepository repository;
  final String familyId;
  final String familyName;
  final String userEmail;
  final Future<void> Function() onSignOut;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Bill> _bills = [];
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _categoryController = TextEditingController();
  final _noteController = TextEditingController();
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  StreamSubscription<List<Bill>>? _subscription;
  bool _isLoading = true;
  String _filter = 'Todas';
  DateTime _selectedDate = DateTime.now();
  Bill? _editingBill;

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.watchBills().listen(
      (bills) {
        if (!mounted) return;
        setState(() {
          _bills
            ..clear()
            ..addAll(bills);
          _isLoading = false;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showMessage('Não foi possível sincronizar as contas.');
      },
    );
    _migrateLocalBills();
  }

  Future<void> _migrateLocalBills() async {
    try {
      final count = await widget.repository.migrateLocalBills();
      if (mounted && count > 0) {
        _showMessage('$count conta(s) local(is) enviada(s) para a família.');
      }
    } on Object {
      if (mounted) {
        _showMessage(
          'Não foi possível migrar o backup local. Ele continua preservado.',
        );
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _titleController.dispose();
    _amountController.dispose();
    _categoryController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _openBillForm([Bill? bill]) async {
    _editingBill = bill;
    _titleController.text = bill?.title ?? '';
    _amountController.text = bill == null ? '' : bill.amount.toStringAsFixed(2);
    _categoryController.text = bill?.category ?? 'Casa';
    _noteController.text = bill?.note ?? '';
    _selectedDate = bill?.dueDate ?? DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(bill == null ? 'Nova conta' : 'Editar conta'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      autofocus: bill == null,
                      decoration: const InputDecoration(
                        labelText: 'Nome da conta',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Informe o nome da conta.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Valor',
                        prefixText: 'R\$ ',
                      ),
                      validator: (value) {
                        final amount = _parseAmount(value ?? '');
                        return amount == null || !amount.isFinite || amount <= 0
                            ? 'Informe um valor maior que zero.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _categoryController,
                      decoration: const InputDecoration(labelText: 'Categoria'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Observação',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Vence em ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime.now().subtract(
                                const Duration(days: 3650),
                              ),
                              lastDate: DateTime.now().add(
                                const Duration(days: 3650),
                              ),
                            );
                            if (picked != null) {
                              setDialogState(() => _selectedDate = picked);
                            }
                          },
                          child: const Text('Escolher'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: _submitBill, child: const Text('Salvar')),
          ],
        ),
      ),
    );

    _editingBill = null;
    _titleController.clear();
    _amountController.clear();
    _categoryController.clear();
    _noteController.clear();
    _selectedDate = DateTime.now();
  }

  Future<void> _submitBill() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final wasEditing = _editingBill != null;
    final bill =
        (_editingBill ??
                Bill(
                  id: widget.repository.newId(),
                  title: _titleController.text.trim(),
                  amount: _parseAmount(_amountController.text)!,
                  dueDate: _selectedDate,
                ))
            .copyWith(
              title: _titleController.text.trim(),
              amount: _parseAmount(_amountController.text)!,
              dueDate: _selectedDate,
              category: _categoryController.text.trim().isEmpty
                  ? 'Casa'
                  : _categoryController.text.trim(),
              note: _noteController.text.trim(),
            );

    try {
      await widget.repository.save(bill);
      if (!mounted) return;
      Navigator.pop(context);
      _showMessage(wasEditing ? 'Conta atualizada' : 'Conta adicionada');
    } on Object {
      if (mounted) _showMessage('Não foi possível salvar a conta.');
    }
  }

  Future<void> _togglePaid(Bill bill) async {
    try {
      await widget.repository.save(bill.copyWith(paid: !bill.paid));
    } on Object {
      if (mounted) _showMessage('Não foi possível alterar o pagamento.');
    }
  }

  Future<void> _deleteBill(Bill bill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir conta?'),
        content: Text(
          'A conta “${bill.title}” será removida para toda a família.',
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
      await widget.repository.delete(bill.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Conta excluída'),
            action: SnackBarAction(
              label: 'Desfazer',
              onPressed: () => widget.repository.save(bill),
            ),
          ),
        );
    } on Object {
      if (mounted) _showMessage('Não foi possível excluir a conta.');
    }
  }

  Future<void> _showFamilyInfo() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(widget.familyName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Conectado como ${widget.userEmail}'),
            const SizedBox(height: 16),
            const Text('Código para convidar familiares:'),
            const SizedBox(height: 8),
            SelectableText(
              widget.familyId,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: widget.familyId));
              if (context.mounted) Navigator.pop(context);
              if (mounted) _showMessage('Código da família copiado.');
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copiar código'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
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

  List<Bill> get _filteredBills {
    final now = DateTime.now();
    final baseDate = DateTime(now.year, now.month, now.day);
    return _bills.where((bill) {
      final status = bill.getStatusLabel(baseDate);
      return switch (_filter) {
        'Pendentes' => !bill.paid,
        'Vencidas' => status == 'Vencida',
        'Pagas' => bill.paid,
        'Próximas' => status == 'Próxima',
        _ => true,
      };
    }).toList()..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final baseDate = DateTime(now.year, now.month, now.day);
    final pending = _bills.where((bill) => !bill.paid).length;
    final overdue = _bills
        .where(
          (bill) => !bill.paid && bill.getStatusLabel(baseDate) == 'Vencida',
        )
        .length;
    final reminders = _bills.where((bill) {
      if (bill.paid) return false;
      final due = DateTime(
        bill.dueDate.year,
        bill.dueDate.month,
        bill.dueDate.day,
      );
      final diff = due.difference(baseDate).inDays;
      return diff >= 0 && diff <= 7;
    }).toList()..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final filteredBills = _filteredBills;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.familyName),
        actions: [
          IconButton(
            tooltip: 'Convidar família',
            onPressed: _showFamilyInfo,
            icon: const Icon(Icons.group_outlined),
          ),
          IconButton(
            tooltip: 'Sair',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Visão geral',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _summaryTile('Pendentes', '$pending'),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _summaryTile('Vencidas', '$overdue'),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _summaryTile(
                                  'Lembretes',
                                  '${reminders.length}',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children:
                        ['Todas', 'Pendentes', 'Vencidas', 'Pagas', 'Próximas']
                            .map(
                              (filter) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(filter),
                                  selected: _filter == filter,
                                  onSelected: (_) =>
                                      setState(() => _filter = filter),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ),
                if (reminders.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Card(
                      color: Colors.amber.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Lembretes para esta semana',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 8),
                            ...reminders.map(
                              (bill) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.notifications_active,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${bill.title} vence em ${DateFormat('dd/MM').format(bill.dueDate)}',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: _bills.isEmpty
                      ? _emptyState()
                      : filteredBills.isEmpty
                      ? _emptyFilterState()
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filteredBills.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _billCard(filteredBills[index], baseDate),
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openBillForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nova conta'),
      ),
    );
  }

  Widget _billCard(Bill bill, DateTime baseDate) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: bill.paid
              ? Colors.green.shade100
              : Colors.orange.shade100,
          child: Icon(
            bill.paid ? Icons.check_circle : Icons.receipt_long,
            color: bill.paid ? Colors.green.shade700 : Colors.orange.shade700,
          ),
        ),
        title: Text(bill.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('${_currencyFormat.format(bill.amount)} • ${bill.category}'),
            Text(
              'Vence em ${DateFormat('dd/MM/yyyy').format(bill.dueDate)} • ${bill.getStatusLabel(baseDate)}',
            ),
            if (bill.note.isNotEmpty) Text(bill.note),
          ],
        ),
        trailing: SizedBox(
          width: 96,
          child: Row(
            children: [
              IconButton(
                tooltip: bill.paid
                    ? 'Marcar como pendente'
                    : 'Marcar como paga',
                onPressed: () => _togglePaid(bill),
                icon: Icon(bill.paid ? Icons.undo : Icons.check),
              ),
              IconButton(
                tooltip: 'Excluir',
                onPressed: () => _deleteBill(bill),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        onTap: () => _openBillForm(bill),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_done, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              'Nenhuma conta cadastrada ainda.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Adicione uma conta e ela aparecerá para toda a família.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyFilterState() {
    return Center(
      child: Text(
        'Nenhuma conta encontrada no filtro “$_filter”.',
        style: Theme.of(context).textTheme.titleMedium,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _summaryTile(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.teal.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    );
  }
}
