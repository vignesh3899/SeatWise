import '../core/exceptions.dart';

/// Parses OpenCelliD `cell/getInAreaSize` responses. Pure, so it is unit-tested.
class OpenCellIdParser {
  OpenCellIdParser._();

  /// Extracts the tower count; throws [ApiException] for an error payload and
  /// [ParseException] for anything unrecognised.
  static int count(dynamic json) {
    if (json is Map<String, dynamic>) {
      final count = json['count'];
      if (count is num) return count.toInt();
      final error =
          json['error'] ?? json['err'] ?? json['message'] ?? json['msg'];
      if (error != null) throw ApiException('OpenCelliD: $error');
    }
    if (json is num) return json.toInt();
    throw ParseException('Unexpected OpenCelliD response.');
  }
}
