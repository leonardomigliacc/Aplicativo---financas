import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ContaApp());
}

class ContaApp extends StatelessWidget {
  const ContaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Controle de contas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class Bill {
  Bill({
    required this.id,
    required this.title,
    required this.amount,
    required this.dueDate,
    this.category = 'Casa',
    this.note = '',
    this.paid = false,
  });

  final String id;
  final String title;
  final double amount;
  final DateTime dueDate;
  final String category;
  final String note;
  final bool paid;

  Bill copyWith({
    String? id,
    String? title,
    double? amount,
    DateTime? dueDate,
    String? category,
    String? note,
    bool? paid,
  }) {
    return Bill(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      category: category ?? this.category,
      note: note ?? this.note,
      paid: paid ?? this.paid,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'amount': amount,
    'dueDate': dueDate.toIso8601String(),
    'category': category,
    'note': note,
    'paid': paid,
  };

  factory Bill.fromJson(Map<String, dynamic> json) {
    return Bill(
      id: json['id'] as String,
      title: json['title'] as String,
      amount: (json['amount'] as num).toDouble(),
      dueDate: DateTime.parse(json['dueDate'] as String),
      category: json['category'] as String? ?? 'Casa',
      note: json['note'] as String? ?? '',
      paid: json['paid'] as bool? ?? false,
    );
  }

  String getStatusLabel(DateTime referenceDate) {
    final date = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);

    if (paid) {
      return 'Paga';
    }
    if (due.isBefore(date)) {
      return 'Vencida';
    }
    if (due.difference(date).inDays <= 7) {
      return 'Próxima';
    }
    return 'Em aberto';
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Bill> _bills = [];
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );
  bool _isLoading = true;
  String _filter = 'Todas';
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  Bill? _editingBill;

  @override
  void initState() {
    super.initState();
    _loadBills();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _categoryController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadBills() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('bills');
      final loadedBills = <Bill>[];

      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is! List<dynamic>) {
          throw const FormatException('Formato de armazenamento inválido.');
        }
        loadedBills.addAll(
          decoded.map(
            (item) => Bill.fromJson(Map<String, dynamic>.from(item as Map)),
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _bills
          ..clear()
          ..addAll(loadedBills);
        _isLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showMessage(
            'Não foi possível carregar os dados salvos. Seu cadastro não foi alterado.',
          );
        }
      });
    }
  }

  Future<bool> _saveBills() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_bills.map((bill) => bill.toJson()).toList());
      final saved = await prefs.setString('bills', payload);
      if (!saved) {
        throw StateError('A gravação foi recusada.');
      }
      return true;
    } on Object {
      if (mounted) {
        _showMessage('Não foi possível salvar a alteração. Tente novamente.');
      }
      return false;
    }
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
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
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
                            return amount == null ||
                                    !amount.isFinite ||
                                    amount <= 0
                                ? 'Informe um valor maior que zero.'
                                : null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _categoryController,
                          decoration: const InputDecoration(
                            labelText: 'Categoria',
                          ),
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
                                style: Theme.of(context).textTheme.bodyMedium,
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
                FilledButton(
                  onPressed: _submitBill,
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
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

    final title = _titleController.text.trim();
    final amount = _parseAmount(_amountController.text)!;
    final wasEditing = _editingBill != null;
    final previousBills = List<Bill>.of(_bills);

    final bill =
        (_editingBill ??
                Bill(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  title: title,
                  amount: amount,
                  dueDate: _selectedDate,
                  category: _categoryController.text.trim().isEmpty
                      ? 'Casa'
                      : _categoryController.text.trim(),
                  note: _noteController.text.trim(),
                ))
            .copyWith(
              title: title,
              amount: amount,
              dueDate: _selectedDate,
              category: _categoryController.text.trim().isEmpty
                  ? 'Casa'
                  : _categoryController.text.trim(),
              note: _noteController.text.trim(),
            );

    setState(() {
      if (_editingBill != null) {
        final index = _bills.indexWhere((item) => item.id == _editingBill!.id);
        if (index >= 0) {
          _bills[index] = bill;
        }
      } else {
        _bills.add(bill);
      }
    });

    final saved = await _saveBills();
    if (!mounted) return;
    if (!saved) {
      setState(() {
        _bills
          ..clear()
          ..addAll(previousBills);
      });
      return;
    }
    Navigator.pop(context);
    _showMessage(wasEditing ? 'Conta atualizada' : 'Conta adicionada');
  }

  Future<void> _togglePaid(Bill bill) async {
    final updated = bill.copyWith(paid: !bill.paid);
    final index = _bills.indexWhere((item) => item.id == bill.id);
    if (index < 0) return;
    setState(() {
      _bills[index] = updated;
    });
    if (!await _saveBills() && mounted) {
      setState(() => _bills[index] = bill);
    }
  }

  Future<void> _deleteBill(Bill bill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir conta?'),
        content: Text('A conta “${bill.title}” será removida.'),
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

    final index = _bills.indexWhere((item) => item.id == bill.id);
    if (index < 0) return;
    setState(() {
      _bills.removeAt(index);
    });
    if (!await _saveBills()) {
      if (mounted) setState(() => _bills.insert(index, bill));
      return;
    }
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Conta excluída'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            final restoreIndex = index > _bills.length ? _bills.length : index;
            setState(() => _bills.insert(restoreIndex, bill));
            if (!await _saveBills() && mounted) {
              setState(() => _bills.removeWhere((item) => item.id == bill.id));
            }
          },
        ),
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
      if (_filter == 'Pendentes') {
        return !bill.paid;
      }
      if (_filter == 'Vencidas') {
        return status == 'Vencida';
      }
      if (_filter == 'Pagas') {
        return bill.paid;
      }
      if (_filter == 'Próximas') {
        return status == 'Próxima';
      }
      return true;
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
      final diff = bill.dueDate.difference(baseDate).inDays;
      return diff >= 0 && diff <= 7;
    }).toList()..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final filteredBills = _filteredBills;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Controle de contas'),
        actions: [
          IconButton(
            onPressed: () => _openBillForm(),
            icon: const Icon(Icons.add_circle_outline),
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
                                child: _summaryTile(
                                  'Pendentes',
                                  pending.toString(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _summaryTile(
                                  'Vencidas',
                                  overdue.toString(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _summaryTile(
                                  'Lembretes',
                                  reminders.length.toString(),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    children:
                        [
                          'Todas',
                          'Pendentes',
                          'Vencidas',
                          'Pagas',
                          'Próximas',
                        ].map((filter) {
                          return ChoiceChip(
                            label: Text(filter),
                            selected: _filter == filter,
                            onSelected: (_) {
                              setState(() {
                                _filter = filter;
                              });
                            },
                          );
                        }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
                if (reminders.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
                          itemBuilder: (context, index) {
                            final bill = filteredBills[index];
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(14),
                                leading: CircleAvatar(
                                  backgroundColor: bill.paid
                                      ? Colors.green.shade100
                                      : Colors.orange.shade100,
                                  child: Icon(
                                    bill.paid
                                        ? Icons.check_circle
                                        : Icons.receipt_long,
                                    color: bill.paid
                                        ? Colors.green.shade700
                                        : Colors.orange.shade700,
                                  ),
                                ),
                                title: Text(bill.title),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_currencyFormat.format(bill.amount)} • ${bill.category}',
                                    ),
                                    Text(
                                      'Vence em ${DateFormat('dd/MM/yyyy').format(bill.dueDate)} • ${bill.getStatusLabel(baseDate)}',
                                    ),
                                    if (bill.note.isNotEmpty) Text(bill.note),
                                  ],
                                ),
                                trailing: SizedBox(
                                  width: 96,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: bill.paid
                                            ? 'Marcar como pendente'
                                            : 'Marcar como paga',
                                        onPressed: () => _togglePaid(bill),
                                        icon: Icon(
                                          bill.paid ? Icons.undo : Icons.check,
                                        ),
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
                          },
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

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              'Nenhuma conta cadastrada ainda.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Adicione contas da casa e acompanhe tudo em um só lugar.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyFilterState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Nenhuma conta encontrada no filtro “$_filter”.',
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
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
