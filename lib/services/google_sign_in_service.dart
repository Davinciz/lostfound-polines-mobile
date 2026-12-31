import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInService {
  static Future<void>? _initFuture;

  final String serverClientId;

  GoogleSignInService(this.serverClientId) {
    if (serverClientId.isEmpty) {
      throw Exception(
        'GOOGLE_SERVER_CLIENT_ID tidak ditemukan. '
        'Jalankan dengan: flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=your_web_client_id',
      );
    }
  }

  Future<void> _initialize() =>
      _initFuture ??= GoogleSignIn.instance.initialize(
        serverClientId: serverClientId,
      );

  Future<String?> signIn() async {
    try {
      await _initialize();
      final account = await GoogleSignIn.instance.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _initialize();
    await GoogleSignIn.instance.signOut();
  }
}
