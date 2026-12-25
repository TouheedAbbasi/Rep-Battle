import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'constants.dart';

/// Named Firestore database instance provider (shared across all services).
final Provider<FirebaseFirestore> firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instanceFor(
    app: Firebase.app(),
    databaseId: AppConstants.firestoreDatabaseId,
  );
});
