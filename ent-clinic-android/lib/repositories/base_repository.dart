import '../core/errors/firebase_unavailable_exception.dart';
import '../core/firebase/firebase_options.dart';

/// Shared guard for all Firestore repositories.
///
/// Every repository method must call [ensureAvailable] first: when Firebase
/// failed to initialize the app must show an honest Arabic error instead of
/// pretending to work with fake data.
abstract class BaseRepository {
  const BaseRepository();

  void ensureAvailable() {
    if (!firebaseAvailable) {
      throw FirebaseUnavailableException();
    }
  }
}
