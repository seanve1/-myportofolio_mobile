import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/widgets/education_logo.dart';

const payload = {
  'id': 'server-id',
  'school_name': 'Universitas Éducation',
  'degree': 'Informatika',
  'start_year': '2025',
  'end_year': null,
  'logo': null,
  'star_count': 2,
  'is_starred': false,
};

void main() {
  test('Education maps DRF fields and omits server-owned fields', () {
    final record = Education.fromJson(payload);
    expect(record.schoolName, 'Universitas Éducation');
    expect(record.startYear, '2025');
    expect(record.period, '2025 - Present');
    expect(record.starCount, 2);
    expect(record.toJson(), {
      'school_name': 'Universitas Éducation',
      'degree': 'Informatika',
      'start_year': '2025',
      'end_year': null,
      'logo': null,
    });
    final defaults = Education.fromJson({
      'school_name': 'School',
      'degree': 'Degree',
      'start_year': '2025',
    });
    expect(defaults.starCount, 0);
    expect(defaults.isStarred, isFalse);
    expect(defaults.endYear, isNull);
    expect(defaults.logo, isNull);
  });

  test('Logo resolves Django static paths and rejects non-web schemes', () {
    expect(
      EducationLogo.resolve('/static/img/UI.png', 'http://10.0.2.2:8000'),
      Uri.parse('http://10.0.2.2:8000/static/img/UI.png'),
    );
    expect(
      EducationLogo.resolve('https://example.com/logo.png', 'http://localhost'),
      Uri.parse('https://example.com/logo.png'),
    );
    expect(
      EducationLogo.resolve('file:///etc/passwd', 'http://localhost'),
      isNull,
    );
    expect(EducationLogo.resolve(null, 'http://localhost'), isNull);
  });

  test(
    'Public list and detail GET omit Authorization; token GET includes it',
    () async {
      var calls = 0;
      final client = ApiClient(
        baseUrl: 'http://example.test',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          final path = request.url.path;
          expect(
            path,
            calls == 2
                ? '/api/v1/educations/server-id/'
                : '/api/v1/educations/',
          );
          expect(
            request.headers['authorization'],
            calls == 1 ? 'Token demo' : isNull,
          );
          calls++;
          return http.Response.bytes(
            utf8.encode(jsonEncode(calls == 3 ? payload : [payload])),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(client.close);
      expect(
        (await client.getEducations()).single.schoolName,
        payload['school_name'],
      );
      expect((await client.getEducations(token: 'demo')).single.starCount, 2);
      expect((await client.getEducation('server-id')).id, 'server-id');
      expect(calls, 3);
    },
  );

  test('POST, PATCH, star and DELETE use token and exact routes', () async {
    var calls = 0;
    final client = ApiClient(
      baseUrl: 'http://example.test',
      client: MockClient((request) async {
        expect(request.headers['authorization'], 'Token demo');
        expect(request.method, ['POST', 'PATCH', 'POST', 'DELETE'][calls]);
        expect(
          request.url.path,
          [
            '/api/v1/educations/',
            '/api/v1/educations/server-id/',
            '/api/v1/educations/server-id/star/',
            '/api/v1/educations/server-id/',
          ][calls],
        );
        if (calls < 2) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['school_name'], 'School');
          expect(body['start_year'], '2025');
          expect(body.containsKey('id'), isFalse);
          expect(body.containsKey('star_count'), isFalse);
          expect(body.containsKey('is_starred'), isFalse);
          expect(request.headers['content-type'], contains('application/json'));
        }
        calls++;
        if (calls == 4) return http.Response('', 204);
        return http.Response(
          jsonEncode({
            ...payload,
            'school_name': 'School',
            'is_starred': calls == 3,
          }),
          calls == 1 ? 201 : 200,
        );
      }),
    );
    addTearDown(client.close);
    const record = Education(
      schoolName: 'School',
      degree: 'Degree',
      startYear: '2025',
    );
    expect(
      (await client.createEducation(record, token: 'demo')).id,
      'server-id',
    );
    expect(
      (await client.updateEducation(
        'server-id',
        record,
        token: 'demo',
      )).schoolName,
      'School',
    );
    expect(
      (await client.toggleEducationStar('server-id', token: 'demo')).isStarred,
      isTrue,
    );
    await client.deleteEducation('server-id', token: 'demo');
    expect(calls, 4);
  });

  for (final status in [400, 401, 403, 404, 500]) {
    test(
      'HTTP $status is an ApiException, never an empty list or success',
      () async {
        final client = ApiClient(
          baseUrl: 'http://example.test',
          client: MockClient(
            (_) async => http.Response('{"detail":"Rejected"}', status),
          ),
        );
        addTearDown(client.close);
        final exception = throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            status,
          ),
        );
        await expectLater(client.getEducations(), exception);
        await expectLater(
          client.createEducation(
            const Education(
              schoolName: 'School',
              degree: 'Degree',
              startYear: '2025',
            ),
            token: 'demo',
          ),
          exception,
        );
      },
    );
  }
}
