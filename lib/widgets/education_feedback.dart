import 'package:flutter/material.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

void showEducationMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Reauthenticate only when the credential was rejected, not when an
/// authenticated account lacks permission. Never automatically retry a write.
Future<void> handleEducationApiError(
  BuildContext context,
  ApiException error, {
  String? rejectedToken,
}) async {
  if (error.isAuthenticationFailure) {
    if (rejectedToken != null) {
      context.read<AuthState>().invalidateToken(rejectedToken);
    }
    final loginAgain = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sesi tidak valid'),
        content: const Text(
          'Silakan login ulang. Data belum dikirim ulang secara otomatis.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Login ulang'),
          ),
        ],
      ),
    );
    if (!context.mounted || loginAgain != true) return;
    await ensureLoggedIn(context);
    return;
  }

  showEducationMessage(context, switch (error.statusCode) {
    400 => 'Data ditolak server. Periksa kembali isian.',
    403 => 'Akun ini tidak memiliki izin untuk tindakan tersebut.',
    404 => 'Data tidak ditemukan. Muat ulang daftar pendidikan.',
    _ => 'Permintaan gagal (${error.statusCode}). Coba lagi.',
  });
}
