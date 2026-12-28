import 'package:fourb_domain/fourb_domain.dart';
import 'package:test/test.dart';

final _allApproved = {
  for (final kind in DocumentKind.values) kind: DocumentState.approved,
};

DriverSetup setup({
  DriverStatus status = DriverStatus.draft,
  bool details = true,
  ReviewStatus? vehicle = ReviewStatus.pending,
  Map<DocumentKind, DocumentState>? documents,
  bool documentsInForce = true,
}) => DriverSetup(
  status: status,
  documentsInForce: documentsInForce,
  details: details
      ? DriverDetails(
          fullName: 'Karim Mostafa Ali',
          dateOfBirth: DateTime.utc(1994, 3, 14),
          area: DriverArea.maadi,
        )
      : null,
  vehicle: vehicle == null
      ? null
      : DriverVehicle(
          details: const VehicleDetails(
            type: VehicleType.economy,
            makeModel: 'Toyota Corolla',
            year: 2019,
            colour: 'White',
            plate: 'س ن ق 4826',
          ),
          status: vehicle,
        ),
  documents: [
    for (final kind in DocumentKind.values)
      DriverDocument(
        kind: kind,
        state: (documents ?? _allApproved)[kind] ?? DocumentState.missing,
      ),
  ],
  readyToSubmit: false,
  today: DateTime.utc(2026, 12, 26),
  minAge: 21,
  criminalRecordMonths: 3,
);

void main() {
  test('reads a plate typed in any common way', () {
    for (final typed in [
      'س ن ق 4826',
      'سنق4826',
      '4826 سنق',
      'س ن ق ٤٨٢٦',
      ' س-ن-ق  4826 ',
    ]) {
      expect(tidyPlate(typed), 'س ن ق 4826', reason: typed);
    }
    expect(tidyPlate('أهى 12'), tidyPlate('ا ه ي 12'));
    for (final wrong in [
      '',
      '4826',
      'س ن ق',
      'ABC 123',
      'س4ن8',
      'سنقف 1',
      'س 12345',
      'سـ 12',
    ]) {
      expect(tidyPlate(wrong), isNull, reason: wrong);
    }
  });

  test('a full name has at least two words', () {
    expect(tidyFullName('  Karim   Mostafa '), 'Karim Mostafa');
    for (final wrong in [
      '',
      'Karim',
      'K A',
      '123 456',
      'Karim \u202EAli',
      'K ${'a' * 100}',
    ]) {
      expect(tidyFullName(wrong), isNull, reason: wrong);
    }
  });

  test('knows the last birthday that is old enough', () {
    expect(
      latestBirthDate(DateTime.utc(2026, 12, 26), 21),
      DateTime.utc(2005, 12, 26),
    );
    // 29 February turns into 28 February, as it does in Postgres.
    expect(
      latestBirthDate(DateTime.utc(2028, 2, 29), 21),
      DateTime.utc(2007, 2, 28),
    );
  });

  test('goes back by whole months, like the server', () {
    expect(
      monthsBefore(DateTime.utc(2026, 5, 31), 3),
      DateTime.utc(2026, 2, 28),
    );
    expect(
      monthsBefore(DateTime.utc(2026, 1, 15), 3),
      DateTime.utc(2025, 10, 15),
    );
  });

  test('writes dates without a time', () {
    expect(isoDate(DateTime.utc(2027, 3, 4)), '2027-03-04');
  });

  test('the next step is the first one that is not finished', () {
    expect(setup(details: false, vehicle: null).nextStep, SetupStep.details);
    expect(setup(vehicle: null).nextStep, SetupStep.vehicle);
    expect(setup(vehicle: ReviewStatus.rejected).nextStep, SetupStep.vehicle);
    expect(setup().nextStep, SetupStep.documents);
  });

  test('shows the stage for each status', () {
    DriverStage stage(
      DriverStatus status, {
      ReviewStatus vehicle = ReviewStatus.approved,
      DocumentState licence = DocumentState.approved,
      bool inForce = true,
    }) => setup(
      status: status,
      documentsInForce: inForce,
      vehicle: vehicle,
      documents: {..._allApproved, DocumentKind.drivingLicence: licence},
    ).stage;

    expect(stage(DriverStatus.draft), DriverStage.setup);
    expect(stage(DriverStatus.rejected), DriverStage.rejected);
    expect(stage(DriverStatus.suspended), DriverStage.suspended);

    expect(stage(DriverStatus.submitted), DriverStage.inReview);
    expect(
      stage(DriverStatus.submitted, licence: DocumentState.pending),
      DriverStage.inReview,
    );
    expect(
      stage(DriverStatus.submitted, licence: DocumentState.rejected),
      DriverStage.documentProblem,
    );
    expect(
      stage(DriverStatus.submitted, vehicle: ReviewStatus.rejected),
      DriverStage.vehicleProblem,
    );

    expect(stage(DriverStatus.approved), DriverStage.approved);
    expect(
      stage(DriverStatus.approved, licence: DocumentState.expiring),
      DriverStage.approved,
    );
    expect(
      stage(DriverStatus.approved, vehicle: ReviewStatus.pending),
      DriverStage.vehicleInReview,
    );
    expect(
      stage(DriverStatus.approved, vehicle: ReviewStatus.rejected),
      DriverStage.vehicleProblem,
    );
    // A replacement waits. The earlier document decides whether that matters.
    expect(
      stage(DriverStatus.approved, licence: DocumentState.pending),
      DriverStage.approved,
    );
    expect(
      stage(
        DriverStatus.approved,
        licence: DocumentState.pending,
        inForce: false,
      ),
      DriverStage.documentInReview,
    );
    for (final problem in [
      DocumentState.expired,
      DocumentState.missing,
      DocumentState.rejected,
    ]) {
      expect(
        stage(DriverStatus.approved, licence: problem),
        DriverStage.documentProblem,
        reason: '$problem',
      );
    }
  });

  test('names never appear in logs', () {
    expect('${setup().details}', isNot(contains('Karim')));
  });
}
