import 'package:cloud_firestore/cloud_firestore.dart';

class Debt {
  const Debt({
    required this.id,
    required this.title,
    required this.amount,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String title;
  final double amount;
  final String? createdBy;
  final DateTime? createdAt;

  Debt copyWith({String? title, double? amount}) {
    return Debt(
      id: id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }

  factory Debt.fromFirestore(String id, Map<String, dynamic> data) {
    final createdAt = data['createdAt'];
    return Debt(
      id: id,
      title: data['title'] as String? ?? 'Dívida sem nome',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      createdBy: data['createdBy'] as String?,
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore(String userId) => {
    'title': title,
    'amount': amount,
    'createdBy': createdBy ?? userId,
    'createdAt': createdAt == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(createdAt!),
    'updatedBy': userId,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
