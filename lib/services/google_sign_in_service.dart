import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInService {
  final String serverClientId;

  GoogleSignInService(this.serverClientId) {
    if (serverClientId.isEmpty) {
      throw Exception(
        'GOOGLE_SERVER_CLIENT_ID tidak ditemukan. '
        'Jalankan dengan: flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=your_web_client_id',
      );
    }
  }

  Future<String?> signIn() async {
    try {
      await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
      final account = await GoogleSignIn.instance.authenticate();
      final auth = await account.authentication;
      return auth.idToken;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signOut() async {
    await GoogleSignIn.instance.signOut();
  }
}
