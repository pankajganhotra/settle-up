import * as admin from "firebase-admin";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions";

const THIRTY_DAYS_MS = 30 * 24 * 60 * 60 * 1000;

/**
 * Hard-delete expenses that have been soft-deleted for >30 days.
 * Soft-delete (setting `deletedAt`) decrements `groups.totalAmount` at the
 * source — we don't touch totals here. Receipts/comments cascade is added
 * in M5 once those collections exist.
 */
export const purgeDeleted = onSchedule(
  { schedule: "0 4 * * *", timeZone: "Etc/UTC" },
  async () => {
    const db = admin.firestore();
    const cutoff = admin.firestore.Timestamp.fromMillis(
      Date.now() - THIRTY_DAYS_MS,
    );

    const snap = await db
      .collection("expenses")
      .where("deletedAt", "<", cutoff)
      .get();

    if (snap.empty) {
      logger.info("[purgeDeleted] nothing to purge");
      return;
    }

    const writer = db.bulkWriter();
    for (const doc of snap.docs) {
      writer.delete(doc.ref);
    }
    await writer.close();

    logger.info(`[purgeDeleted] purged ${snap.size} expense(s)`);
  },
);
