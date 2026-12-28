import 'dart:typed_data';

import 'package:fourb_domain/fourb_domain.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseDriverRepository implements DriverRepository {
  SupabaseDriverRepository(
    this._client, {
    this.patience = const Duration(seconds: 90),
  });

  final SupabaseClient _client;

  /// Long enough for a photo on a slow connection. The form can't be left while
  /// it waits, so it mustn't wait forever.
  final Duration patience;

  @override
  Future<DriverSetup> loadSetup() => _call('get_driver_setup');

  @override
  Future<DriverSetup> saveDetails(DriverDetails details) =>
      _call('save_driver_details', {
        'full_name': details.fullName,
        'date_of_birth': isoDate(details.dateOfBirth),
        'area': details.area.code,
      });

  @override
  Future<DriverSetup> saveVehicle(VehicleDetails vehicle) =>
      _call('save_vehicle', {
        'type': vehicle.type.name,
        'make_model': vehicle.makeModel,
        'year': vehicle.year,
        'colour': vehicle.colour,
        'plate': vehicle.plate,
      });

  @override
  Future<String> uploadPhoto(DocumentKind kind, Uint8List jpeg) =>
      _guard(() async {
        final response = await _client.functions.invoke(
          'document-url',
          body: {'action': 'upload', 'kind': kind.code},
        );
        final link = response.data as Map<String, dynamic>;
        final path = link['path'] as String;
        await _client.storage
            .from(link['bucket'] as String)
            .uploadBinaryToSignedUrl(
              path,
              link['token'] as String,
              jpeg,
              const FileOptions(contentType: 'image/jpeg'),
            );
        return path;
      });

  @override
  Future<DriverSetup> saveDocument({
    required DocumentKind kind,
    required String frontPath,
    String? backPath,
    DateTime? date,
  }) => _call('save_document', {
    'kind': kind.code,
    'front_path': frontPath,
    'back_path': backPath,
    'document_date': date == null ? null : isoDate(date),
  });

  @override
  Future<DriverSetup> submit() => _call('submit_onboarding');

  Future<DriverSetup> _call(
    String function, [
    Map<String, dynamic>? parameters,
  ]) => _guard(
    () async => _setup(
      await _client.rpc<Map<String, dynamic>>(function, params: parameters),
    ),
  );

  /// Turns every error into a [DriverFailure], and never keeps the original
  /// text, which can contain an address, a path or a token.
  Future<T> _guard<T>(Future<T> Function() action) async {
    final DriverFailure failure;
    try {
      return await action().timeout(patience);
    } on PostgrestException catch (error) {
      // PGRST3xx: the access token was refused.
      failure = error.code?.startsWith('PGRST3') ?? false
          ? DriverFailure.sessionEnded
          : _failure(error.message);
    } on FunctionException catch (error) {
      failure = switch (error) {
        FunctionsFetchException() => DriverFailure.network,
        FunctionException(status: 401) => DriverFailure.sessionEnded,
        FunctionException(details: {'error': final String code}) => _failure(
          code,
        ),
        _ => DriverFailure.unknown,
      };
    } on StorageException catch (error) {
      // Without a numeric status, no answer arrived at all.
      failure = int.tryParse(error.statusCode ?? '') == null
          ? DriverFailure.network
          : DriverFailure.unknown;
    } on AuthRetryableFetchException {
      failure = DriverFailure.network;
    } on AuthException {
      failure = DriverFailure.sessionEnded;
    } on FormatException {
      failure = DriverFailure.unknown;
    } on Exception {
      failure = DriverFailure.network;
      // ignore: avoid_catching_errors, an answer with another shape than expected
    } on Error {
      failure = DriverFailure.unknown;
    }
    if (failure == DriverFailure.sessionEnded) {
      try {
        // The app then shows the sign-in screen.
        await _client.auth.signOut();
      } on AuthException {
        // Already ended. This device is signed out either way.
      }
    }
    throw failure;
  }

  static DriverFailure _failure(String code) => switch (code) {
    'invalid_name' => DriverFailure.nameInvalid,
    'too_young' => DriverFailure.tooYoung,
    'invalid_date' => DriverFailure.dateInvalid,
    'invalid_year' => DriverFailure.yearInvalid,
    'invalid_plate' => DriverFailure.plateInvalid,
    'document_expired' => DriverFailure.documentExpired,
    'file_missing' => DriverFailure.fileMissing,
    'setup_incomplete' || 'vehicle_required' => DriverFailure.setupIncomplete,
    'invalid_state' => DriverFailure.outOfDate,
    'rate_limited' => DriverFailure.rateLimited,
    'account_suspended' => DriverFailure.suspended,
    'not_authenticated' => DriverFailure.sessionEnded,
    _ => DriverFailure.unknown,
  };

  static DriverSetup _setup(Map<String, dynamic> json) => DriverSetup(
    status: DriverStatus.values.byName(json['status'] as String),
    details: switch (json['details']) {
      final Map<String, dynamic> details => DriverDetails(
        fullName: details['full_name'] as String,
        dateOfBirth: _date(details['date_of_birth'])!,
        area: DriverArea.values.firstWhere(
          (area) => area.code == details['area'],
        ),
      ),
      _ => null,
    },
    vehicle: switch (json['vehicle']) {
      final Map<String, dynamic> vehicle => DriverVehicle(
        details: VehicleDetails(
          type: VehicleType.values.byName(vehicle['type'] as String),
          makeModel: vehicle['make_model'] as String,
          year: vehicle['year'] as int,
          colour: vehicle['colour'] as String,
          plate: vehicle['plate'] as String,
        ),
        status: ReviewStatus.values.byName(vehicle['status'] as String),
        rejectReason: vehicle['reject_reason'] as String?,
      ),
      _ => null,
    },
    documents: [
      for (final document
          in (json['documents'] as List).cast<Map<String, dynamic>>())
        DriverDocument(
          kind: DocumentKind.values.firstWhere(
            (kind) => kind.code == document['kind'],
          ),
          state: DocumentState.values.byName(document['state'] as String),
          rejectReason: document['reject_reason'] as String?,
          expiresOn: _date(document['expires_on']),
          changedOn: _date(document['changed_on']),
          daysLeft: document['days_left'] as int?,
        ),
    ],
    readyToSubmit: json['ready_to_submit'] as bool,
    documentsInForce: !(json['online_blockers'] as List).any(
      const {'document_missing', 'document_expired'}.contains,
    ),
    today: _date(json['today'])!,
    minAge: json['min_age'] as int,
    criminalRecordMonths: json['criminal_record_months'] as int,
    reviewNote: json['review_note'] as String?,
    approvedAt: json['approved_at'] as String?,
  );

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse('${value}T00:00:00Z');
}
