import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'home_page.dart';
import 'kasir_home_page.dart';

/// Menentukan halaman awal berdasarkan peran akun:
/// kasir -> dashboard kasir, selain itu -> beranda pelanggan.
class AppHome extends StatelessWidget {
  const AppHome({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return auth.isKasir ? const KasirHomePage() : const HomePage();
  }
}