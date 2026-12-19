import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreHelper {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> collection(
    String collectionName,
  ) {
    return _db.collection(collectionName);
  }

  static DocumentReference<Map<String, dynamic>> doc(
    String collectionName,
    String docId,
  ) {
    return collection(collectionName).doc(docId);
  }

  static WriteBatch batch() {
    return _db.batch();
  }

  static bool get isReady => true;
}
