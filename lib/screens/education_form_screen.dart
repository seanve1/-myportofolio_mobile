import 'package:flutter/material.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/screens/education_list_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/education_feedback.dart';
import 'package:provider/provider.dart';

/// Shared form for creating and editing an education record.
class EducationFormScreen extends StatefulWidget {
  const EducationFormScreen({
    super.key,
    this.initial,
    this.returnSaved = false,
  });

  final Education? initial;

  /// When opened from a list or detail, return the saved record to that route.
  final bool returnSaved;

  @override
  State<EducationFormScreen> createState() => _EducationFormScreenState();
}

class _EducationFormScreenState extends State<EducationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _school;
  late final TextEditingController _degree;
  late final TextEditingController _start;
  late final TextEditingController _end;
  late final TextEditingController _logo;
  late bool _ongoing;
  bool _saving = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _school = TextEditingController(text: initial?.schoolName);
    _degree = TextEditingController(text: initial?.degree);
    _start = TextEditingController(text: initial?.startYear);
    _end = TextEditingController(text: initial?.endYear);
    _logo = TextEditingController(text: initial?.logo);
    _ongoing = _end.text.trim().isEmpty;
  }

  @override
  void dispose() {
    _school.dispose();
    _degree.dispose();
    _start.dispose();
    _end.dispose();
    _logo.dispose();
    super.dispose();
  }

  String? _requiredText(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Wajib diisi.';
    if (text.length > 255) return 'Maksimal 255 karakter.';
    if (text.contains('<') || text.contains('>')) {
      return 'Gunakan teks biasa, tanpa tag HTML.';
    }
    return null;
  }

  String? _year(String? value) {
    final text = value?.trim() ?? '';
    if (!RegExp(r'^[0-9]{4}$').hasMatch(text) || text == '0000') {
      return 'Masukkan tahun 4 digit.';
    }
    return null;
  }

  String? _endYear(String? value) {
    if (_ongoing) return null;
    final error = _year(value);
    if (error != null) return error;
    final start = int.tryParse(_start.text.trim());
    final end = int.tryParse(value!.trim());
    if (start != null && end != null && end < start) {
      return 'Tahun selesai tidak boleh sebelum tahun mulai.';
    }
    return null;
  }

  String? _validateLogo(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (text.length > 255) return 'Maksimal 255 karakter.';
    final uri = Uri.tryParse(text);
    final valid =
        uri != null &&
        ((uri.hasAuthority &&
                uri.host.isNotEmpty &&
                (uri.scheme == 'http' || uri.scheme == 'https')) ||
            (!uri.hasScheme && text.startsWith('/') && !text.startsWith('//')));
    return valid ? null : 'Gunakan URL HTTP(S) atau path /static/....';
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    String? token;
    try {
      if (!await ensureLoggedIn(context) || !mounted) return;
      token = context.read<AuthState>().token;
      if (token == null) return;

      final education = Education(
        schoolName: _school.text.trim(),
        degree: _degree.text.trim(),
        startYear: _start.text.trim(),
        endYear: _ongoing ? null : _end.text.trim(),
        logo: _logo.text.trim().isEmpty ? null : _logo.text.trim(),
      );
      final api = context.read<ApiClient>();
      final id = widget.initial?.id;
      if (_editing && id == null) {
        showEducationMessage(context, 'ID pendidikan tidak tersedia.');
        return;
      }
      final saved = id == null
          ? await api.createEducation(education, token: token)
          : await api.updateEducation(id, education, token: token);
      if (!mounted) return;

      // Stop the progress animation before the confirmation dialog appears.
      setState(() => _saving = false);
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            _editing
                ? 'Pendidikan berhasil diperbarui'
                : 'Pendidikan berhasil disimpan',
          ),
          content: Text(
            '${saved.schoolName}\n${saved.degree}\n${saved.period}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (widget.returnSaved || _editing) {
        Navigator.pop(context, saved);
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const EducationListScreen()),
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      // Avoid an animated spinner behind a modal and preserve the draft.
      setState(() => _saving = false);
      await handleEducationApiError(context, error, rejectedToken: token);
    } catch (_) {
      if (!mounted) return;
      showEducationMessage(
        context,
        'Gagal menyimpan. Periksa koneksi dan daftar sebelum mencoba lagi.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field({
    required String keyName,
    required String label,
    required TextEditingController controller,
    required FormFieldValidator<String> validator,
    TextInputType keyboard = TextInputType.text,
    bool enabled = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(keyName),
      controller: controller,
      validator: validator,
      keyboardType: keyboard,
      enabled: enabled && !_saving,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Education' : 'Add Education'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _editing
                        ? 'Perbarui riwayat pendidikan'
                        : 'Tambah riwayat pendidikan',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Nama sekolah, jenjang, dan tahun mulai wajib diisi. '
                    'Tambah: Owner. Edit: Owner atau Editor.',
                  ),
                  const SizedBox(height: 24),
                  _field(
                    keyName: 'education-school',
                    label: 'Nama sekolah / universitas',
                    controller: _school,
                    validator: _requiredText,
                  ),
                  _field(
                    keyName: 'education-degree',
                    label: 'Jenjang / gelar',
                    controller: _degree,
                    validator: _requiredText,
                  ),
                  _field(
                    keyName: 'education-start',
                    label: 'Tahun mulai (YYYY)',
                    controller: _start,
                    validator: _year,
                    keyboard: TextInputType.number,
                  ),
                  SwitchListTile(
                    key: const ValueKey('education-ongoing'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Masih berlangsung'),
                    value: _ongoing,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _ongoing = value),
                  ),
                  const SizedBox(height: 8),
                  _field(
                    keyName: 'education-end',
                    label: 'Tahun selesai (YYYY)',
                    controller: _end,
                    validator: _endYear,
                    keyboard: TextInputType.number,
                    enabled: !_ongoing,
                  ),
                  _field(
                    keyName: 'education-logo',
                    label: 'URL / path logo (opsional)',
                    controller: _logo,
                    validator: _validateLogo,
                    keyboard: TextInputType.url,
                  ),
                  FilledButton.icon(
                    key: const ValueKey('education-save'),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Menyimpan...' : 'Simpan Education'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
