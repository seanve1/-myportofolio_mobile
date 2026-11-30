import 'package:flutter/material.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/screens/education_detail_screen.dart';
import 'package:myportofolio_mobile/screens/education_form_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/education_feedback.dart';
import 'package:myportofolio_mobile/widgets/education_logo.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

class EducationListScreen extends StatefulWidget {
  const EducationListScreen({super.key});

  @override
  State<EducationListScreen> createState() => _EducationListScreenState();
}

class _EducationListScreenState extends State<EducationListScreen> {
  late Future<List<Education>> _future;
  String? _lastToken;

  @override
  void initState() {
    super.initState();
    _lastToken = context.read<AuthState>().token;
    _future = context.read<ApiClient>().getEducations(token: _lastToken);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final token = context.watch<AuthState>().token;
    if (token != _lastToken) {
      _lastToken = token;
      _future = context.read<ApiClient>().getEducations(token: token);
    }
  }

  Future<void> _reload() async {
    final token = context.read<AuthState>().token;
    final future = context.read<ApiClient>().getEducations(token: token);
    setState(() {
      _lastToken = token;
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // FutureBuilder displays failures; do not convert them into empty lists.
    }
  }

  Future<void> _add() async {
    final allowed = await ensureLoggedIn(context);
    if (!mounted || !allowed) return;
    final saved = await Navigator.push<Education>(
      context,
      MaterialPageRoute(
        builder: (_) => const EducationFormScreen(returnSaved: true),
      ),
    );
    if (mounted && saved != null) await _reload();
  }

  Future<void> _recoverSession(ApiException error) async {
    await handleEducationApiError(context, error, rejectedToken: _lastToken);
    if (mounted) await _reload();
  }

  Widget _statusContent({
    required IconData icon,
    required String text,
    Widget? action,
  }) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(24),
    children: [
      const SizedBox(height: 96),
      Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 16),
      Text(text, textAlign: TextAlign.center),
      if (action != null) ...[
        const SizedBox(height: 16),
        Center(child: action),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Education'),
        actions: [
          IconButton(
            tooltip: 'Refresh education',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: const LeftDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: FutureBuilder<List<Education>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            final error = snapshot.error;
            final invalidSession =
                error is ApiException && error.isAuthenticationFailure
                ? error
                : null;
            return RefreshIndicator(
              onRefresh: _reload,
              child: _statusContent(
                icon: Icons.error_outline,
                text: invalidSession != null
                    ? 'Sesi tidak valid. Login ulang atau lihat sebagai tamu.'
                    : 'Failed to load education.',
                action: FilledButton.icon(
                  onPressed: invalidSession != null
                      ? () => _recoverSession(invalidSession)
                      : _reload,
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    invalidSession != null ? 'Pulihkan sesi' : 'Retry',
                  ),
                ),
              ),
            );
          }

          final records = snapshot.data ?? const <Education>[];
          if (records.isEmpty) {
            return RefreshIndicator(
              onRefresh: _reload,
              child: _statusContent(
                icon: Icons.school_outlined,
                text: 'No education records found.',
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: EducationLogo(logo: record.logo),
                    title: Text(
                      record.schoolName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${record.degree}\n${record.period}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          record.isStarred ? Icons.star : Icons.star_border,
                          color: Colors.amber.shade800,
                          size: 20,
                        ),
                        const SizedBox(width: 4),
                        Text('${record.starCount}'),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              EducationDetailScreen(education: record),
                        ),
                      );
                      if (mounted) await _reload();
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
