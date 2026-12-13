import * as admin from 'firebase-admin';

import {CommunityStore, FlagOutcome} from '../community/reports';
import {CrowdReportDoc, ReportKind, RouteReportDoc} from '../community/validation';
import {UserDataStore} from '../account/deleteAccount';
import {EventMap, RateLimitStore} from '../security/rateLimit';

const COLLECTIONS: Record<ReportKind, string> = {
  route: 'route_reports',
  crowd: 'stop_crowd_reports',
};
const BATCH = 400;

export class FirestoreRateLimitStore implements RateLimitStore {
  constructor(private readonly db: admin.firestore.Firestore) {}

  transact<T>(
    uid: string,
    fn: (events: EventMap) => {next: EventMap | null; result: T}
  ): Promise<T> {
    const ref = this.db.collection('rate_limits').doc(uid);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const events = (snap.data()?.events ?? {}) as EventMap;
      const {next, result} = fn(events);
      if (next) tx.set(ref, {events: next});
      return result;
    });
  }
}

export class FirestoreCommunityStore implements CommunityStore {
  constructor(private readonly db: admin.firestore.Firestore) {}

  async putRouteReport(id: string, doc: RouteReportDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.route).doc(id).set(doc);
  }

  async putCrowdReport(id: string, doc: CrowdReportDoc): Promise<void> {
    await this.db.collection(COLLECTIONS.crowd).doc(id).set(doc);
  }

  async addOwnerRef(uid: string, kind: ReportKind, id: string): Promise<void> {
    await this.db
      .collection('report_owners')
      .doc(uid)
      .set({[kind]: admin.firestore.FieldValue.arrayUnion(id)}, {merge: true});
  }

  flag(
    kind: ReportKind,
    reportId: string,
    flagId: string,
    expireAt: Date
  ): Promise<FlagOutcome> {
    const reportRef = this.db.collection(COLLECTIONS[kind]).doc(reportId);
    const flagRef = this.db.collection('report_flags').doc(flagId);
    return this.db.runTransaction(async (tx) => {
      const [report, flag] = await Promise.all([tx.get(reportRef), tx.get(flagRef)]);
      if (!report.exists) return 'missing' as const;
      if (flag.exists) return 'duplicate' as const;
      tx.set(flagRef, {kind, reportId, createdAt: new Date(), expireAt});
      tx.update(reportRef, {flagCount: admin.firestore.FieldValue.increment(1)});
      return 'flagged' as const;
    });
  }
}

export class FirestoreUserDataStore implements UserDataStore {
  constructor(private readonly db: admin.firestore.Firestore) {}

  async deleteByUser(collection: 'journeys' | 'feedback', uid: string): Promise<number> {
    let total = 0;
    for (;;) {
      const snap = await this.db
        .collection(collection)
        .where('userId', '==', uid)
        .limit(BATCH)
        .get();
      if (snap.empty) return total;
      const batch = this.db.batch();
      snap.docs.forEach((d) => batch.delete(d.ref));
      await batch.commit();
      total += snap.size;
    }
  }

  async deleteUserDocument(uid: string): Promise<void> {
    await this.db.recursiveDelete(this.db.collection('users').doc(uid));
  }

  async getOwnerRefs(uid: string): Promise<Record<ReportKind, string[]>> {
    const data = (await this.db.collection('report_owners').doc(uid).get()).data();
    return {
      route: Array.isArray(data?.route) ? (data.route as string[]) : [],
      crowd: Array.isArray(data?.crowd) ? (data.crowd as string[]) : [],
    };
  }

  async deleteReports(kind: ReportKind, ids: string[]): Promise<number> {
    for (let i = 0; i < ids.length; i += BATCH) {
      const batch = this.db.batch();
      ids.slice(i, i + BATCH).forEach((id) =>
        batch.delete(this.db.collection(COLLECTIONS[kind]).doc(id))
      );
      await batch.commit();
    }
    return ids.length;
  }

  async deleteOwnerRefs(uid: string): Promise<void> {
    await this.db.collection('report_owners').doc(uid).delete();
  }

  async deleteRateLimits(uid: string): Promise<void> {
    await this.db.collection('rate_limits').doc(uid).delete();
  }

  async deleteAuthUser(uid: string): Promise<void> {
    try {
      await admin.auth().deleteUser(uid);
    } catch (e) {
      if ((e as {code?: string}).code !== 'auth/user-not-found') throw e;
    }
  }
}
