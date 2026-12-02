import 'package:flutter/material.dart';

import 'app.dart';
import 'core/firebase/firebase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase may fail (no network, placeholder web app id, ...). The app
  // still starts; repositories throw FirebaseUnavailableException with an
  // Arabic message instead of faking data.
  await initFirebase();

  runApp(const EntClinicApp());
}
