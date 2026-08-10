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
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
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
    final date = DateTime(referenceDate.year, referenceDate.month, referenceDate.day);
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
  bool _isLoading = false;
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
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('bills');

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (raw != null) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _bills
          ..clear()
          ..addAll(decoded.map((item) => Bill.fromJson(item as Map<String, dynamic>)));
      }
    });
  }

  Future<void> _saveBills() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode(_bills.map((bill) => bill.toJson()).toList());
    await prefs.setString('bills', payload);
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
        return AlertDialog(
          title: Text(bill == null ? 'Nova conta' : 'Editar conta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Nome da conta'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Valor'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _categoryController,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Observação'),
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
                          firstDate: DateTime.now().subtract(const Duration(days: 365)),
                          lastDate: DateTime.now().add(const Duration(days: 3650)),
                        );
                        if (picked != null) {
                          setState(() {
                            _selectedDate = picked;
                          });
                        }
                      },
                      child: const Text('Escolher'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            FilledButton(onPressed: _submitBill, child: const Text('Salvar')),
          ],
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
    final title = _titleController.text.trim();
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));

    if (title.isEmpty || amount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha o nome e o valor da conta.')),
      );
      return;
    }

    final bill = (_editingBill ?? Bill(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      amount: amount,
      dueDate: _selectedDate,
      category: _categoryController.text.trim().isEmpty ? 'Casa' : _categoryController.text.trim(),
      note: _noteController.text.trim(),
    )).copyWith(
      title: title,
      amount: amount,
      dueDate: _selectedDate,
      category: _categoryController.text.trim().isEmpty ? 'Casa' : _categoryController.text.trim(),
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

    await _saveBills();
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_editingBill == null ? 'Conta adicionada' : 'Conta atualizada')),
    );
  }

  Future<void> _togglePaid(Bill bill) async {
    final updated = bill.copyWith(paid: !bill.paid);
    setState(() {
      final index = _bills.indexWhere((item) => item.id == bill.id);
      if (index >= 0) {
        _bills[index] = updated;
      }
    });
    await _saveBills();
  }

  Future<void> _deleteBill(Bill bill) async {
    setState(() {
      _bills.removeWhere((item) => item.id == bill.id);
    });
    await _saveBills();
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
      return true;
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final baseDate = DateTime(now.year, now.month, now.day);
    final pending = _bills.where((bill) => !bill.paid).length;
    final overdue = _bills.where((bill) => !bill.paid && bill.getStatusLabel(baseDate) == 'Vencida').length;
    final reminders = _bills.where((bill) {
      if (bill.paid) return false;
      final diff = bill.dueDate.difference(baseDate).inDays;
      return diff >= 0 && diff <= 7;
    }).toList();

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
                            'Resumo da semana',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _summaryTile('Pendentes', pending.toString())),
                              const SizedBox(width: 12),
                              Expanded(child: _summaryTile('Vencidas', overdue.toString())),
                              const SizedBox(width: 12),
                              Expanded(child: _summaryTile('Lembretes', reminders.length.toString())),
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
                    children: ['Todas', 'Pendentes', 'Vencidas'].map((filter) {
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
                            ...reminders.map((bill) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  const Icon(Icons.notifications_active, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text('${bill.title} vence em ${DateFormat('dd/MM').format(bill.dueDate)}'),
                                  ),
                                ],
                              ),
                            )),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: _bills.isEmpty
                      ? _emptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredBills.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final bill = _filteredBills[index];
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(14),
                                leading: CircleAvatar(
                                  backgroundColor: bill.paid ? Colors.green.shade100 : Colors.orange.shade100,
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
                                    Text('R\$ ${bill.amount.toStringAsFixed(2)} • ${bill.category}'),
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
                                        tooltip: bill.paid ? 'Marcar como pendente' : 'Marcar como paga',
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
