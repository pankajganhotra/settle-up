import * as admin from "firebase-admin";
import * as functionsV1 from "firebase-functions/v1";
import { logger } from "firebase-functions";

/**
 * Removes a user's profile (name, phone, photo, FCM tokens) when their Auth
 * account is deleted from Settings → Delete Account. Client rules block
 * `users/{uid}` deletes, so cleanup runs here with the admin SDK.
 *
 * Shared expenses, settlements and ghosts stay: other group members still
 * need them for their balances. They only reference the uid, which no longer
 * resolves to any personal data.
 */
export const onAuthUserDeleted = functionsV1.auth.user().onDelete(
  async (user) => {
    await admin.firestore().doc(`users/${user.uid}`).delete();
    logger.info(`[onAuthUserDeleted] removed profile ${user.uid}`);
  },
);
