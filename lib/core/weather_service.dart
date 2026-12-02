import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const weatherZipKey = 'weather_zipcode';
const weatherCityKey = 'weather_city_name';
const weatherFahrenheitKey = 'weather_use_fahrenheit';

class WeatherData {
  final String city;
  final double tempC;
  final int weatherCode;
  final String icon;
  final DateTime fetchedAt;

  WeatherData({
    required this.city,
    required this.tempC,
    required this.weatherCode,
    required this.icon,
    required this.fetchedAt,
  });
}

String _weatherCodeToIcon(int code) {
  if (code == 0) return '☀️';
  if (code >= 1 && code <= 1) return '🌤️';
  if (code == 2) return '⛅';
  if (code == 3) return '☁️';
  if (code >= 45 && code <= 48) return '🌫️';
  if (code >= 51 && code <= 67) return '🌧️';
  if (code >= 71 && code <= 77) return '❄️';
  if (code >= 80 && code <= 82) return '🌧️';
  if (code >= 95 && code <= 99) return '🌩️';
  return '🌡️';
}

/// Geocode a US zip code via Open-Meteo's geocoding API.
/// Returns {lat, lon, city} or null on failure.
Future<Map<String, dynamic>?> geocodeZipcode(String zip) async {
  try {
    final resp = await http.get(Uri.parse(
      'https://geocoding-api.open-meteo.com/v1/search?name=$zip&count=1&language=en&format=json',
    ));
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body);
    final results = data['results'] as List?;
    if (results == null || results.isEmpty) return null;
    final r = results[0];
    return {
      'lat': r['latitude'],
      'lon': r['longitude'],
      'city': r['name'] ?? zip,
    };
  } catch (_) {
    return null;
  }
}

/// Looks up an approximate location from the public IP address, trying
/// several free services in turn. Returns null if none of them answer.
Future<Map<String, dynamic>?> _lookupIpLocation() async {
  const services = <String>[
    'https://ipapi.co/json/',
    'https://ipwho.is/',
    'https://get.geojs.io/v1/ip/geo.json',
  ];
  for (final url in services) {
    try {
      final resp = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) continue;
      final data = jsonDecode(resp.body);
      if (data is! Map) continue;
      final lat = double.tryParse(data['latitude'].toString());
      final lon = double.tryParse(data['longitude'].toString());
      if (lat == null || lon == null) continue;
      return {
        'latitude': lat,
        'longitude': lon,
        'city': (data['city'] ?? '').toString(),
        'postal': (data['postal'] ?? '').toString(),
      };
    } catch (_) {
      continue;
    }
  }
  return null;
}

class WeatherNotifier extends StateNotifier<WeatherData?> {
  WeatherNotifier() : super(null) {
    _fetch();
  }

  /// Force a refresh (called after user changes location in settings).
  void refresh() => _fetch();

  Future<void> _fetch() async {
    try {
      double? lat;
      double? lon;
      String city = '';

      // Check if user has set a zipcode in preferences
      final prefs = await SharedPreferences.getInstance();
      final savedZip = prefs.getString(weatherZipKey);

      if (savedZip != null && savedZip.isNotEmpty) {
        final geo = await geocodeZipcode(savedZip);
        if (geo != null) {
          lat = (geo['lat'] as num).toDouble();
          lon = (geo['lon'] as num).toDouble();
          city = prefs.getString(weatherCityKey) ?? geo['city'] as String;
        }
      }

      // Fallback to IP-based geolocation
      if (lat == null || lon == null) {
        final ipLoc = await _lookupIpLocation();
        if (ipLoc == null) throw Exception('ip lookup failed');
        final loc = ipLoc;
        lat = (loc['latitude'] as num).toDouble();
        lon = (loc['longitude'] as num).toDouble();
        city = loc['city'] ?? '';

        // Prefill the saved zipcode/city for settings UI
        final detectedZip = loc['postal'] ?? '';
        if (detectedZip.isNotEmpty && (savedZip == null || savedZip.isEmpty)) {
          await prefs.setString(weatherZipKey, detectedZip);
          await prefs.setString(weatherCityKey, city);
        }
      }

      final wxResp = await http.get(Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lat&longitude=$lon'
        '&current=temperature_2m,weather_code'
        '&temperature_unit=celsius',
      ));
      if (wxResp.statusCode != 200) throw Exception('weather status');
      final wx = jsonDecode(wxResp.body);
      final current = wx['current'];
      final temp = (current['temperature_2m'] as num).toDouble();
      final code = (current['weather_code'] as num).toInt();

      state = WeatherData(
        city: city,
        tempC: temp,
        weatherCode: code,
        icon: _weatherCodeToIcon(code),
        fetchedAt: DateTime.now(),
      );
    } catch (_) {
      // Fail silently — widget will show clock only
    }

    // Refresh every 30 minutes
    Future.delayed(const Duration(minutes: 30), _fetch);
  }
}

/// Whether temperatures are shown in Fahrenheit (default: Celsius).
class WeatherUnitNotifier extends StateNotifier<bool> {
  WeatherUnitNotifier() : super(false) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = prefs.getBool(weatherFahrenheitKey) ?? false;
  }

  Future<void> setFahrenheit(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(weatherFahrenheitKey, value);
    if (mounted) state = value;
  }
}

final weatherUseFahrenheitProvider =
    StateNotifierProvider<WeatherUnitNotifier, bool>((ref) {
  return WeatherUnitNotifier();
});

final weatherProvider =
    StateNotifierProvider<WeatherNotifier, WeatherData?>((ref) {
  return WeatherNotifier();
});
