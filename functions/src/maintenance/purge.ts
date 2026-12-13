/** The slice of Firestore the purge job needs (small so it is testable). */
export interface PurgeStore {
  /** Deletes up to [limit] documents in [collection] expiring before [before]. */
  deleteExpired(collection: string, before: Date, limit: number): Promise<number>;
}

export const PURGE_COLLECTIONS = ['route_reports', 'stop_crowd_reports', 'report_flags'];

/**
 * Deletes expired temporary community data. This runs daily so old reports are
 * ALWAYS removed, even if the optional Firestore TTL policy was never enabled.
 */
export async function purgeExpired(
  store: PurgeStore,
  now: Date,
  batchSize = 400,
  maxBatchesPerCollection = 50
): Promise<Record<string, number>> {
  const deleted: Record<string, number> = {};
  for (const collection of PURGE_COLLECTIONS) {
    let total = 0;
    for (let i = 0; i < maxBatchesPerCollection; i++) {
      const n = await store.deleteExpired(collection, now, batchSize);
      total += n;
      if (n < batchSize) break;
    }
    deleted[collection] = total;
  }
  return deleted;
}

export function firestorePurgeStore(db: FirebaseFirestore.Firestore): PurgeStore {
  return {
    async deleteExpired(collection, before, limit) {
      const snap = await db
        .collection(collection)
        .where('expireAt', '<', before)
        .limit(limit)
        .get();
      if (snap.empty) return 0;
      const batch = db.batch();
      snap.docs.forEach((d) => batch.delete(d.ref));
      await batch.commit();
      return snap.size;
    },
  };
}
