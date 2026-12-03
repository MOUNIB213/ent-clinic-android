import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
    // Best-effort anonymous sign-in (v1.0.3): admin and Telegram logins
    // create local-only sessions, so without this Firestore/Storage
    // requests would be unauthenticated and fail under authenticated-only
    // rules. Fire-and-forget — it must never delay or break startup.
    unawaited(ensureAnonymousAuth());
    return true;
  } catch (e, stack) {
    FirebaseAvailability.instance.markUnavailable();
    debugPrint('Firebase initialization failed: $e\n$stack');
    return false;
  }
}

/// Signs in anonymously (best-effort) so Firestore/Storage requests are
/// authenticated when the user logged in with a local-only method (admin
/// or Telegram), which creates no Firebase Auth session of its own.
///
/// - No-op when Firebase did not initialize ([firebaseAvailable] false).
/// - No-op when a Firebase user already exists — an email login session
///   must never be disturbed by this.
/// - NEVER throws: any failure (Anonymous provider disabled, no network,
///   ...) is swallowed (debug-logged only). Callers must not await it on
///   a UI path; repositories surface their honest errors when auth is
///   missing.
Future<void> ensureAnonymousAuth() async {
  if (!FirebaseAvailability.instance.available) return;
  try {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return;
    await auth.signInAnonymously();
    debugPrint('Anonymous Firebase sign-in done.');
  } catch (e) {
    // Deliberately swallowed: the app keeps working and repositories
    // report the real permission error if a request is unauthenticated.
    debugPrint('Anonymous Firebase sign-in failed (ignored): $e');
  }
}
