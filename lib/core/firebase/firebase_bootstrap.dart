import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';

/// Initializes Firebase for the app.
///
/// Returns `true` when initialization succeeded and Firestore/Auth/Storage
/// may be used, `false` on ANY error (missing network, bad config, ...).
/// Callers must never assume Firebase works — repositories check
/// [firebaseAvailable] and throw [FirebaseUnavailableException] when it is
/// false.
///
/// Firebase is initialized with explicit options from
/// [DefaultFirebaseOptions] (verified Android app values). No
/// `google-services.json` file is used and the google-services Gradle plugin
/// is not applied.
Future<bool> initFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Offline persistence: the clinic must keep working when the network
    // drops; Firestore syncs again when connectivity returns.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
    FirebaseAvailability.instance.markAvailable();
    debugPrint('Firebase initialized (project: ent-clinic-e2068).');
    return true;
  } catch (e, stack) {
    FirebaseAvailability.instance.markUnavailable();
    debugPrint('Firebase initialization failed: $e\n$stack');
    return false;
  }
}
