import 'dart:math' as math;

/// Kaaba coordinates (Makkah), decimal degrees.
const double kaabaLat = 21.4225;
const double kaabaLon = 39.8262;

/// Earth radius in km for Haversine.
const double earthRadiusKm = 6371.0;

/// Distance in km between two points (Haversine).
double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  final dLat = _toRad(lat2 - lat1);
  final dLon = _toRad(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRad(lat1)) *
          math.cos(_toRad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

/// Bearing from (lat1, lon1) to (lat2, lon2) in degrees 0–360 (North = 0).
double bearingDegrees(double lat1, double lon1, double lat2, double lon2) {
  final lat1R = _toRad(lat1);
  final lat2R = _toRad(lat2);
  final dLon = _toRad(lon2 - lon1);
  final y = math.sin(dLon) * math.cos(lat2R);
  final x =
      math.cos(lat1R) * math.sin(lat2R) -
      math.sin(lat1R) * math.cos(lat2R) * math.cos(dLon);
  final bearing = math.atan2(y, x);
  return (_toDeg(bearing) + 360) % 360;
}

/// Angle from device heading to Qiblah: rotate needle by this (degrees).
/// heading = device compass 0–360, bearingToMakkah = bearing to Kaaba.
/// Result in -180..180 for UI (positive = turn right, negative = turn left).
double angleToQiblah(double deviceHeadingDeg, double bearingToMakkahDeg) {
  double angle = bearingToMakkahDeg - deviceHeadingDeg;
  while (angle > 180) angle -= 360;
  while (angle < -180) angle += 360;
  return angle;
}

double _toRad(double deg) => deg * math.pi / 180;
double _toDeg(double rad) => rad * 180 / math.pi;
