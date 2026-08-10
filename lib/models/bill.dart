import 'package:cloud_firestore/cloud_firestore.dart';

class Bill {
  Bill({
    required this.id,
    required this.title,
    required this.amount,
    required this.dueDate,
    this.category = 'Casa',
    this.note = '',
    this.paid = false,
    this.recurrenceType,
    this.seriesId,
    this.occurrenceNumber,
    this.occurrenceTotal,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String title;
  final double amount;
  final DateTime dueDate;
  final String category;
  final String note;
  final bool paid;
  final String? recurrenceType;
  final String? seriesId;
  final int? occurrenceNumber;
  final int? occurrenceTotal;
  final String? createdBy;
  final DateTime? createdAt;

  Bill copyWith({
    String? id,
    String? title,
    double? amount,
    DateTime? dueDate,
    String? category,
    String? note,
    bool? paid,
    String? recurrenceType,
    String? seriesId,
    int? occurrenceNumber,
    int? occurrenceTotal,
    String? createdBy,
    DateTime? createdAt,
  }) {
    return Bill(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      category: category ?? this.category,
      note: note ?? this.note,
      paid: paid ?? this.paid,
      recurrenceType: recurrenceType ?? this.recurrenceType,
      seriesId: seriesId ?? this.seriesId,
      occurrenceNumber: occurrenceNumber ?? this.occurrenceNumber,
      occurrenceTotal: occurrenceTotal ?? this.occurrenceTotal,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'title': title,
    'amount': amount,
    'dueDate': dueDate.toIso8601String(),
    'category': category,
    'note': note,
    'paid': paid,
    'recurrenceType': recurrenceType,
    'seriesId': seriesId,
    'occurrenceNumber': occurrenceNumber,
    'occurrenceTotal': occurrenceTotal,
  };

  factory Bill.fromLocalJson(Map<String, dynamic> json) {
    return Bill(
      id: json['id'] as String,
      title: json['title'] as String,
      amount: (json['amount'] as num).toDouble(),
      dueDate: DateTime.parse(json['dueDate'] as String),
      category: json['category'] as String? ?? 'Casa',
      note: json['note'] as String? ?? '',
      paid: json['paid'] as bool? ?? false,
      recurrenceType: json['recurrenceType'] as String?,
      seriesId: json['seriesId'] as String?,
      occurrenceNumber: json['occurrenceNumber'] as int?,
      occurrenceTotal: json['occurrenceTotal'] as int?,
    );
  }

  factory Bill.fromFirestore(String id, Map<String, dynamic> data) {
    final dueDate = data['dueDate'];
    final createdAt = data['createdAt'];
    return Bill(
      id: id,
      title: data['title'] as String? ?? 'Conta sem nome',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      dueDate: dueDate is Timestamp ? dueDate.toDate() : DateTime.now(),
      category: data['category'] as String? ?? 'Casa',
      note: data['note'] as String? ?? '',
      paid: data['paid'] as bool? ?? false,
      recurrenceType: data['recurrenceType'] as String?,
      seriesId: data['seriesId'] as String?,
      occurrenceNumber: data['occurrenceNumber'] as int?,
      occurrenceTotal: data['occurrenceTotal'] as int?,
      createdBy: data['createdBy'] as String?,
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore(String userId) => {
    'title': title,
    'amount': amount,
    'dueDate': Timestamp.fromDate(dueDate),
    'category': category,
    'note': note,
    'paid': paid,
    'recurrenceType': recurrenceType,
    'seriesId': seriesId,
    'occurrenceNumber': occurrenceNumber,
    'occurrenceTotal': occurrenceTotal,
    'createdBy': createdBy ?? userId,
    'createdAt': createdAt == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(createdAt!),
    'updatedBy': userId,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  bool get isRecurring => recurrenceType != null;

  String? get recurrenceLabel {
    if (recurrenceType == 'installment') {
      return 'Parcela $occurrenceNumber/$occurrenceTotal';
    }
    if (recurrenceType == 'monthly') {
      return 'Recorrente mensal $occurrenceNumber/$occurrenceTotal';
    }
    return null;
  }

  String getStatusLabel(DateTime referenceDate) {
    final date = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);

    if (paid) return 'Paga';
    if (due.isBefore(date)) return 'Vencida';
    if (due.difference(date).inDays <= 7) return 'Próxima';
    return 'Em aberto';
  }
}
