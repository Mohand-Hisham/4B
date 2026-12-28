import 'dart:async';
import 'dart:typed_data';

import 'package:fourb_domain/fourb_domain.dart';

/// An application with everything filled in. The last days are 30 November 2027.
DriverSetup testSetup({
  DriverStatus status = DriverStatus.approved,
  bool details = true,
  bool vehicle = true,
  ReviewStatus vehicleStatus = ReviewStatus.approved,
  String? vehicleRejectReason,
  DocumentState state = DocumentState.approved,
  Map<DocumentKind, DriverDocument> documents = const {},
  String? reviewNote,
  String? approvedAt,
  bool documentsInForce = true,
}) {
  final all = [
    for (final kind in DocumentKind.values)
      documents[kind] ??
          DriverDocument(
            kind: kind,
            state: state,
            changedOn: state == DocumentState.missing
                ? null
                : DateTime.utc(2026, 12, 26),
            expiresOn:
                kind == DocumentKind.photo || state == DocumentState.missing
                ? null
                : DateTime.utc(2027, 11, 30),
            daysLeft:
                kind == DocumentKind.photo || state == DocumentState.missing
                ? null
                : 339,
          ),
  ];
  return DriverSetup(
    status: status,
    details: details
        ? DriverDetails(
            fullName: 'Karim Mostafa Ali',
            dateOfBirth: DateTime.utc(1994, 3, 14),
            area: DriverArea.maadi,
          )
        : null,
    vehicle: vehicle
        ? DriverVehicle(
            details: const VehicleDetails(
              type: VehicleType.economy,
              makeModel: 'Toyota Corolla',
              year: 2019,
              colour: 'White',
              plate: 'س ن ق 4826',
            ),
            status: vehicleStatus,
            rejectReason: vehicleRejectReason,
          )
        : null,
    documents: all,
    readyToSubmit:
        details &&
        vehicle &&
        vehicleStatus != ReviewStatus.rejected &&
        !all.any((document) => document.isProblem),
    documentsInForce: documentsInForce,
    today: DateTime.utc(2026, 12, 26),
    minAge: 21,
    criminalRecordMonths: 3,
    reviewNote: reviewNote,
    approvedAt: approvedAt,
  );
}

/// Behaves like the server for one driver.
class FakeDriverRepository implements DriverRepository {
  FakeDriverRepository([DriverSetup? setup]) : setup = setup ?? testSetup();

  /// Someone who has just registered.
  FakeDriverRepository.started()
    : this(
        testSetup(
          status: DriverStatus.draft,
          details: false,
          vehicle: false,
          state: DocumentState.missing,
        ),
      );

  DriverSetup setup;

  /// Thrown by the next call, once.
  DriverFailure? nextFailure;

  /// While set, calls wait for it.
  Completer<void>? hold;
  final calls = <String>[];
  DriverDetails? sentDetails;
  VehicleDetails? sentVehicle;

  Future<void> _call(String name) async {
    calls.add(name);
    await hold?.future;
    final failure = nextFailure;
    nextFailure = null;
    if (failure != null) throw failure;
  }

  DriverSetup _change({
    DriverStatus? status,
    DriverDetails? details,
    DriverVehicle? vehicle,
    DriverDocument? document,
  }) {
    final documents = [
      for (final old in setup.documents)
        old.kind == document?.kind ? document! : old,
    ];
    final newDetails = details ?? setup.details;
    final newVehicle = vehicle ?? setup.vehicle;
    return setup = DriverSetup(
      status: status ?? setup.status,
      details: newDetails,
      vehicle: newVehicle,
      documents: documents,
      readyToSubmit:
          newDetails != null &&
          newVehicle != null &&
          newVehicle.status != ReviewStatus.rejected &&
          !documents.any((document) => document.isProblem),
      documentsInForce:
          setup.documentsInForce &&
          (document == null || !setup.document(document.kind).isProblem),
      today: setup.today,
      minAge: setup.minAge,
      criminalRecordMonths: setup.criminalRecordMonths,
      approvedAt: setup.approvedAt,
    );
  }

  @override
  Future<DriverSetup> loadSetup() async {
    await _call('loadSetup');
    return setup;
  }

  @override
  Future<DriverSetup> saveDetails(DriverDetails details) async {
    await _call('saveDetails');
    sentDetails = details;
    return _change(details: details);
  }

  @override
  Future<DriverSetup> saveVehicle(VehicleDetails vehicle) async {
    await _call('saveVehicle');
    sentVehicle = vehicle;
    return _change(
      vehicle: DriverVehicle(details: vehicle, status: ReviewStatus.pending),
    );
  }

  @override
  Future<String> uploadPhoto(DocumentKind kind, Uint8List jpeg) async {
    await _call('uploadPhoto ${kind.code}');
    return 'file-${calls.length}';
  }

  @override
  Future<DriverSetup> saveDocument({
    required DocumentKind kind,
    required String frontPath,
    String? backPath,
    DateTime? date,
  }) async {
    await _call(
      'saveDocument ${kind.code} $frontPath $backPath '
      '${date == null ? null : isoDate(date)}',
    );
    return _change(
      document: DriverDocument(
        kind: kind,
        state: DocumentState.pending,
        changedOn: setup.today,
        expiresOn: date,
      ),
    );
  }

  @override
  Future<DriverSetup> submit() async {
    await _call('submit');
    return _change(status: DriverStatus.submitted);
  }
}
