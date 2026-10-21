import * as admin from "firebase-admin";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";

/**
 * NOT DEPLOYED: the Firebase project is on the free Spark plan, which has no
 * Cloud Functions. The app does the claim and hand-over itself
 * (lib/services/ghost_claim_service.dart, guarded by firestore.rules). If the
 * project moves to Blaze, deploy this and drop the client hand-over.
 *
 * Ghosts are placeholders an inviter creates for someone's email before that
 * person has an account. When a user signs in with that email (Google, or
 * email + password after verification), every reference to the ghost is
 * rewritten to the real uid and the ghost is deleted.
 *
 * The email is always read from Firebase Auth and must be verified. Never
 * trust the email on the client-written users doc.
 */

/** Runs once when the profile doc is first written after sign-in. */
export const onUserCreatedClaimGhosts = onDocumentCreated(
  "users/{uid}",
  async (event) => {
    const uid = event.params.uid;
    const email = await verifiedEmail(uid);
    if (!email) return;
    const name = (event.data?.data()?.name as string | undefined) ?? "User";
    await runClaim(uid, email, name);
  }
);

/**
 * Called by the app on every sign-in, so a user who verified their email after
 * the profile was created still gets their ghosts. Idempotent.
 */
export const claimGhosts = onCall(async (req) => {
  const uid = req.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in required.");
  const email = await verifiedEmail(uid);
  if (!email) {
    throw new HttpsError("failed-precondition", "Verify your email first.");
  }
  const userDoc = await admin.firestore().doc(`users/${uid}`).get();
  const name = (userDoc.data()?.name as string | undefined) ?? "User";
  return runClaim(uid, email, name);
});

async function verifiedEmail(uid: string): Promise<string | null> {
  try {
    const user = await admin.auth().getUser(uid);
    if (!user.email || !user.emailVerified) return null;
    return user.email.trim().toLowerCase();
  } catch (e) {
    logger.warn(`[claimGhosts] no auth user ${uid}`, e);
    return null;
  }
}

type Share = { userId: string; amount: number };

async function runClaim(newUid: string, email: string, actorName: string) {
  const db = admin.firestore();
  const ghostSnap = await db.collection("ghosts").where("email", "==", email).get();
  const ghosts = ghostSnap.docs.filter((g) => g.id !== newUid && !g.data().claimedByUid);
  if (ghosts.length === 0) return { claimed: 0, rewrites: 0 };

  let rewrites = 0;
  for (const ghostDoc of ghosts) {
    const ghostUid = ghostDoc.id;
    const swap = (id: string) => (id === ghostUid ? newUid : id);
    const swapIds = (ids: unknown) =>
      Array.from(new Set(((ids as string[] | undefined) ?? []).map(swap)));
    const swapShares = (shares: unknown) =>
      ((shares as Share[] | undefined) ?? []).map((s) => ({ ...s, userId: swap(s.userId) }));

    /** Rewrites every doc in [collection] whose [field] array contains the ghost. */
    const rewrite = async (
      collection: string,
      field: string,
      patch: (data: admin.firestore.DocumentData) => admin.firestore.DocumentData
    ) => {
      const snap = await db.collection(collection).where(field, "array-contains", ghostUid).get();
      for (const doc of snap.docs) {
        await db.runTransaction(async (tx) => {
          const data = (await tx.get(doc.ref)).data();
          if (data) tx.update(doc.ref, patch(data));
        });
        rewrites += 1;
      }
      return snap.docs.map((d) => d.id);
    };

    const groupIds = await rewrite("groups", "memberIds", (d) => ({
      memberIds: swapIds(d.memberIds),
    }));

    await rewrite("expenses", "participantIds", (d) => {
      const paidByShares = swapShares(d.paidByShares);
      return {
        participantIds: swapIds(d.participantIds),
        splits: swapShares(d.splits),
        paidByShares,
        paidByIds: Array.from(new Set(paidByShares.map((s) => s.userId))),
      };
    });

    await rewrite("recurringTemplates", "participantIds", (d) => ({
      participantIds: swapIds(d.participantIds),
      splits: swapShares(d.splits),
    }));

    // Payments recorded to or from the ghost must follow them too, or
    // balances stop netting once the ghost id disappears.
    await rewrite("settlements", "participantIds", (d) => ({
      participantIds: swapIds(d.participantIds),
      fromUserId: swap(d.fromUserId),
      toUserId: swap(d.toUserId),
    }));

    await rewrite("activity", "participantIds", (d) => ({
      participantIds: swapIds(d.participantIds),
    }));

    // Nothing references the ghost any more.
    await ghostDoc.ref.delete();

    for (const groupId of groupIds) {
      const group = await db.doc(`groups/${groupId}`).get();
      await db.collection("activity").add({
        type: "ghost.claimed",
        actorUid: newUid,
        actorName,
        groupId,
        participantIds: (group.data()?.memberIds as string[] | undefined) ?? [],
        payload: { ghostUid, claimedByUid: newUid },
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }

  logger.info(`[claimGhosts] uid=${newUid} ghosts=${ghosts.length} rewrites=${rewrites}`);
  return { claimed: ghosts.length, rewrites };
}
