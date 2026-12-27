import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// What the server answers after a driver filled in everything.
Map<String, Object?> setupJson() => {
  'status': 'submitted',
  'review_note': null,
  'approved_at': null,
  'details': {
    'full_name': 'Karim Mostafa Ali',
    'date_of_birth': '1994-03-14',
    'area': 'sheikh_zayed',
  },
  'vehicle': {
    'type': 'comfort',
    'make_model': 'Toyota Corolla',
    'year': 2019,
    'colour': 'White',
    'plate': 'س ن ق 4826',
    'status': 'rejected',
    'reject_reason': 'Wrong plate',
  },
  'documents': [
    {
      'kind': 'national_id',
      'state': 'expiring',
      'reject_reason': null,
      'expires_on': '2027-01-07',
      'changed_on': '2026-12-26',
      'days_left': 12,
    },
    for (final kind in [
      'driving_licence',
      'vehicle_licence',
      'criminal_record',
      'photo',
    ])
      {
        'kind': kind,
        'state': 'missing',
        'reject_reason': null,
        'expires_on': null,
        'changed_on': null,
        'days_left': null,
      },
  ],
  'ready_to_submit': false,
  'online_blockers': ['not_approved'],
  'today': '2026-12-26',
  'min_age': 21,
  'criminal_record_months': 3,
};

typedef Reply = (int status, Object? body);

void main() {
  late List<http.Request> sent;

  /// Answers each path with a fixed reply. Null means the network is down.
  SupabaseDriverRepository repository(Map<String, Reply?> replies) {
    sent = [];
    final client = createSupabaseClient(
      AppConfig.parse(
        environment: AppEnvironment.dev,
        supabaseUrl: 'http://127.0.0.1:54321',
        supabasePublishableKey: 'sb_publishable_example',
      ),
      client: MockClient((request) async {
        sent.add(request);
        final reply = replies[request.url.path];
        if (reply == null) throw http.ClientException('offline');
        return http.Response(
          jsonEncode(reply.$2),
          reply.$1,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabaseDriverRepository(client);
  }

  const load = '/rest/v1/rpc/get_driver_setup';
  const link = '/functions/v1/document-url';
  const upload = '/storage/v1/object/upload/sign/driver-documents/u/file';
  Reply refused(String code) => (400, {'code': 'P0001', 'message': code});

  test('reads everything the server says about the application', () async {
    final setup = await repository({load: (200, setupJson())}).loadSetup();
    expect(setup.status, DriverStatus.submitted);
    expect(setup.details!.dateOfBirth, DateTime.utc(1994, 3, 14));
    expect(setup.details!.area, DriverArea.sheikhZayed);
    expect(setup.vehicle!.details.type, VehicleType.comfort);
    expect(setup.vehicle!.status, ReviewStatus.rejected);
    expect(setup.vehicle!.rejectReason, 'Wrong plate');
    expect(setup.documents.map((d) => d.kind), DocumentKind.values);
    final id = setup.document(DocumentKind.nationalId);
    expect(id.state, DocumentState.expiring);
    expect(id.expiresOn, DateTime.utc(2027, 1, 7));
    expect(id.daysLeft, 12);
    expect(setup.today, DateTime.utc(2026, 12, 26));
    expect(setup.minAge, 21);
    expect(setup.criminalRecordMonths, 3);
    expect(setup.stage, DriverStage.vehicleProblem);
    expect(setup.documentsInForce, isTrue);
    for (final blocker in ['document_missing', 'document_expired']) {
      final json = setupJson()..['online_blockers'] = [blocker];
      final blocked = await repository({load: (200, json)}).loadSetup();
      expect(blocked.documentsInForce, isFalse, reason: blocker);
    }
  });

  test('reads an application that has only just started', () async {
    final json = setupJson()
      ..addAll({'status': 'draft', 'details': null, 'vehicle': null});
    final setup = await repository({load: (200, json)}).loadSetup();
    expect(setup.details, isNull);
    expect(setup.vehicle, isNull);
    expect(setup.nextStep, SetupStep.details);
  });

  test('sends each change to its own function', () async {
    final answer = (200, setupJson());
    final drivers = repository({
      '/rest/v1/rpc/save_driver_details': answer,
      '/rest/v1/rpc/save_vehicle': answer,
      '/rest/v1/rpc/save_document': answer,
      '/rest/v1/rpc/submit_onboarding': answer,
    });
    Object? body() => jsonDecode(sent.last.body);

    await drivers.saveDetails(
      DriverDetails(
        fullName: 'Karim Mostafa',
        dateOfBirth: DateTime.utc(1994, 3, 14),
        area: DriverArea.nasrCity,
      ),
    );
    expect(body(), {
      'full_name': 'Karim Mostafa',
      'date_of_birth': '1994-03-14',
      'area': 'nasr_city',
    });

    await drivers.saveVehicle(
      const VehicleDetails(
        type: VehicleType.motorbike,
        makeModel: 'Honda CB',
        year: 2020,
        colour: 'Red',
        plate: 'س 12',
      ),
    );
    expect(body(), {
      'type': 'motorbike',
      'make_model': 'Honda CB',
      'year': 2020,
      'colour': 'Red',
      'plate': 'س 12',
    });

    await drivers.saveDocument(
      kind: DocumentKind.drivingLicence,
      frontPath: 'u/front',
      backPath: 'u/back',
      date: DateTime.utc(2028, 5, 4),
    );
    expect(body(), {
      'kind': 'driving_licence',
      'front_path': 'u/front',
      'back_path': 'u/back',
      'document_date': '2028-05-04',
    });

    await drivers.saveDocument(kind: DocumentKind.photo, frontPath: 'u/me');
    expect(body(), {
      'kind': 'photo',
      'front_path': 'u/me',
      'back_path': null,
      'document_date': null,
    });

    await drivers.submit();
    expect(sent.last.url.path, '/rest/v1/rpc/submit_onboarding');
  });

  test('asks for a link, then uploads the photo to it as a JPEG', () async {
    final drivers = repository({
      link: (
        200,
        {'bucket': 'driver-documents', 'path': 'u/file', 'token': 't0k'},
      ),
      upload: (200, {'Key': 'driver-documents/u/file'}),
    });
    final path = await drivers.uploadPhoto(
      DocumentKind.nationalId,
      Uint8List.fromList([1, 2, 3]),
    );
    expect(path, 'u/file');
    expect(jsonDecode(sent.first.body), {
      'action': 'upload',
      'kind': 'national_id',
    });
    expect(sent.last.method, 'PUT');
    expect(sent.last.url.queryParameters['token'], 't0k');
    expect(latin1.decode(sent.last.bodyBytes), contains('image/jpeg'));
  });

  test('names each refusal', () async {
    for (final (code, failure) in [
      ('invalid_name', DriverFailure.nameInvalid),
      ('too_young', DriverFailure.tooYoung),
      ('invalid_date', DriverFailure.dateInvalid),
      ('invalid_year', DriverFailure.yearInvalid),
      ('invalid_plate', DriverFailure.plateInvalid),
      ('document_expired', DriverFailure.documentExpired),
      ('file_missing', DriverFailure.fileMissing),
      ('setup_incomplete', DriverFailure.setupIncomplete),
      ('vehicle_required', DriverFailure.setupIncomplete),
      ('invalid_state', DriverFailure.outOfDate),
      ('rate_limited', DriverFailure.rateLimited),
      ('account_suspended', DriverFailure.suspended),
      ('not_authenticated', DriverFailure.sessionEnded),
      ('something new', DriverFailure.unknown),
    ]) {
      await expectLater(
        repository({load: refused(code)}).loadSetup(),
        throwsA(failure),
        reason: code,
      );
    }
    await expectLater(
      repository({
        load: (401, {'code': 'PGRST303', 'message': 'JWT expired'}),
      }).loadSetup(),
      throwsA(DriverFailure.sessionEnded),
    );
    await expectLater(
      repository({}).loadSetup(),
      throwsA(DriverFailure.network),
    );
  });

  test('names each upload problem', () async {
    final photo = Uint8List(3);
    Future<void> expectFailure(
      Map<String, Reply?> replies,
      DriverFailure failure,
    ) => expectLater(
      repository(replies).uploadPhoto(DocumentKind.nationalId, photo),
      throwsA(failure),
    );
    await expectFailure({}, DriverFailure.network);
    await expectFailure({
      link: (429, {'error': 'rate_limited'}),
    }, DriverFailure.rateLimited);
    await expectFailure({
      link: (409, {'error': 'invalid_state'}),
    }, DriverFailure.outOfDate);
    await expectFailure({
      link: (401, {'msg': 'Invalid JWT'}),
    }, DriverFailure.sessionEnded);
    await expectFailure({
      link: (503, {'error': 'unavailable'}),
    }, DriverFailure.unknown);
    const signed = {
      'bucket': 'driver-documents',
      'path': 'u/file',
      'token': 't',
    };
    await expectFailure({link: (200, signed)}, DriverFailure.network);
    await expectFailure({
      link: (200, signed),
      upload: (
        400,
        {'statusCode': '415', 'message': 'mime type not supported'},
      ),
    }, DriverFailure.unknown);
  });

  test('gives up when no answer comes', () async {
    final client = createSupabaseClient(
      AppConfig.parse(
        environment: AppEnvironment.dev,
        supabaseUrl: 'http://127.0.0.1:54321',
        supabasePublishableKey: 'sb_publishable_example',
      ),
      client: MockClient((_) => Completer<http.Response>().future),
    );
    addTearDown(client.dispose);
    await expectLater(
      SupabaseDriverRepository(
        client,
        patience: const Duration(milliseconds: 50),
      ).loadSetup(),
      throwsA(DriverFailure.network),
    );
  });

  test('an answer it cannot read is an unknown problem', () async {
    final json = setupJson()..['status'] = 'something new';
    await expectLater(
      repository({load: (200, json)}).loadSetup(),
      throwsA(DriverFailure.unknown),
    );
  });
}
