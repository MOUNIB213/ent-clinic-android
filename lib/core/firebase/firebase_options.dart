import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase configuration for the ENT Clinic app.
///
/// Verified Android app values (Firebase console, project 'ENT Clinic'
/// ent-clinic-e2068, owner khaldimounib3@gmail.com): the Android app
/// 'ent-clinic-android' (package com.ent.clinic) was registered with appId
/// `1:452598699878:android:01a8675debb098cea55aa7`. Firebase is initialized
/// with these explicit [FirebaseOptions] in Dart — no `google-services.json`
/// file is used (its download could not be captured) and the
/// `com.google.gms.google-services` Gradle plugin is NOT applied, so no
/// `google-services.json` is required at build time. Do NOT fabricate a
/// google-services.json with guessed OAuth client entries. No SHA
/// fingerprints are registered for the Android app (not needed for
/// email/password auth).
class DefaultFirebaseOptions {
  static const FirebaseOptions currentPlatform = FirebaseOptions(
    apiKey: 'AIzaSyAKV_JFPj3HH_LuDwa3P0VLj9xDMybWdXw',
    authDomain: 'ent-clinic-e2068.firebaseapp.com',
    projectId: 'ent-clinic-e2068',
    storageBucket: 'ent-clinic-e2068.firebasestorage.app',
    messagingSenderId: '452598699878',
    appId: '1:452598699878:android:01a8675debb098cea55aa7',
  );
}

/// A simple service that records whether Firebase initialized successfully.
///
/// Repositories consult [FirebaseAvailability.available] before touching
/// Firestore/Auth/Storage and throw [FirebaseUnavailableException] when it
/// is false, so the app never pretends to work offline against fake data.
class FirebaseAvailability {
  FirebaseAvailability._();

  static final FirebaseAvailability instance = FirebaseAvailability._();

  bool _available = false;

  /// True only after [Firebase.initializeApp] succeeded.
  bool get available => _available;

  @visibleForTesting
  set available(bool value) => _available = value;

  void markAvailable() => _available = true;

  void markUnavailable() => _available = false;
}

/// Backwards-compatible top-level accessor used by repositories.
bool get firebaseAvailable => FirebaseAvailability.instance.available;
