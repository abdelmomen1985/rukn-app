// PLACEHOLDER — replaced by `flutterfire configure` (see README → Push notifications).
//
// Until then the app runs without push: `PushService.init` catches the error below, and
// Profile → Notifications says notifications are not available in this build.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'Firebase is not configured yet: run `flutterfire configure` in rukn_flutter.',
  );
}
