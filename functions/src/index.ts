import * as admin from "firebase-admin";

admin.initializeApp();

// M3 — ghost claim flow
export { onUserCreatedClaimGhosts, claimGhostsByPhone } from "./claim_ghosts";

// M4 — purge soft-deleted expenses
export { purgeDeleted } from "./purge_deleted";

// Play policy — in-app account deletion
export { onAuthUserDeleted } from "./delete_account";

// M5+ — added in later milestones:
//   send_notifications, spawn_recurring, fx_refresh, join_by_invite
