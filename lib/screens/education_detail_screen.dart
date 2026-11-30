import 'package:flutter/material.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/screens/education_form_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/education_feedback.dart';
import 'package:myportofolio_mobile/widgets/education_logo.dart';
import 'package:provider/provider.dart';

class EducationDetailScreen extends StatefulWidget {
  const EducationDetailScreen({super.key, required this.education});

  final Education education;

  @override
  State<EducationDetailScreen> createState() => _EducationDetailScreenState();
}

class _EducationDetailScreenState extends State<EducationDetailScreen> {
  late Education _education;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _education = widget.education;
    // Render the selected record immediately, then refresh it from its endpoint.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() async {
    final id = _education.id;
    if (_busy || id == null) return;
    final token = context.read<AuthState>().token;
    setState(() => _busy = true);
    try {
      final fresh = await context.read<ApiClient>().getEducation(
        id,
        token: token,
      );
      if (mounted) setState(() => _education = fresh);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await handleEducationApiError(context, error, rejectedToken: token);
    } catch (_) {
      if (!mounted) return;
      showEducationMessage(context, 'Gagal memuat detail. Coba refresh.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    if (_busy || !context.read<AuthState>().isLoggedIn) return;
    final saved = await Navigator.push<Education>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EducationFormScreen(initial: _education, returnSaved: true),
      ),
    );
    if (mounted && saved != null) setState(() => _education = saved);
  }

  Future<void> _mutate({required bool deleting}) async {
    if (_busy) return;
    final id = _education.id;
    final token = context.read<AuthState>().token;
    if (id == null || token == null) return;
    if (deleting) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Hapus pendidikan?'),
          content: Text(
            '${_education.schoolName} akan dihapus dari database. '
            'Tindakan ini tidak dapat dibatalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      if (context.read<AuthState>().token != token) return;
    }

    setState(() => _busy = true);
    try {
      final api = context.read<ApiClient>();
      if (deleting) {
        await api.deleteEducation(id, token: token);
        if (!mounted) return;
        showEducationMessage(context, 'Pendidikan berhasil dihapus.');
        Navigator.pop(context);
      } else {
        final updated = await api.toggleEducationStar(id, token: token);
        if (mounted) setState(() => _education = updated);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await handleEducationApiError(context, error, rejectedToken: token);
    } catch (_) {
      if (!mounted) return;
      showEducationMessage(
        context,
        'Permintaan gagal. Periksa koneksi dan muat ulang daftar.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _info(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(value),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthState>().isLoggedIn;
    final canRequestWrite = loggedIn && _education.id != null;
    final starred = loggedIn && _education.isStarred;
    final logo = _education.logo?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Education Detail'),
        actions: [
          IconButton(
            tooltip: 'Refresh education detail',
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: EducationLogo(logo: _education.logo, size: 112)),
                const SizedBox(height: 16),
                Text(
                  _education.schoolName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  _education.degree,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Divider(height: 32),
                _info('Start year', _education.startYear),
                _info(
                  'End year',
                  (_education.endYear ?? '').trim().isEmpty
                      ? 'Present'
                      : _education.endYear!,
                ),
                _info('Logo', logo.isEmpty ? 'Not specified' : logo),
                _info('Record ID', _education.id ?? 'Not specified'),
                const Divider(height: 24),
                Row(
                  children: [
                    if (canRequestWrite)
                      IconButton(
                        tooltip: starred
                            ? 'Unstar education'
                            : 'Star education',
                        onPressed: _busy
                            ? null
                            : () => _mutate(deleting: false),
                        icon: Icon(
                          starred ? Icons.star : Icons.star_border,
                          color: Colors.amber.shade800,
                        ),
                      )
                    else
                      Icon(Icons.star_border, color: Colors.amber.shade800),
                    const SizedBox(width: 8),
                    Text('${_education.starCount} stars'),
                  ],
                ),
                _info('Your star', starred ? 'Yes' : 'No'),
                if (canRequestWrite) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Edit tersedia untuk Owner/Editor; hapus hanya untuk Owner. '
                    'Izin akhir diperiksa oleh server.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _edit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Education'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _mutate(deleting: true),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete Education'),
                      ),
                    ],
                  ),
                ] else
                  const Text('Login untuk memberi star atau mengelola data.'),
                if (_busy) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
