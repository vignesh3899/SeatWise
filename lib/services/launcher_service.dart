import 'package:url_launcher/url_launcher.dart';

import '../models/geo_coord.dart';
import '../utils/journey_share.dart';

/// Opens the phone dialer, maps, SMS and web links through `url_launcher`.
/// Every method returns false instead of throwing when nothing can handle it.
class LauncherService {
  /// Dials [phone] (opens the dialer; the user presses call).
  Future<bool> call(String phone) => _launch(
        Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), '')),
      );

  /// Opens a maps app at [coord]; falls back to openstreetmap.org.
  Future<bool> openDirections(GeoCoord coord, String label) async {
    final geo = Uri.parse(
      'geo:${coord.lat},${coord.lng}?q=${coord.lat},${coord.lng}(${Uri.encodeComponent(label)})',
    );
    if (await _launch(geo)) return true;
    return _launch(Uri.parse(JourneyShare.mapLink(coord)));
  }

  /// Opens the SMS app with [body] for the given [numbers].
  Future<bool> sendSms(List<String> numbers, String body) {
    final to =
        numbers.map((n) => n.replaceAll(RegExp(r'[^0-9+]'), '')).join(',');
    return _launch(Uri.parse('sms:$to?body=${Uri.encodeComponent(body)}'));
  }

  Future<bool> openUrl(String url) => _launch(Uri.parse(url));

  Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
