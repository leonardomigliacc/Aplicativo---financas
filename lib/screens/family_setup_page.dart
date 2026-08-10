import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../repositories/family_repository.dart';

class FamilySetupPage extends StatefulWidget {
  const FamilySetupPage({
    required this.user,
    required this.repository,
    super.key,
  });

  final User user;
  final FamilyRepository repository;

  @override
  State<FamilySetupPage> createState() => _FamilySetupPageState();
}

class _FamilySetupPageState extends State<FamilySetupPage> {
  final _familyNameController = TextEditingController();
  final _familyCodeController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _familyNameController.dispose();
    _familyCodeController.dispose();
    super.dispose();
  }

  Future<void> _createFamily() async {
    final name = _familyNameController.text.trim();
    if (name.isEmpty) {
      _showMessage('Informe um nome para a família.');
      return;
    }
    await _run(() => widget.repository.createFamily(widget.user, name));
  }

  Future<void> _joinFamily() async {
    final code = _familyCodeController.text.trim();
    if (code.isEmpty) {
      _showMessage('Informe o código compartilhado pela família.');
      return;
    }
    await _run(() => widget.repository.joinFamily(widget.user, code));
  }

  Future<void> _run(Future<Object?> Function() action) async {
    setState(() => _isLoading = true);
    try {
      await action();
    } on Object {
      if (mounted) {
        _showMessage(
          'Não foi possível concluir. Confira o código e sua conexão.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Configurar família'),
          actions: [
            IconButton(
              tooltip: 'Sair',
              onPressed: _isLoading
                  ? null
                  : () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Criar família'),
              Tab(text: 'Entrar com código'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _SetupCard(
              icon: Icons.group_add_outlined,
              title: 'Comece uma nova família',
              description:
                  'Você receberá um código para convidar outras pessoas.',
              controller: _familyNameController,
              label: 'Nome da família',
              hint: 'Ex.: Família Migliacci',
              buttonLabel: 'Criar família',
              isLoading: _isLoading,
              onPressed: _createFamily,
            ),
            _SetupCard(
              icon: Icons.group_outlined,
              title: 'Entre em uma família',
              description: 'Cole o código enviado por quem criou a família.',
              controller: _familyCodeController,
              label: 'Código da família',
              hint: 'Cole o código aqui',
              buttonLabel: 'Entrar na família',
              isLoading: _isLoading,
              onPressed: _joinFamily,
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.controller,
    required this.label,
    required this.hint,
    required this.buttonLabel,
    required this.isLoading,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String description;
  final TextEditingController controller;
  final String label;
  final String hint;
  final String buttonLabel;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(icon, size: 52),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(description, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  TextField(
                    controller: controller,
                    enabled: !isLoading,
                    decoration: InputDecoration(
                      labelText: label,
                      hintText: hint,
                    ),
                    onSubmitted: (_) => onPressed(),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: isLoading ? null : onPressed,
                    child: Text(buttonLabel),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
