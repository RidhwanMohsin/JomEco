import 'package:url_launcher/url_launcher.dart';

/// Apps that can drive the user to a station.
enum NavigationApp {
  waze('Waze'),
  googleMaps('Google Maps'),

  /// Google Maps in the browser, for phones with neither app.
  browser('Google Maps in browser');

  const NavigationApp(this.label);

  final String label;
}

/// Opens turn-by-turn directions to a point in another app.
abstract interface class DirectionsService {
  /// Navigation apps installed on this phone, best first. Never empty: with
  /// no app it returns [NavigationApp.browser].
  Future<List<NavigationApp>> availableApps();

  /// Starts directions to [latitude], [longitude]. False when nothing opened.
  Future<bool> open(NavigationApp app, double latitude, double longitude);
}

/// The link that starts driving directions in [app].
Uri directionsUri(NavigationApp app, double latitude, double longitude) {
  final point =
      '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
  return switch (app) {
    NavigationApp.waze => Uri.https('waze.com', '/ul', {
      'll': point,
      'navigate': 'yes',
    }),
    NavigationApp.googleMaps || NavigationApp.browser => Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        'destination': point,
        'travelmode': 'driving',
        if (app == NavigationApp.googleMaps) 'dir_action': 'navigate',
      },
    ),
  };
}

/// Uses url_launcher. Installed apps are found through their own link
/// schemes, which `AndroidManifest.xml` declares under `<queries>`.
class LauncherDirectionsService implements DirectionsService {
  const LauncherDirectionsService();

  static final Uri _wazeProbe = Uri.parse('waze://');
  static final Uri _googleMapsProbe = Uri.parse('google.navigation:q=0,0');

  @override
  Future<List<NavigationApp>> availableApps() async {
    final apps = [
      if (await _installed(_wazeProbe)) NavigationApp.waze,
      if (await _installed(_googleMapsProbe)) NavigationApp.googleMaps,
    ];
    return apps.isEmpty ? const [NavigationApp.browser] : apps;
  }

  static Future<bool> _installed(Uri probe) async {
    try {
      return await canLaunchUrl(probe);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> open(
    NavigationApp app,
    double latitude,
    double longitude,
  ) async {
    try {
      return await launchUrl(
        directionsUri(app, latitude, longitude),
        mode: app == NavigationApp.browser
            ? LaunchMode.externalApplication
            : LaunchMode.externalNonBrowserApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
