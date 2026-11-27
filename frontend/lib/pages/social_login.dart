import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import '../config.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'home_page.dart';

enum SocialProvider { google, facebook }

bool _googleReady = false;

Future<String> _googleIdToken() async {
  final signIn = GoogleSignIn.instance;
  if (!_googleReady) {
    await signIn.initialize(serverClientId: AppConfig.googleServerClientId);
    _googleReady = true;
  }
  final account = await signIn.authenticate();
  final token = account.authentication.idToken;
  if (token == null) {
    throw ApiException('Google tidak mengirim token. Periksa konfigurasi Google Cloud.');
  }
  return token;
}

/// Masuk atau daftar lewat Google, lalu buka halaman utama
Future<void> socialLogin(BuildContext context, SocialProvider provider) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String m) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(m),
      duration: const Duration(seconds: 8),
    ));

  if (provider == SocialProvider.facebook) {
    say('Login dengan Facebook belum tersedia');
    return;
  }
  if (kIsWeb) {
    say('Login dengan Google tersedia di aplikasi Android. Di Chrome, gunakan nomor telepon.');
    return;
  }

  final auth = context.read<AuthProvider>();
  final navigator = Navigator.of(context);

  try {
    final token = await _googleIdToken();

    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    Map<String, dynamic> data;
    try {
      final raw = await ApiService.post('/auth/google', {'id_token': token});
      data = Map<String, dynamic>.from(raw as Map);
    } finally {
      navigator.pop(); // tutup loading
    }

    await auth.setSession(
      data['token'] as String,
      Map<String, dynamic>.from(data['user'] as Map),
    );
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomePage()),
      (r) => false,
    );
  } on ApiException catch (e) {
    debugPrint('[GOOGLE LOGIN] ApiException: ${e.message}');
    say(e.message);
  } catch (e) {
    final m = e.toString();
    debugPrint('[GOOGLE LOGIN] $m');
    if (m.toLowerCase().contains('cancel')) {
      say('Login Google tidak selesai. Kalau kamu tidak membatalkannya, '
          'kemungkinan client Android atau SHA-1 di Google Cloud belum benar. '
          'Detail: $m');
    } else {
      say('Login dengan Google gagal: $m');
    }
  }
}