import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/debt.dart';

abstract class DebtRepository {
  Stream<List<Debt>> watchDebts();
  String newId();
  Future<void> save(Debt debt);
  Future<void> delete(String debtId);
}

class FirestoreDebtRepository implements DebtRepository {
  FirestoreDebtRepository({
    required this.familyId,
    required this.userId,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final String familyId;
  final String userId;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _debts =>
      _firestore.collection('families').doc(familyId).collection('debts');

  @override
  Stream<List<Debt>> watchDebts() {
    return _debts.snapshots().map((snapshot) {
      final debts = snapshot.docs
          .map((doc) => Debt.fromFirestore(doc.id, doc.data()))
          .toList();
      debts.sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return debts;
    });
  }

  @override
  String newId() => _debts.doc().id;

  @override
  Future<void> save(Debt debt) {
    return _debts.doc(debt.id).set(debt.toFirestore(userId));
  }

  @override
  Future<void> delete(String debtId) => _debts.doc(debtId).delete();
}

class MemoryDebtRepository implements DebtRepository {
  final List<Debt> _debts = [];
  final List<void Function(List<Debt>)> _listeners = [];
  int _nextId = 0;

  @override
  Stream<List<Debt>> watchDebts() {
    return Stream<List<Debt>>.multi((controller) {
      void emit(List<Debt> debts) => controller.add(List.of(debts));
      _listeners.add(emit);
      emit(_debts);
      controller.onCancel = () => _listeners.remove(emit);
    });
  }

  void _notify() {
    for (final listener in List.of(_listeners)) {
      listener(_debts);
    }
  }

  @override
  String newId() => 'debt-${_nextId++}';

  @override
  Future<void> save(Debt debt) async {
    final index = _debts.indexWhere((item) => item.id == debt.id);
    if (index < 0) {
      _debts.add(debt);
    } else {
      _debts[index] = debt;
    }
    _notify();
  }

  @override
  Future<void> delete(String debtId) async {
    _debts.removeWhere((item) => item.id == debtId);
    _notify();
  }
}
