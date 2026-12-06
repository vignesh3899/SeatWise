import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore cannot run a 2-D range query, so community reports carry a coarse
/// grid `cellId` (see `RouteMath.cellId`). To read a whole route we query the
/// cells it crosses with `whereIn`, which Firestore limits to 30 values per
/// query, so the cells are split into chunks and queried in parallel.
///
/// Needs the composite index (`cellId` asc, `createdAt` asc) declared in
/// firestore.indexes.json for each reports collection.
Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> queryReportsByCells(
  FirebaseFirestore firestore, {
  required String collection,
  required Set<String> cells,
  required DateTime since,
  int perQueryLimit = 300,
}) async {
  if (cells.isEmpty) return const [];

  final list = cells.toList();
  final queries = <Future<QuerySnapshot<Map<String, dynamic>>>>[];
  for (var i = 0; i < list.length; i += 30) {
    final chunk = list.sublist(i, math.min(i + 30, list.length));
    queries.add(
      firestore
          .collection(collection)
          .where('cellId', whereIn: chunk)
          .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
          .limit(perQueryLimit)
          .get(),
    );
  }

  final snapshots = await Future.wait(queries);
  return [for (final s in snapshots) ...s.docs];
}

/// Reads a Firestore timestamp field as a [DateTime]. A document that was just
/// written locally has no server time yet, so fall back to [fallback].
DateTime timestampOr(Object? value, DateTime fallback) =>
    value is Timestamp ? value.toDate() : fallback;
