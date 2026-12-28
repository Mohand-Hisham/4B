import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_maps/fourb_maps.dart';

/// Tests replace it, because the real map needs a phone.
final mapViewProvider = Provider<MapViewBuilder>((ref) => fourBMap);
