import '../config/env.dart';
import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/ttl_cache.dart';
import '../models/geo_coord.dart';
import 'api_client.dart';
import 'opencellid_parser.dart';
import 'server_proxy.dart';

/// Client for OpenCelliD, a crowd-sourced database of cell-tower locations.
///
/// It reports how many towers are *on record* inside a small box; it is NOT a
/// signal-strength or operator coverage map, and rural areas are often poorly
/// mapped. A free API key is required (`OPENCELLID_API_KEY` in `.env`) and the
/// free tier has daily request limits, so results are cached for 24 hours.
class OpenCellIdService {
  OpenCellIdService(this._client, {ServerProxy? proxy})
      : _proxy = proxy,
        _cache = TtlCache<String, int>(
          ttl: AppConstants.coverageCacheTtl,
          maxEntries: 200,
        );

  final ApiClient _client;
  final ServerProxy? _proxy;
  final TtlCache<String, int> _cache;

  /// True when a key is available locally (debug) or the proxy is in use.
  bool get isConfigured => Env.towersAvailable;

  /// Number of tower records in a box of ±[halfSideDegrees] around [center].
  Future<int> countTowersAround(
    GeoCoord center, {
    double halfSideDegrees = AppConstants.coverageBoxHalfSideDegrees,
  }) async {
    if (!isConfigured) {
      throw ApiException('OpenCelliD API key is not configured.');
    }

    final cacheKey =
        '${center.lat.toStringAsFixed(2)},${center.lng.toStringAsFixed(2)}';
    return _cache.getOrLoad(cacheKey, () async {
      final h = halfSideDegrees.clamp(0.0, 0.008).toDouble();
      final bbox = [
        center.lat - h,
        center.lng - h,
        center.lat + h,
        center.lng + h,
      ].map((v) => v.toStringAsFixed(5)).join(',');

      final uri =
          Uri.parse('${AppConstants.openCellIdBaseUrl}/cell/getInAreaSize')
              .replace(
        queryParameters: {
          'key': Env.openCellIdApiKey,
          'BBOX': bbox,
          'format': 'json',
        },
      );

      final json = await _client.getJson(uri, retries: 1);
      return OpenCellIdParser.count(json);
    });
  }
}
