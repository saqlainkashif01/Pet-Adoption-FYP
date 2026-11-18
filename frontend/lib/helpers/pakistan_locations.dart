import 'package:latlong2/latlong.dart';

const pakistanCities = <String, LatLng>{
  'Lahore': LatLng(31.5204, 74.3587),
  'Karachi': LatLng(24.8607, 67.0011),
  'Islamabad': LatLng(33.6844, 73.0479),
  'Rawalpindi': LatLng(33.5651, 73.0169),
  'Faisalabad': LatLng(31.4504, 73.1350),
  'Multan': LatLng(30.1575, 71.5249),
  'Peshawar': LatLng(34.0151, 71.5249),
  'Quetta': LatLng(30.1798, 66.9750),
  'Hyderabad': LatLng(25.3960, 68.3578),
  'Sialkot': LatLng(32.4945, 74.5229),
  'Gujranwala': LatLng(32.1877, 74.1945),
  'Bahawalpur': LatLng(29.3956, 71.6836),
  'Sukkur': LatLng(27.7052, 68.8574),
  'Abbottabad': LatLng(34.1688, 73.2215),
  'Muzaffarabad': LatLng(34.3700, 73.4711),
  'Gilgit': LatLng(35.9208, 74.3144),
};
bool validCoordinates(double lat, double lon) =>
    lat.isFinite && lon.isFinite && lat.abs() <= 90 && lon.abs() <= 180;
String coordinateLabel(LatLng point) =>
    '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
