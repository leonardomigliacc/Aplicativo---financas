import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bill.dart';

abstract class BillRepository {
  Stream<List<Bill>> watchBills();
  String newId();
  Future<void> save(Bill bill);
  Future<void> saveAll(List<Bill> bills);
  Future<void> delete(String billId);
  Future<int> migrateLocalBills();
}

class FirestoreBillRepository implements BillRepository {
  FirestoreBillRepository({
    required this.familyId,
    required this.userId,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final String familyId;
  final String userId;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _bills =>
      _firestore.collection('families').doc(familyId).collection('bills');

  @override
  Stream<List<Bill>> watchBills() {
    return _bills
        .orderBy('dueDate')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Bill.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  String newId() => _bills.doc().id;

  @override
  Future<void> save(Bill bill) {
    return _bills.doc(bill.id).set(bill.toFirestore(userId));
  }

  @override
  Future<void> saveAll(List<Bill> bills) async {
    final batch = _firestore.batch();
    for (final bill in bills) {
      batch.set(_bills.doc(bill.id), bill.toFirestore(userId));
    }
    await batch.commit();
  }

  @override
  Future<void> delete(String billId) => _bills.doc(billId).delete();

  @override
  Future<int> migrateLocalBills() async {
    final prefs = await SharedPreferences.getInstance();
    final migrationKey = 'firebase_migration_$familyId';
    if (prefs.getBool(migrationKey) ?? false) return 0;

    final raw = prefs.getString('bills');
    if (raw == null || raw.isEmpty) {
      await prefs.setBool(migrationKey, true);
      return 0;
    }

    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Backup local inválido.');
    }

    final localBills = decoded
        .map(
          (item) => Bill.fromLocalJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
    if (localBills.isEmpty) {
      await prefs.setBool(migrationKey, true);
      return 0;
    }

    final batch = _firestore.batch();
    for (final bill in localBills) {
      batch.set(_bills.doc(bill.id), bill.toFirestore(userId));
    }
    await batch.commit();
    await prefs.setBool(migrationKey, true);
    return localBills.length;
  }
}

class MemoryBillRepository implements BillRepository {
  final List<Bill> _bills = [];
  final List<void Function(List<Bill>)> _listeners = [];
  int _nextId = 0;

  @override
  Stream<List<Bill>> watchBills() {
    return Stream<List<Bill>>.multi((controller) {
      void emit(List<Bill> bills) => controller.add(List.of(bills));
      _listeners.add(emit);
      emit(_bills);
      controller.onCancel = () => _listeners.remove(emit);
    });
  }

  void _notify() {
    for (final listener in List.of(_listeners)) {
      listener(_bills);
    }
  }

  @override
  String newId() => 'memory-${_nextId++}';

  @override
  Future<void> save(Bill bill) async {
    final index = _bills.indexWhere((item) => item.id == bill.id);
    if (index < 0) {
      _bills.add(bill);
    } else {
      _bills[index] = bill;
    }
    _notify();
  }

  @override
  Future<void> saveAll(List<Bill> bills) async {
    for (final bill in bills) {
      final index = _bills.indexWhere((item) => item.id == bill.id);
      if (index < 0) {
        _bills.add(bill);
      } else {
        _bills[index] = bill;
      }
    }
    _notify();
  }

  @override
  Future<void> delete(String billId) async {
    _bills.removeWhere((item) => item.id == billId);
    _notify();
  }

  @override
  Future<int> migrateLocalBills() async => 0;
}
