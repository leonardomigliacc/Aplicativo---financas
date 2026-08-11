import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../repositories/bill_repository.dart';
import '../repositories/debt_repository.dart';
import '../repositories/family_repository.dart';
import 'auth_page.dart';
import 'family_dashboard_page.dart';
import 'family_setup_page.dart';

class AuthGate extends StatelessWidget {
  AuthGate({super.key, FirebaseAuth? auth, FamilyRepository? familyRepository})
    : _auth = auth ?? FirebaseAuth.instance,
      _familyRepository = familyRepository ?? FamilyRepository();

  final FirebaseAuth _auth;
  final FamilyRepository _familyRepository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingPage();
        }
        final user = snapshot.data;
        if (user == null) return AuthPage(auth: _auth);
        return _FamilyGate(
          user: user,
          auth: _auth,
          repository: _familyRepository,
        );
      },
    );
  }
}

class _FamilyGate extends StatelessWidget {
  const _FamilyGate({
    required this.user,
    required this.auth,
    required this.repository,
  });

  final User user;
  final FirebaseAuth auth;
  final FamilyRepository repository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: repository.watchFamilyId(user.uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorPage(onSignOut: auth.signOut);
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingPage();
        }
        final familyId = snapshot.data;
        if (familyId == null || familyId.isEmpty) {
          return FamilySetupPage(user: user, repository: repository);
        }

        return FutureBuilder<FamilyMembership>(
          future: repository.getMembership(familyId, user.uid),
          builder: (context, membershipSnapshot) {
            if (membershipSnapshot.hasError) {
              return _ErrorPage(onSignOut: auth.signOut);
            }
            if (!membershipSnapshot.hasData) return const _LoadingPage();
            final membership = membershipSnapshot.data!;
            return FamilyDashboardPage(
              billRepository: FirestoreBillRepository(
                familyId: familyId,
                userId: user.uid,
              ),
              debtRepository: FirestoreDebtRepository(
                familyId: familyId,
                userId: user.uid,
              ),
              familyId: familyId,
              familyName: membership.familyName,
              currentUserId: user.uid,
              userEmail: user.email ?? 'Usuário',
              membersStream: repository.watchMembers(familyId),
              onSignOut: auth.signOut,
            );
          },
        );
      },
    );
  }
}

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.onSignOut});

  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 52),
              const SizedBox(height: 16),
              const Text(
                'Não foi possível carregar sua família. Confira a conexão ou entre novamente.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onSignOut, child: const Text('Sair')),
            ],
          ),
        ),
      ),
    );
  }
}
