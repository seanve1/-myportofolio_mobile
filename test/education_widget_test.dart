import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/screens/education_detail_screen.dart';
import 'package:myportofolio_mobile/screens/education_form_screen.dart';
import 'package:myportofolio_mobile/screens/education_list_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:provider/provider.dart';

import 'support/fake_api_client.dart';

const sample = Education(
  id: 'sample-id',
  schoolName: 'Test University',
  degree: 'Computer Science',
  startYear: '2025',
  endYear: '2029',
);

class _EducationApi extends FakeApiClient {
  _EducationApi({List<Education> initial = const []})
    : education = List.of(initial);

  final List<Education> education;
  ApiException? listError;
  ApiException? writeError;
  Completer<List<Education>>? pendingList;
  int reads = 0;
  int writes = 0;
  int deletes = 0;
  String? writeToken;

  @override
  Future<List<Education>> getEducations({String? token}) async {
    reads++;
    if (pendingList != null) return pendingList!.future;
    if (listError != null) throw listError!;
    return List.of(education);
  }

  @override
  Future<Education> getEducation(String id, {String? token}) async =>
      education.firstWhere((item) => item.id == id);

  @override
  Future<Education> createEducation(
    Education record, {
    required String token,
  }) async {
    writes++;
    writeToken = token;
    if (writeError != null) throw writeError!;
    final saved = Education.fromJson({...record.toJson(), 'id': 'new-id'});
    education.add(saved);
    return saved;
  }

  @override
  Future<Education> updateEducation(
    String id,
    Education record, {
    required String token,
  }) async {
    writes++;
    writeToken = token;
    if (writeError != null) throw writeError!;
    final index = education.indexWhere((item) => item.id == id);
    final old = education[index];
    final saved = Education.fromJson({
      ...record.toJson(),
      'id': id,
      'star_count': old.starCount,
      'is_starred': old.isStarred,
    });
    education[index] = saved;
    return saved;
  }

  @override
  Future<void> deleteEducation(String id, {required String token}) async {
    if (writeError != null) throw writeError!;
    deletes++;
    writeToken = token;
    education.removeWhere((item) => item.id == id);
  }

  @override
  Future<Education> toggleEducationStar(
    String id, {
    required String token,
  }) async {
    if (writeError != null) throw writeError!;
    final index = education.indexWhere((item) => item.id == id);
    final old = education[index];
    final saved = Education.fromJson({
      ...old.toJson(),
      'id': id,
      'star_count': old.starCount + (old.isStarred ? -1 : 1),
      'is_starred': !old.isStarred,
    });
    education[index] = saved;
    return saved;
  }
}

Finder _field(String name) => find.byKey(ValueKey('education-$name'));

Future<void> _fill(WidgetTester tester) async {
  for (final entry in {
    'school': 'IA9 Test School',
    'degree': 'Bachelor',
    'start': '2025',
  }.entries) {
    await tester.ensureVisible(_field(entry.key));
    await tester.enterText(_field(entry.key), entry.value);
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Loading, empty pull-to-refresh, error and Retry', (
    tester,
  ) async {
    final pending = Completer<List<Education>>();
    final client = _EducationApi()..pendingList = pending;
    await tester.pumpWidget(
      buildTestApp(
        const EducationListScreen(),
        client: client,
        initialToken: null,
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(client.reads, 1);
    client.pendingList = null;
    pending.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('No education records found.'), findsOneWidget);

    client.listError = const ApiException(500, 'Server failed');
    await tester.drag(find.byType(ListView).first, const Offset(0, 450));
    await tester.pumpAndSettle();
    expect(find.text('Failed to load education.'), findsOneWidget);

    client.listError = null;
    client.education.add(sample);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Test University'), findsOneWidget);
    expect(client.reads, 3);

    await tester.tap(find.text('Test University'));
    await tester.pumpAndSettle();
    expect(find.byType(EducationDetailScreen), findsOneWidget);
    expect(find.text('Computer Science'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    expect(find.text('2029'), findsOneWidget);
    expect(find.text('sample-id'), findsOneWidget);
    expect(find.text('Edit Education'), findsNothing);
  });

  testWidgets('Guest home and drawer reach the education list', (tester) async {
    final client = _EducationApi();
    await tester.pumpWidget(MyApp(apiClient: client));
    await tester.scrollUntilVisible(
      find.text('Lihat Pendidikan'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Pendidikan'));
    await tester.pumpAndSettle();
    expect(find.byType(EducationListScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('View Education'));
    expect(find.byType(EducationListScreen), findsOneWidget);
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(EducationFormScreen), findsNothing);
    expect(client.writes, 0);
  });

  testWidgets(
    'Form validates required fields and year order on a 360px screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = _EducationApi();
      await tester.pumpWidget(
        buildTestApp(const EducationFormScreen(), client: client),
      );
      await _tapVisible(tester, _field('save'));
      expect(find.text('Wajib diisi.'), findsNWidgets(2));
      expect(find.text('Masukkan tahun 4 digit.'), findsOneWidget);
      await _fill(tester);
      await _tapVisible(tester, _field('ongoing'));
      await tester.ensureVisible(_field('end'));
      await tester.enterText(_field('end'), '2024');
      await _tapVisible(tester, _field('save'));
      expect(
        find.text('Tahun selesai tidak boleh sebelum tahun mulai.'),
        findsOneWidget,
      );
      expect(client.writes, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Authenticated create saves once and returns to refreshed list', (
    tester,
  ) async {
    final client = _EducationApi();
    await tester.pumpWidget(
      buildTestApp(const EducationListScreen(), client: client),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await _fill(tester);
    await _tapVisible(tester, _field('save'));
    expect(find.text('Pendidikan berhasil disimpan'), findsOneWidget);
    expect(client.writes, 1);
    expect(client.writeToken, 'test-token');
    expect(client.education.single.endYear, isNull);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byType(EducationListScreen), findsOneWidget);
    expect(find.text('IA9 Test School'), findsOneWidget);
  });

  testWidgets(
    'Edit, star, cancel delete, then confirmed delete refresh the list',
    (tester) async {
      final client = _EducationApi(initial: [sample]);
      await tester.pumpWidget(
        buildTestApp(const EducationListScreen(), client: client),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test University'));
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.byTooltip('Star education'));
      expect(find.text('1 stars'), findsOneWidget);
      await _tapVisible(tester, find.text('Edit Education'));
      await tester.ensureVisible(_field('school'));
      await tester.enterText(_field('school'), 'Updated University');
      await _tapVisible(tester, _field('save'));
      expect(find.text('Pendidikan berhasil diperbarui'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(find.text('Updated University'), findsOneWidget);
      await _tapVisible(tester, find.text('Delete Education'));
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(client.deletes, 0);
      await _tapVisible(tester, find.text('Delete Education'));
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(client.deletes, 1);
      expect(find.text('No education records found.'), findsOneWidget);
    },
  );

  for (final error in [
    const ApiException(401, '{"detail":"Invalid token."}'),
    const ApiException(403, '{"detail":"Invalid token."}'),
  ]) {
    testWidgets(
      'Rejected token ${error.statusCode} clears session and preserves form',
      (tester) async {
        final client = _EducationApi()..writeError = error;
        await tester.pumpWidget(
          buildTestApp(const EducationFormScreen(), client: client),
        );
        await _fill(tester);
        await _tapVisible(tester, _field('save'));
        expect(find.text('Sesi tidak valid'), findsOneWidget);
        expect(client.education, isEmpty);
        expect(
          tester
              .element(find.byType(EducationFormScreen))
              .read<AuthState>()
              .isLoggedIn,
          isFalse,
        );
        await tester.tap(find.text('Login ulang'));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        final school = tester.widget<TextFormField>(_field('school'));
        expect(school.controller!.text, 'IA9 Test School');
        expect(client.writes, 1);
      },
    );
  }

  testWidgets(
    'Permission 403 preserves the token and does not report success',
    (tester) async {
      final client = _EducationApi()
        ..writeError = const ApiException(
          403,
          '{"detail":"Permission denied."}',
        );
      await tester.pumpWidget(
        buildTestApp(const EducationFormScreen(), client: client),
      );
      await _fill(tester);
      await _tapVisible(tester, _field('save'));
      expect(
        find.text('Akun ini tidak memiliki izin untuk tindakan tersebut.'),
        findsOneWidget,
      );
      expect(find.text('Pendidikan berhasil disimpan'), findsNothing);
      expect(
        tester
            .element(find.byType(EducationFormScreen))
            .read<AuthState>()
            .isLoggedIn,
        isTrue,
      );
      expect(client.education, isEmpty);
    },
  );
}
