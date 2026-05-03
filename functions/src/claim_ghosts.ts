import * as admin from "firebase-admin";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";

/**
 * Rewrites every reference to a ghost user when the real user with the same
 * phone number signs up. Triggered on `users/{uid}` create — the auth flow
 * writes the AppUser doc immediately after sign-in.
 */
export const onUserCreatedClaimGhosts = onDocumentCreated(
  "users/{uid}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const newUser = snap.data();
    if (!newUser) return;
    // Trigger fires on real-user creation only; ghosts live in /ghosts/.
    const countryCode = (newUser.countryCode as string | undefined)?.trim();
    const phone = (newUser.phoneNumber as string | undefined)?.trim();
    if (!countryCode || !phone) return;
    const newUid = event.params.uid;
    const actorName = (newUser.name as string | undefined) ?? "User";
    await runClaim(newUid, countryCode, phone, actorName);
  }
);

/**
 * Manual rerun — useful if a user signs up before their AppUser doc is written
 * (rare race) or for an admin tool. Caller must be authenticated; only claims
 * ghosts whose phone matches the caller.
 */
export const claimGhostsByPhone = onCall(async (req) => {
  const uid = req.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in required.");
  const userDoc = await admin.firestore().doc(`users/${uid}`).get();
  const userData = userDoc.data();
  const countryCode = (userData?.countryCode as string | undefined)?.trim();
  const phone = (userData?.phoneNumber as string | undefined)?.trim();
  if (!countryCode || !phone) {
    throw new HttpsError("failed-precondition", "No phone on profile.");
  }
  const actorName = (userData?.name as string | undefined) ?? "User";
  const result = await runClaim(uid, countryCode, phone, actorName);
  return result;
});

async function runClaim(
  newUid: string,
  countryCode: string,
  phone: string,
  actorName: string
) {
  const db = admin.firestore();

  const ghostSnap = await db
    .collection("ghosts")
    .where("countryCode", "==", countryCode)
    .where("phoneNumber", "==", phone)
    .get();

  if (ghostSnap.empty) {
    logger.info(`[claimGhosts] no ghosts for phone=${phone}`);
    return { rewrites: 0, ghosts: 0 };
  }

  let rewrites = 0;
  let ghostCount = 0;

  for (const ghostDoc of ghostSnap.docs) {
    const ghostUid = ghostDoc.id;
    if (ghostUid === newUid) continue;
    ghostCount += 1;
    const affectedGroupIds = new Set<string>();

    // ── Groups: replace ghostUid in memberIds ─────────────────────
    const groupsSnap = await db
      .collection("groups")
      .where("memberIds", "array-contains", ghostUid)
      .get();
    for (const g of groupsSnap.docs) {
      affectedGroupIds.add(g.id);
      await db.runTransaction(async (tx) => {
        const fresh = await tx.get(g.ref);
        const data = fresh.data();
        if (!data) return;
        const memberIds: string[] = data.memberIds ?? [];
        const next = Array.from(
          new Set(memberIds.map((m) => (m === ghostUid ? newUid : m)))
        );
        tx.update(g.ref, { memberIds: next });
      });
      rewrites += 1;
    }

    // ── Expenses: rewrite participantIds + splits[].userId + paidByShares[].userId + paidByIds
    const expSnap = await db
      .collection("expenses")
      .where("participantIds", "array-contains", ghostUid)
      .get();
    for (const e of expSnap.docs) {
      await db.runTransaction(async (tx) => {
        const fresh = await tx.get(e.ref);
        const data = fresh.data();
        if (!data) return;
        const newParticipants: string[] = Array.from(
          new Set(
            (data.participantIds as string[]).map((p) =>
              p === ghostUid ? newUid : p
            )
          )
        );
        const newSplits = (data.splits as Array<{ userId: string; amount: number }>).map(
          (s) => ({ ...s, userId: s.userId === ghostUid ? newUid : s.userId })
        );
        const newPaidByShares = (
          data.paidByShares as Array<{ userId: string; amount: number }>
        ).map((s) => ({
          ...s,
          userId: s.userId === ghostUid ? newUid : s.userId,
        }));
        const newPaidByIds: string[] = Array.from(
          new Set(newPaidByShares.map((s) => s.userId))
        );
        tx.update(e.ref, {
          participantIds: newParticipants,
          splits: newSplits,
          paidByShares: newPaidByShares,
          paidByIds: newPaidByIds,
        });
      });
      rewrites += 1;
    }

    // ── Recurring templates ──────────────────────────────────────
    const recSnap = await db
      .collection("recurringTemplates")
      .where("participantIds", "array-contains", ghostUid)
      .get();
    for (const r of recSnap.docs) {
      await db.runTransaction(async (tx) => {
        const fresh = await tx.get(r.ref);
        const data = fresh.data();
        if (!data) return;
        const newParticipants: string[] = Array.from(
          new Set(
            (data.participantIds as string[]).map((p) =>
              p === ghostUid ? newUid : p
            )
          )
        );
        const newSplits = (data.splits as Array<{ userId: string; amount: number }>).map(
          (s) => ({ ...s, userId: s.userId === ghostUid ? newUid : s.userId })
        );
        tx.update(r.ref, { participantIds: newParticipants, splits: newSplits });
      });
      rewrites += 1;
    }

    // ── Activity log ─────────────────────────────────────────────
    const actSnap = await db
      .collection("activity")
      .where("participantIds", "array-contains", ghostUid)
      .get();
    for (const a of actSnap.docs) {
      await db.runTransaction(async (tx) => {
        const fresh = await tx.get(a.ref);
        const data = fresh.data();
        if (!data) return;
        const newParticipants: string[] = Array.from(
          new Set(
            (data.participantIds as string[]).map((p) =>
              p === ghostUid ? newUid : p
            )
          )
        );
        tx.update(a.ref, { participantIds: newParticipants });
      });
      rewrites += 1;
    }

    // ── Settlements: extremely rare — ghosts can't be from/to, but rewrite
    //   participantIds defensively in case future code changes that.
    const stlSnap = await db
      .collection("settlements")
      .where("participantIds", "array-contains", ghostUid)
      .get();
    for (const s of stlSnap.docs) {
      await s.ref.update({
        participantIds: admin.firestore.FieldValue.arrayRemove(ghostUid),
      });
      await s.ref.update({
        participantIds: admin.firestore.FieldValue.arrayUnion(newUid),
      });
      rewrites += 1;
    }

    // ── Mark ghost claimed; schedule TTL purge (+24h). ───────────
    const purgeAt = admin.firestore.Timestamp.fromMillis(
      Date.now() + 24 * 60 * 60 * 1000
    );
    await ghostDoc.ref.update({
      claimedByUid: newUid,
      purgeAt,
    });

    // ── Activity event per affected group ────────────────────────
    for (const groupId of affectedGroupIds) {
      const eventId = db.collection("activity").doc().id;
      await db.collection("activity").doc(eventId).set({
        type: "ghost.claimed",
        actorUid: newUid,
        actorName,
        groupId,
        participantIds: await groupMemberIds(groupId),
        payload: { ghostUid, claimedByUid: newUid },
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }

  logger.info(
    `[claimGhosts] phone=${countryCode}${phone} ghosts=${ghostCount} rewrites=${rewrites}`
  );
  return { rewrites, ghosts: ghostCount };

  async function groupMemberIds(groupId: string): Promise<string[]> {
    const g = await db.doc(`groups/${groupId}`).get();
    return (g.data()?.memberIds as string[] | undefined) ?? [];
  }
}
