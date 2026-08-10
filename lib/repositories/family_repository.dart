import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FamilyMembership {
  const FamilyMembership({
    required this.familyId,
    required this.familyName,
    required this.role,
  });

  final String familyId;
  final String familyName;
  final String role;
}

class FamilyMember {
  const FamilyMember({
    required this.userId,
    required this.email,
    required this.role,
    this.joinedAt,
  });

  final String userId;
  final String email;
  final String role;
  final DateTime? joinedAt;

  bool get isOwner => role == 'owner';
}

class FamilyRepository {
  FamilyRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<String?> watchFamilyId(String userId) {
    return _firestore.collection('users').doc(userId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return doc.data()?['familyId'] as String?;
    });
  }

  Stream<List<FamilyMember>> watchMembers(String familyId) {
    return _firestore
        .collection('families')
        .doc(familyId)
        .collection('members')
        .snapshots()
        .map((snapshot) {
          final members = snapshot.docs.map((doc) {
            final data = doc.data();
            final joinedAt = data['joinedAt'];
            return FamilyMember(
              userId: doc.id,
              email: data['email'] as String? ?? 'E-mail não informado',
              role: data['role'] as String? ?? 'member',
              joinedAt: joinedAt is Timestamp ? joinedAt.toDate() : null,
            );
          }).toList();
          members.sort((a, b) {
            if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
            return a.email.toLowerCase().compareTo(b.email.toLowerCase());
          });
          return members;
        });
  }

  Future<FamilyMembership> getMembership(String familyId, String userId) async {
    final results = await Future.wait([
      _firestore.collection('families').doc(familyId).get(),
      _firestore
          .collection('families')
          .doc(familyId)
          .collection('members')
          .doc(userId)
          .get(),
    ]);
    final family = results[0];
    final member = results[1];
    if (!family.exists || !member.exists) {
      throw StateError('Família não encontrada.');
    }
    return FamilyMembership(
      familyId: familyId,
      familyName: family.data()?['name'] as String? ?? 'Minha família',
      role: member.data()?['role'] as String? ?? 'member',
    );
  }

  Future<String> createFamily(User user, String name) async {
    final familyRef = _firestore.collection('families').doc();
    final memberRef = familyRef.collection('members').doc(user.uid);
    final userRef = _firestore.collection('users').doc(user.uid);
    final batch = _firestore.batch();

    batch.set(familyRef, {
      'name': name.trim(),
      'ownerId': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(memberRef, {
      'email': user.email,
      'role': 'owner',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(userRef, {
      'email': user.email,
      'familyId': familyRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
    return familyRef.id;
  }

  Future<void> joinFamily(User user, String familyId) async {
    final normalizedId = familyId.trim();
    final familyRef = _firestore.collection('families').doc(normalizedId);
    final memberRef = familyRef.collection('members').doc(user.uid);
    final userRef = _firestore.collection('users').doc(user.uid);
    final batch = _firestore.batch();

    batch.set(memberRef, {
      'email': user.email,
      'role': 'member',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(userRef, {
      'email': user.email,
      'familyId': normalizedId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }
}
