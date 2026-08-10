import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/bill.dart';
import '../repositories/bill_repository.dart';
import '../repositories/family_repository.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.repository,
    required this.familyId,
    required this.familyName,
    required this.currentUserId,
    required this.userEmail,
    required this.membersStream,
    required this.onSignOut,
    super.key,
  });

  final BillRepository repository;
  final String familyId;
  final String familyName;
  final String currentUserId;
  final String userEmail;
  final Stream<List<FamilyMember>> membersStream;
  final Future<void> Function() onSignOut;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _defaultCategories = [
    'Casa',
    'Água',
    'Energia',
    'Internet',
    'Alimentação',
    'Transporte',
    'Saúde',
    'Educação',
    'Lazer',
    'Assinaturas',
    'Outros',
  ];

  final List<Bill> _bills = [];
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  StreamSubscription<List<Bill>>? _subscription;
  bool _isLoading = true;
  String _filter = 'Todas';
  String _selectedCategoryFilter = 'Todas';
  String _selectedFormCategory = 'Casa';
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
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
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _openBillForm([Bill? bill]) async {
    _editingBill = bill;
    _titleController.text = bill?.title ?? '';
    _amountController.text = bill == null ? '' : bill.amount.toStringAsFixed(2);
    _selectedFormCategory = bill?.category ?? 'Casa';
    _noteController.text = bill?.note ?? '';
    _selectedDate = bill?.dueDate ?? DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(bill == null ? 'Nova conta' : 'Editar conta'),
          content: SizedBox(
            width: 420,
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
                    validator: (value) => value == null || value.trim().isEmpty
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
                  DropdownButtonFormField<String>(
                    initialValue: _selectedFormCategory,
                    decoration: const InputDecoration(labelText: 'Categoria'),
                    items: _availableCategories
                        .map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => _selectedFormCategory = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Observação'),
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
    _noteController.clear();
    _selectedFormCategory = 'Casa';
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
              category: _selectedFormCategory,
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
        scrollable: true,
        title: Text(widget.familyName),
        content: SizedBox(
          width: 420,
          child: StreamBuilder<List<FamilyMember>>(
            stream: widget.membersStream,
            builder: (context, snapshot) {
              final members = snapshot.data ?? const <FamilyMember>[];
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Conectado como ${widget.userEmail}'),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(Icons.groups_outlined),
                      const SizedBox(width: 8),
                      Text(
                        snapshot.hasData
                            ? 'Membros (${members.length})'
                            : 'Membros',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (snapshot.hasError)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('Não foi possível carregar os membros.'),
                    )
                  else if (!snapshot.hasData)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    SizedBox(
                      height: (members.length * 68).clamp(68, 272).toDouble(),
                      child: ListView.separated(
                        itemCount: members.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final member = members[index];
                          return _memberTile(member);
                        },
                      ),
                    ),
                  const Divider(height: 28),
                  const Text('Código para convidar familiares:'),
                  const SizedBox(height: 8),
                  SelectableText(
                    widget.familyId,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              );
            },
          ),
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

  Widget _memberTile(FamilyMember member) {
    final isCurrentUser = member.userId == widget.currentUserId;
    final role = member.isOwner ? 'Administrador' : 'Membro';
    final joined = member.joinedAt == null
        ? null
        : 'Desde ${DateFormat('dd/MM/yyyy').format(member.joinedAt!)}';
    final details = [role, if (isCurrentUser) 'Você', ?joined].join(' • ');
    final initial = member.email.trim().isEmpty
        ? '?'
        : member.email.trim()[0].toUpperCase();

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        child: member.isOwner
            ? const Icon(Icons.workspace_premium_outlined)
            : Text(initial),
      ),
      title: Text(member.email, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(details),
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

  List<String> get _availableCategories {
    final categories = <String>{..._defaultCategories};
    for (final bill in _bills) {
      if (bill.category.trim().isNotEmpty) categories.add(bill.category.trim());
    }
    final ordered = <String>[];
    for (final category in _defaultCategories) {
      if (categories.remove(category)) ordered.add(category);
    }
    ordered.addAll(categories.toList()..sort());
    return ordered;
  }

  bool _isInSelectedMonth(Bill bill) =>
      bill.dueDate.year == _selectedMonth.year &&
      bill.dueDate.month == _selectedMonth.month;

  List<Bill> get _monthlyBills => _bills.where(_isInSelectedMonth).toList();

  List<Bill> get _filteredBills {
    final now = DateTime.now();
    final baseDate = DateTime(now.year, now.month, now.day);
    return _monthlyBills.where((bill) {
      final status = bill.getStatusLabel(baseDate);
      final matchesStatus = switch (_filter) {
        'Pendentes' => !bill.paid,
        'Vencidas' => status == 'Vencida',
        'Pagas' => bill.paid,
        'Próximas' => status == 'Próxima',
        _ => true,
      };
      final matchesCategory =
          _selectedCategoryFilter == 'Todas' ||
          bill.category == _selectedCategoryFilter;
      return matchesStatus && matchesCategory;
    }).toList()..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  void _changeMonth(int offset) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + offset,
      );
      _selectedCategoryFilter = 'Todas';
    });
  }

  String get _monthLabel {
    const months = [
      'janeiro',
      'fevereiro',
      'março',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ];
    return '${months[_selectedMonth.month - 1]} de ${_selectedMonth.year}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final baseDate = DateTime(now.year, now.month, now.day);
    final monthlyBills = _monthlyBills;
    final totalPaid = monthlyBills
        .where((bill) => bill.paid)
        .fold<double>(0, (total, bill) => total + bill.amount);
    final totalPending = monthlyBills
        .where((bill) => !bill.paid)
        .fold<double>(0, (total, bill) => total + bill.amount);
    final totalMonth = totalPaid + totalPending;
    final categoryTotals = <String, double>{};
    for (final bill in monthlyBills) {
      categoryTotals.update(
        bill.category,
        (value) => value + bill.amount,
        ifAbsent: () => bill.amount,
      );
    }
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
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
            tooltip: 'Membros e convite',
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
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _monthSelector(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Resumo do mês',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth < 620
                                  ? (constraints.maxWidth - 8) / 2
                                  : (constraints.maxWidth - 16) / 3;
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _financialSummaryTile(
                                    width: width,
                                    title: 'A pagar',
                                    value: totalPending,
                                    icon: Icons.schedule,
                                    color: Colors.orange,
                                  ),
                                  _financialSummaryTile(
                                    width: width,
                                    title: 'Pago',
                                    value: totalPaid,
                                    icon: Icons.check_circle_outline,
                                    color: Colors.green,
                                  ),
                                  _financialSummaryTile(
                                    width: width,
                                    title: 'Total do mês',
                                    value: totalMonth,
                                    icon: Icons.account_balance_wallet_outlined,
                                    color: Colors.teal,
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _categorySummaryCard(sortedCategories, totalMonth),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(
                    'Contas de $_monthLabel',
                    style: Theme.of(context).textTheme.titleMedium,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryFilter,
                    decoration: const InputDecoration(
                      labelText: 'Filtrar por categoria',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: ['Todas', ..._availableCategories]
                        .map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(
                      () => _selectedCategoryFilter = value ?? 'Todas',
                    ),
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
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _bills.isEmpty
                      ? SizedBox(height: 220, child: _emptyState())
                      : filteredBills.isEmpty
                      ? SizedBox(height: 160, child: _emptyFilterState())
                      : Column(
                          children: filteredBills
                              .map(
                                (bill) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _billCard(bill, baseDate),
                                ),
                              )
                              .toList(),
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

  Widget _monthSelector() {
    final now = DateTime.now();
    final isCurrentMonth =
        now.year == _selectedMonth.year && now.month == _selectedMonth.month;
    return Row(
      children: [
        IconButton(
          tooltip: 'Mês anterior',
          onPressed: () => _changeMonth(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            _monthLabel,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (!isCurrentMonth)
          TextButton(
            onPressed: () => setState(() {
              _selectedMonth = DateTime(now.year, now.month);
              _selectedCategoryFilter = 'Todas';
            }),
            child: const Text('Hoje'),
          ),
        IconButton(
          tooltip: 'Próximo mês',
          onPressed: () => _changeMonth(1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _financialSummaryTile({
    required double width,
    required String title,
    required double value,
    required IconData icon,
    required MaterialColor color,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color.shade700),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _currencyFormat.format(value),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ],
      ),
    );
  }

  Widget _categorySummaryCard(
    List<MapEntry<String, double>> categories,
    double totalMonth,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.donut_large),
                const SizedBox(width: 8),
                Text(
                  'Gastos por categoria',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Valores das contas com vencimento em $_monthLabel.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (categories.isEmpty)
              const Text('Nenhum gasto cadastrado neste mês.')
            else
              ...categories.map((entry) {
                final color = _categoryColor(entry.key);
                final percentage = totalMonth == 0
                    ? 0.0
                    : entry.value / totalMonth;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () =>
                      setState(() => _selectedCategoryFilter = entry.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: color.withValues(alpha: 0.14),
                          child: Icon(
                            _categoryIcon(entry.key),
                            size: 19,
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text(entry.key)),
                                  Text(_currencyFormat.format(entry.value)),
                                ],
                              ),
                              const SizedBox(height: 5),
                              LinearProgressIndicator(
                                value: percentage,
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(6),
                                color: color,
                                backgroundColor: color.withValues(alpha: 0.12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Color _categoryColor(String category) {
    return switch (category) {
      'Casa' => Colors.teal,
      'Água' => Colors.blue,
      'Energia' => Colors.amber.shade800,
      'Internet' => Colors.indigo,
      'Alimentação' => Colors.orange,
      'Transporte' => Colors.cyan.shade700,
      'Saúde' => Colors.red,
      'Educação' => Colors.deepPurple,
      'Lazer' => Colors.pink,
      'Assinaturas' => Colors.blueGrey,
      _ => Colors.grey.shade700,
    };
  }

  IconData _categoryIcon(String category) {
    return switch (category) {
      'Casa' => Icons.home_outlined,
      'Água' => Icons.water_drop_outlined,
      'Energia' => Icons.bolt_outlined,
      'Internet' => Icons.wifi,
      'Alimentação' => Icons.restaurant_outlined,
      'Transporte' => Icons.directions_car_outlined,
      'Saúde' => Icons.health_and_safety_outlined,
      'Educação' => Icons.school_outlined,
      'Lazer' => Icons.sports_esports_outlined,
      'Assinaturas' => Icons.subscriptions_outlined,
      _ => Icons.category_outlined,
    };
  }
}
