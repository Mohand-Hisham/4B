import 'account.dart' show tidyText;
import 'driver_setup.dart' show VehicleType;
import 'money.dart';

/// A position on the map, in degrees.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  /// Hides the position, so it can't reach a log by accident.
  @override
  String toString() => 'GeoPoint(hidden)';
}

/// Somewhere to start or to go.
class Place {
  const Place({
    required this.name,
    required this.address,
    required this.point,
    required this.inArea,
    this.id,
  });

  /// The map service's own id, or null.
  final String? id;

  /// Empty for a pin where nothing has a name.
  final String name;

  /// Where [name] is, such as a district and a city. Can be empty.
  final String address;
  final GeoPoint point;

  /// [name] and [address] in one line.
  String get fullAddress => [
    name,
    if (address.isNotEmpty) address,
  ].join(RegExp('[ء-ي]').hasMatch(address) ? '، ' : ', ');

  /// Whether 4B works there. The server decides, and checks again for a price.
  final bool inArea;
}

enum SavedPlaceKind { home, work, other }

class SavedPlace {
  const SavedPlace({
    required this.id,
    required this.kind,
    required this.name,
    required this.place,
  });

  final String id;
  final SavedPlaceKind kind;

  /// The rider's own name for another place. Home and work have none.
  final String? name;

  /// Its whole address is in [Place.name].
  final Place place;
}

/// Tidies the name of a saved place, or returns null if the server would refuse it.
String? tidyPlaceName(String text) =>
    tidyText(text, minLength: 1, maxLength: 40);

/// One vehicle type with its price. The server keeps the price under [quoteId].
class RideOption {
  const RideOption({
    required this.quoteId,
    required this.type,
    required this.fare,
  });

  final String quoteId;
  final VehicleType type;
  final Money fare;
}

/// The prices of one trip, and the way it goes.
class FareQuotes {
  const FareQuotes({
    required this.options,
    required this.route,
    required this.validFor,
  });

  final List<RideOption> options;
  final List<GeoPoint> route;

  /// How long the prices hold, from the moment they arrive.
  final Duration validFor;
}

/// Why a request about places or prices failed. The app translates each one.
enum RideFailure implements Exception {
  pickupOutsideArea,
  destinationOutsideArea,
  placesTooClose,
  noRoute,
  noPrices,
  nameInvalid,
  placeLimit,
  placeNotFound,
  rateLimited,
  suspended,
  sessionEnded,
  network,

  /// The map service or the server can't answer right now.
  unavailable,
  unknown,
}

/// Places and prices, for a rider who plans a trip.
///
/// Every method throws a [RideFailure] when it fails.
abstract interface class RideRepository {
  Future<List<Place>> search(
    String text, {
    required String languageCode,
    GeoPoint? near,
  });

  /// What is at [point]. The answer keeps the point itself.
  Future<Place> describe(GeoPoint point, {required String languageCode});

  Future<List<SavedPlace>> loadSavedPlaces();

  /// Saves home or work again, changes the place with this [id], or adds one.
  Future<List<SavedPlace>> savePlace({
    required SavedPlaceKind kind,
    required Place place,
    String? id,
    String? name,
  });

  Future<List<SavedPlace>> deletePlace(String id);

  Future<FareQuotes> quote({
    required GeoPoint pickup,
    required GeoPoint destination,
  });
}

/// Whether the app may use the phone's location.
enum LocationAccess {
  granted,

  /// Not allowed, and the app may ask.
  denied,

  /// Not allowed, and only the phone's settings can change that.
  blocked,

  /// Turned off for the whole phone.
  serviceOff,
}

class DevicePosition {
  const DevicePosition(this.point, {required this.accuracyM});

  /// Reads what the phone reports. Null when it is too old or too vague to help.
  static DevicePosition? from({
    required GeoPoint point,
    required double accuracyM,
    required Duration age,
  }) =>
      age > const Duration(minutes: 2) || !(accuracyM >= 0 && accuracyM <= 5000)
      ? null
      : DevicePosition(point, accuracyM: accuracyM);

  final GeoPoint point;
  final double accuracyM;

  /// Good enough to suggest as a pickup. A rider can allow only an approximate
  /// location, which can be 2 km wrong.
  bool get isPrecise => accuracyM <= 100;
}

/// The phone's location. It is only read while the app is in use.
abstract interface class DeviceLocation {
  Future<LocationAccess> check();

  /// Asks the person, if the phone still allows asking.
  Future<LocationAccess> request();

  /// Null when the phone can't say in time.
  Future<DevicePosition?> current();

  /// Opens the settings that can change [access].
  Future<void> openSettings(LocationAccess access);
}
