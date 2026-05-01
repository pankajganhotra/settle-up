# SettleUp — Feature-Rich Roadmap & Design

**Date:** 2026-04-30
**Status:** Approved (sections 1–5)
**Scope:** Refactor + finish current implementation + ghost members with auto-claim + multi-currency + receipts + comments + recurring + notifications + invite links + activity feed + export

This document is the authoritative plan. Implementation proceeds milestone by milestone (M1 → M8).

---

## Decisions captured during brainstorming

| # | Decision | Rationale |
|---|---|---|
| Q1 | Ghost = a `users/{ghostId}` doc with `isGhost: true`, owned by inviter | Preserves the "everyone is a userId" invariant — balance/expense/rules code stays simple |
| Q2 | Claimed ghosts get rewritten in place by a Cloud Function on auth `onCreate` | Cleanest end state; no permanent alias indirection in the rest of the codebase |
| Q3 | Per-entity files, flat layout, behind a barrel; no abstract repository interfaces yet | Matches the user's stated ask; minimal churn; can promote later if tests demand it |
| Q4 | Permissions: any member can edit name/emoji + add members; only owner can remove members or delete the group | Splitwise-equivalent model; collaborative without footguns |
| Q5 | All listed features in scope; ship in milestones M1–M8 | User chose comprehensive build-out |

---

## Section 1 — File layout & refactor plan

```
lib/
├── main.dart
├── theme.dart
├── app_router.dart                    [extracted from main.dart]
│
├── models/
│   ├── app_user.dart                  [+ isGhost, claimedByUid, createdByUid, locale]
│   ├── group.dart                     [+ defaultCurrency, archived]
│   ├── expense.dart                   [+ currency, fxRate, receiptUrls, recurringId, deletedAt]
│   ├── split_entry.dart
│   ├── settlement.dart                [+ currency, fxRate]
│   ├── friend_balance.dart
│   ├── recurring_template.dart        [NEW]
│   ├── comment.dart                   [NEW]
│   ├── activity_event.dart            [NEW]
│   ├── notification_pref.dart         [NEW]
│   └── enums.dart                     [SplitType, PaymentMethod, ActivityType]
│
├── services/
│   ├── firestore_service.dart         [thin facade — delegates to per-entity services]
│   ├── users_service.dart             [+ ghost create / search / claim listener]
│   ├── groups_service.dart            [+ updateGroup, removeMember, archive]
│   ├── expenses_service.dart          [+ updateExpense, restoreExpense, soft-delete]
│   ├── settlements_service.dart
│   ├── balances_service.dart          [computeBalances + per-group + multi-currency]
│   ├── auth_service.dart              [unchanged]
│   ├── recurring_service.dart         [NEW — templates + spawn-due]
│   ├── comments_service.dart          [NEW]
│   ├── activity_service.dart          [NEW — query + write activity events]
│   ├── notification_service.dart      [NEW — FCM token, subscribe topics, prefs]
│   ├── storage_service.dart           [NEW — receipts upload to Firebase Storage]
│   ├── fx_service.dart                [NEW — fetch + cache exchange rates]
│   ├── deep_link_service.dart         [NEW — group invite handler]
│   └── export_service.dart            [NEW — CSV/PDF generation]
│
├── providers/
│   └── app_provider.dart              [unchanged owner; consumes services]
│
├── widgets/
│   ├── widgets.dart                   [barrel re-exporting all]
│   ├── avatar.dart                    [supports ghost badge]
│   ├── amount_text.dart
│   ├── balance_badge.dart
│   ├── expense_icon.dart
│   ├── primary_button.dart
│   ├── app_text_field.dart
│   ├── settle_card.dart, settle_progress_bar.dart
│   ├── filter_chip_row.dart, segment_control.dart
│   ├── empty_state.dart, section_header.dart, app_card.dart
│   ├── group_tag.dart
│   ├── ghost_badge.dart               [NEW]
│   ├── currency_picker.dart           [NEW]
│   ├── receipt_thumbnail.dart         [NEW]
│   ├── member_picker_sheet.dart       [NEW — phone search → real or ghost]
│   ├── confirm_sheet.dart             [NEW — destructive confirm primitive]
│   └── bottom_sheet_scaffold.dart     [NEW — handle + padding wrapper]
│
├── screens/
│   ├── auth/login_screen.dart
│   ├── shell_screen.dart
│   ├── home_screen.dart
│   ├── activity_screen.dart           [upgraded in M5]
│   ├── add_expense_screen.dart        [refactored: real splits compute]
│   ├── edit_expense_screen.dart       [NEW]
│   ├── expense_detail_screen.dart     [+ comments, receipts, edit/delete]
│   ├── settle_screen.dart
│   ├── settings_screen.dart           [NEW — currency, notifications, sign out]
│   ├── friends/friends_screen.dart
│   ├── friends/add_friend_sheet.dart  [extracted; ghost-aware]
│   ├── groups/groups_screen.dart
│   ├── groups/group_detail_screen.dart
│   ├── groups/edit_group_screen.dart  [NEW]
│   └── groups/group_invite_screen.dart [NEW — deep-link landing]
│
└── utils/
    └── split_calculator.dart          [NEW — pure, unit-tested]

functions/                              [NEW — Firebase Cloud Functions, TypeScript]
├── src/
│   ├── index.ts
│   ├── claim_ghosts.ts                [onCreate users/{uid} → rewrite refs]
│   ├── send_notifications.ts          [Firestore triggers → FCM]
│   ├── spawn_recurring.ts             [scheduled — daily run]
│   ├── fx_refresh.ts                  [scheduled — daily FX cache refresh]
│   └── purge_deleted.ts               [scheduled — purge soft-deleted >30d]
├── package.json, tsconfig.json

docs/plans/2026-04-30-settle-up-roadmap-design.md     [this document]
```

**Refactor mechanics (M1, no behavior change):**

- `models/models.dart` → split per class. Keep a barrel `models/models.dart` re-exporting all so imports don't break in one go.
- `services/firestore_service.dart` becomes a facade: each method delegates to the corresponding per-entity service. Existing call sites (`provider.firestoreService.expensesForGroup(...)`) keep working. Once all callers are migrated to direct service references, the facade can be deleted in a follow-up PR.
- `widgets/common_widgets.dart` similarly: split into individual files behind a barrel `widgets/widgets.dart`.

---

## Section 2 — Data model

### `users/{uid}`

| Field | Type | Notes |
|---|---|---|
| `id` | string | Auth UID for real users; uuid v4 for ghosts |
| `name` | string | |
| `phoneNumber` | string | E.164, normalized |
| `photoUrl` | string? | |
| `locale` | string? | e.g. `"en_US"` |
| `defaultCurrency` | string | `"USD"` default |
| `createdAt` | Timestamp | |
| `isGhost` | bool | default false |
| `createdByUid` | string? | set if isGhost — the inviter |
| `claimedByUid` | string? | set after claim — points at real user; ghost doc kept briefly for audit then deleted by Function |
| `fcmTokens` | string[] | push notification tokens, dedup'd (real users only) |
| `notificationPrefs` | map | `{ newExpense:bool, settled:bool, addedToGroup:bool }` |

**Phone uniqueness:** non-ghost users only. Ghosts may transiently share a phone with a real user during claim. Enforced via Cloud Function index lookup, not security rule.

### `groups/{groupId}`

| Field | Type | Notes |
|---|---|---|
| `id` | string | |
| `name` | string | |
| `emoji` | string | |
| `memberIds` | string[] | mix of real UIDs and ghost UIDs |
| `createdBy` | string | real UID |
| `createdAt` | Timestamp | |
| `totalAmount` | number | group default currency |
| `settledAmount` | number | |
| `defaultCurrency` | string | `"USD"` |
| `archived` | bool | default false; hidden from list, kept for history |
| `inviteCode` | string? | short URL-safe token, lazily generated |

### `expenses/{expenseId}`

| Field | Type | Notes |
|---|---|---|
| `id` | string | |
| `title` | string | |
| `emoji` | string | |
| `amount` | number | in `currency` |
| `currency` | string | `"USD"` |
| `fxRate` | number? | rate to group.defaultCurrency at expense.date; null if same |
| `amountInGroupCcy` | number | denormalized: `amount * fxRate`, for fast group totals |
| `groupId` | string | |
| `groupName` | string? | denorm |
| `paidByUserId` | string | must be a REAL user, never ghost |
| `paidByName` | string? | |
| `splits` | `[{ userId, amount }]` | userId can be ghost |
| `splitType` | enum | `equally \| exact \| percent` |
| `participantIds` | string[] | `[paidByUserId, ...splits.map(userId)]` |
| `date` | Timestamp | |
| `createdAt` | Timestamp | |
| `updatedAt` | Timestamp? | |
| `deletedAt` | Timestamp? | soft delete — undo window |
| `recurringId` | string? | set if spawned from a recurring template |
| `receiptUrls` | string[] | Firebase Storage paths |
| `commentCount` | number | denorm |

### `expenses/{expenseId}/comments/{commentId}`

`id, authorUid, authorName, text, createdAt`

### `settlements/{settlementId}` (immutable)

`id, fromUserId, fromUserName, toUserId, toUserName, amount, currency, fxRate?, amountInGroupCcy, method, groupId?, participantIds, date`

Both `fromUserId` and `toUserId` must be real users.

### `recurringTemplates/{templateId}` (NEW)

| Field | Type | Notes |
|---|---|---|
| `id, title, emoji, amount, currency` | | |
| `groupId, paidByUserId, splits, splitType` | | |
| `participantIds` | string[] | for ownership query |
| `cadence` | enum | `daily \| weekly \| biweekly \| monthly` |
| `dayOfMonth` | int? | for monthly — 1..28 capped |
| `dayOfWeek` | int? | for weekly — 1..7 |
| `nextRunAt` | Timestamp | |
| `lastRunAt` | Timestamp? | |
| `active` | bool | |
| `createdBy` | string | |

A scheduled Cloud Function (daily) finds `active && nextRunAt <= now`, spawns an `expenses` doc, advances `nextRunAt`. Rules: read/write require `request.auth.uid == createdBy`.

### `activity/{eventId}` (NEW — global event log)

`id, type, actorUid, actorName, groupId?, expenseId?, settlementId?, participantIds[], payload (map), createdAt`

**Types:** `expense.added | expense.edited | expense.deleted | expense.restored | settlement.created | group.created | group.memberAdded | group.memberRemoved | group.edited | ghost.claimed`

Written from client (or via Function fan-out for some).

### `fxRates/{date}` (NEW — `date` = `YYYY-MM-DD`)

`base ("USD"), rates (map { ISO_CODE: number }), fetchedAt`

Refreshed daily by scheduled Function. Client reads the latest doc and caches in memory.

### Storage layout

```
gs://settle-up.appspot.com/
  receipts/{groupId}/{expenseId}/{filename}.jpg
  avatars/{uid}.jpg
```

### Multi-currency rules of the road

- Each **expense / settlement** has its own `currency` (the actual paid currency).
- Each **group** has a `defaultCurrency` — group totals/balances are computed in that currency using `fxRate` at the expense date.
- Each **user** has a `defaultCurrency` for cross-group balances on Friends screen.
- `fxRate` is **frozen at creation time** (so historical balances don't drift). Edits can re-fetch.

### Soft delete + undo

- Expense delete sets `deletedAt`; balance recompute filters `deletedAt == null`.
- Activity event of type `expense.deleted` includes the snapshot. "Undo" within 5s = unset `deletedAt`. After 5s, gone from UI; a hard-delete sweep Function purges after 30 days.

---

## Section 3 — Security rules + Cloud Functions

### Firestore rules — full rewrite

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() { return request.auth != null; }
    function isMe(uid) { return signedIn() && request.auth.uid == uid; }
    function memberOf(memberIds) { return signedIn() && request.auth.uid in memberIds; }
    function existingMember() { return memberOf(resource.data.memberIds); }
    function newMember()      { return memberOf(request.resource.data.memberIds); }

    // ── Users ───────────────────────────────────────────────────
    match /users/{userId} {
      allow read: if signedIn();

      // Real-user create: only the auth'd user creates their own non-ghost doc.
      allow create: if isMe(userId)
        && request.resource.data.isGhost == false;

      // Ghost create: any signed-in user can create a ghost they own.
      allow create: if signedIn()
        && request.resource.data.isGhost == true
        && request.resource.data.createdByUid == request.auth.uid;

      // Update: self, or owner of a ghost doc.
      allow update: if isMe(userId)
        || (resource.data.isGhost == true
            && resource.data.createdByUid == request.auth.uid);

      // Delete blocked from clients (Cloud Functions only).
      allow delete: if false;
    }

    // ── Groups ──────────────────────────────────────────────────
    match /groups/{groupId} {
      allow read:   if existingMember();
      allow create: if isMe(request.resource.data.createdBy)
                    && request.auth.uid in request.resource.data.memberIds;

      // Q4-2: any member edits name/emoji + adds members; only owner removes/archives/deletes.
      allow update: if existingMember()
        && (
          (
            request.resource.data.createdBy == resource.data.createdBy
            && request.resource.data.archived == resource.data.archived
            && request.resource.data.memberIds.hasAll(resource.data.memberIds)  // no removals
          )
          || isMe(resource.data.createdBy)
        );

      allow delete: if isMe(resource.data.createdBy);
    }

    // ── Expenses ────────────────────────────────────────────────
    match /expenses/{expenseId} {
      allow read:   if signedIn() && request.auth.uid in resource.data.participantIds;
      allow create: if isMe(request.resource.data.paidByUserId);
      allow update: if isMe(resource.data.paidByUserId);
      allow delete: if false;   // hard delete via Cloud Function only
    }

    // ── Comments ────────────────────────────────────────────────
    match /expenses/{expenseId}/comments/{commentId} {
      allow read:   if signedIn() && request.auth.uid in
                       get(/databases/$(database)/documents/expenses/$(expenseId))
                         .data.participantIds;
      allow create: if isMe(request.resource.data.authorUid);
      allow update, delete: if isMe(resource.data.authorUid);
    }

    // ── Settlements (immutable) ─────────────────────────────────
    match /settlements/{id} {
      allow read:   if signedIn() && request.auth.uid in resource.data.participantIds;
      allow create: if isMe(request.resource.data.fromUserId);
      allow update, delete: if false;
    }

    // ── Recurring templates ─────────────────────────────────────
    match /recurringTemplates/{id} {
      allow read, write: if isMe(resource.data.createdBy)
                          || isMe(request.resource.data.createdBy);
    }

    // ── Activity ────────────────────────────────────────────────
    match /activity/{eventId} {
      allow read:   if signedIn() && request.auth.uid in resource.data.participantIds;
      allow create: if isMe(request.resource.data.actorUid);
      allow update, delete: if false;
    }

    // ── FX rates ────────────────────────────────────────────────
    match /fxRates/{date} {
      allow read:  if signedIn();
      allow write: if false;   // only Functions
    }
  }
}
```

### Storage rules

```
service firebase.storage {
  match /b/{bucket}/o {
    match /receipts/{groupId}/{expenseId}/{file} {
      allow read, write: if request.auth != null
        && exists(/databases/(default)/documents/expenses/$(expenseId))
        && request.auth.uid in
           firestore.get(/databases/(default)/documents/expenses/$(expenseId))
             .data.participantIds;
    }
    match /avatars/{uid} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == uid;
    }
  }
}
```

### Cloud Functions (`functions/src/`)

**1. `claim_ghosts.ts`** — Auth `onCreate` trigger + `onWrite users/{uid}` (in case of phone update)
- Find ghosts: `users where isGhost==true && phoneNumber==<newUser.phone>`
- For each ghost `G`:
  - `bulkWriter` (admin SDK) rewrites, in transactions per affected entity:
    - `groups where memberIds array-contains G.uid` → replace G.uid with newUid in `memberIds` (and `participantIds` if present)
    - `expenses where participantIds array-contains G.uid` → replace in `participantIds` and inside `splits[].userId`
    - `recurringTemplates where participantIds array-contains G.uid` → same
    - `activity where participantIds array-contains G.uid` → same (for feed continuity)
  - Set `G.claimedByUid = newUid` (audit), then schedule `G` doc deletion +24h via TTL field
  - Write `activity` event `ghost.claimed` for each affected group
- Idempotent: re-running with no ghosts is a no-op
- Concurrency: bulkWriter handles batching; per-doc transactions guard against in-flight edits

**2. `send_notifications.ts`** — Firestore triggers
- `onCreate /expenses/{id}` → push to all `participantIds` except the actor, respecting `notificationPrefs.newExpense`
- `onCreate /settlements/{id}` → push to `toUserId` if `notificationPrefs.settled`
- `onUpdate /groups/{id}` (memberIds delta) → push to newly-added members if `notificationPrefs.addedToGroup`
- Prune dead tokens from `users/{uid}.fcmTokens` on send failure

**3. `spawn_recurring.ts`** — scheduled, runs `0 6 * * *` UTC
- Query `recurringTemplates where active==true && nextRunAt <= now`
- For each: write a new `expenses` doc with `recurringId = template.id`; advance `nextRunAt` by cadence; set `lastRunAt`
- Updates `groups.totalAmount` in same batch

**4. `fx_refresh.ts`** — scheduled, runs `0 5 * * *` UTC
- Fetch from a free FX provider (e.g. exchangerate.host)
- Write `fxRates/{YYYY-MM-DD}` doc; clients read most recent

**5. `purge_deleted.ts`** — scheduled, runs daily
- Hard-delete expenses where `deletedAt < now - 30d`; cascade-delete comments + receipt files

**Cost note:** all five run light (a few invocations/day on a small user base). Functions free tier ≫ this workload until thousands of users.

---

## Section 4 — Feature designs (UX)

### 4.1 Add Member (real or ghost) — `member_picker_sheet.dart`

Triggered from: Group Detail "Add" button + Friends "+" button + Add Expense "+ Add member" inline.

Bottom sheet, single phone field at top:

```
┌────────────────────────────────────────────┐
│  Add member                            ✕   │
├────────────────────────────────────────────┤
│  📞 +1 415 555 0123                        │
│                                            │
│  ── matches ──                             │
│  [👤] Alice Johnson    on SettleUp     ✓   │
│                                            │
│  ── or add as a placeholder ──             │
│  Name: [_________________]                 │
│  [+ Add Alice as ghost]                    │
└────────────────────────────────────────────┘
```

- As user types phone (debounced 300ms), call `searchUsersByPhone` (excluding ghosts)
- If no real match found → show name input + "Add as ghost" button
- Ghost creation: `usersService.createGhost({name, phone, createdByUid})` → returns ghost UID → caller adds to group/friends
- A small **📲 ghost** badge on member chips/rows everywhere ghosts appear

### 4.2 Edit Group — `edit_group_screen.dart`

Full-screen route. Same nav style as Add Expense.

```
[← Cancel]   Edit Group        [Save]
─────────────────────────────────────
ICON  [🎉][✈️][🏠][🚗][🍜] ...

NAME  [Tokyo Trip                   ]

DEFAULT CURRENCY  [USD ▾]

MEMBERS                       [+ Add]
  👤 You (owner)
  👤 Alice                    [Remove]   ← only owner sees
  👻 Bob (ghost)              [Remove]
  ...

──────────────────────────────────────
[Archive group]   [Delete group]   ← delete only for owner
```

- Permission gating: non-owner sees no Remove buttons, no Delete, no Archive
- Remove with non-zero balance → confirm sheet *"Bob still owes you $34. Remove anyway?"*
- Archive vs Delete: Archive hides from list but keeps history; Delete is owner-only and cascades to settlements, comments, activity, receipts
- Save writes are diffed (only changed fields) so the security rule's "only memberIds added, not removed" branch applies for non-owner saves

### 4.3 Add / Edit Expense — finish split math + edit flow

Equally / Exact / Percent computation (replaces current half-wired UI), pure helper:

```dart
List<SplitEntry> computeSplits({
  required double amount,
  required SplitType type,
  required List<String> includedUserIds,
  required Map<String, double> rawValues,   // null/0 for equally
}) { ... }
```

- Penny-distribute remainder cents to first N users so sum == amount exactly
- For Exact: validate sum == amount within $0.01
- For Percent: validate sum == 100 within 0.01%
- Validation lives in `lib/utils/split_calculator.dart` (testable)
- Step-2 of `AddExpenseScreen` shows live "remaining: $X.XX" / "remaining: 0.00%" indicator; Save disabled until valid

**Edit Expense (`edit_expense_screen.dart`):** same form as Add but pre-populated; only payer can open. Save:
- Recompute `participantIds`, `amount`, `splits`, `currency`, `fxRate` (re-fetch if currency changed)
- Single batch: `expenses` update + `groups.totalAmount` delta
- Write `activity.expense.edited`

**Soft delete + undo:** From expense detail → "Delete" sets `deletedAt`. SnackBar: `"Expense deleted   [Undo]"` — 5 sec window unsets `deletedAt`. After window, hidden from list (still queryable for activity log until purge Function runs at 30d).

### 4.4 Receipts (Firebase Storage)

`expense_detail_screen.dart` gets a new Receipts row:

```
RECEIPTS  [+]
[📷 thumb] [📷 thumb] [+ add]
```

- Tap thumb → full-screen viewer
- Add → `image_picker` (camera or gallery) → `storage_service.uploadReceipt()` → `expenses.update({receiptUrls: arrayUnion(path)})`
- Compress to 1600px max, JPEG q=80 before upload

### 4.5 Comments

Below receipts on expense detail:

```
COMMENTS (3)
👤 Alice · 2h ago
   "I added the tip to this one"

👤 You · 1h ago
   "Thanks!"

[Add a comment...]                      [Send]
```

- Subcollection on the expense doc; uses `commentCount` denorm
- StreamBuilder on `expenses/{id}/comments` ordered by `createdAt`

### 4.6 Recurring expenses

New screen accessed from Settings → "Recurring expenses":

```
ACTIVE
🏠 Rent — $1,200 · monthly · next May 1
📺 Netflix — $15 · monthly · next May 12

[+ New recurring]
```

"+ New recurring" is the Add Expense form with a "Make recurring" toggle that reveals `cadence` + `nextRunAt`. On submit creates a `recurringTemplates` doc instead of (or in addition to) an immediate expense.

### 4.7 Multi-currency + FX

- `currency_picker.dart` — searchable list of ISO 4217 codes (~30 common + search-all)
- Add/Edit Expense gets a small `[USD ▾]` chip next to the amount
- Group hero shows totals in `group.defaultCurrency` ("≈" if any expense was in another currency)
- Friends screen aggregates in `currentUser.defaultCurrency`
- FX cache: `fx_service.dart` reads latest `fxRates/{date}` doc into memory; first read blocks, never again per session
- Settings → "Default currency" → updates `users/{uid}.defaultCurrency`

### 4.8 Notifications

- On first sign-in, `notification_service.requestPermission()` → if granted, register FCM token to `users/{uid}.fcmTokens` (arrayUnion)
- Settings → Notifications: three toggles, persisted to `users/{uid}.notificationPrefs`
- Tapping a notification deep-links to the expense / group

### 4.9 Group invite link

- Group Detail → "Share" → generates `inviteCode` if absent (8-char base62 token), copies URL `https://settleup.app/invite/{code}`
- Deep-link handler (`uni_links` package) opens `group_invite_screen.dart` showing group name + emoji + member count + "Join"
- Joining = a callable Cloud Function that validates the invite code + adds the user to `memberIds` (so a non-member can be added without loosening client rules)

### 4.10 Activity feed enhancements

- Group events by day
- Each row: actor avatar, sentence ("Alice added 'Pizza' to Tokyo Trip"), amount, timestamp, tap → expense/group
- Filter chips: All / Expenses / Settlements / Members
- Pull-to-refresh

### 4.11 CSV / PDF export

Settings → "Export data":

- CSV: `csv` package; fields: date, group, payer, title, currency, amount, your share, splits…
- PDF: `pdf` package; per-group statement with totals, settlements, expense table
- Save via `share_plus`
- Range picker: this month / this year / all time

### Shared components inventory

| Component | Used by |
|---|---|
| `BottomSheetScaffold` | every modal sheet |
| `MemberPickerSheet` | Add/edit group, Friends, Add expense |
| `CurrencyPicker` | Add/edit expense, settings, settle screen |
| `ConfirmSheet` | Delete group, remove member, sign out, delete recurring |
| `ReceiptThumbnail` | Expense detail, edit expense |
| `GhostBadge` | Member rows, friend rows, expense splits |
| Existing: `AppCard`, `PrimaryButton`, `SegmentControl`, `FilterChipRow`, `EmptyState`, `SectionHeader`, `UserAvatar`, `AmountText`, `BalanceBadge`, `ExpenseIcon`, `SettleProgressBar`, `SettleCard`, `AppTextField` |

---

## Section 5 — Milestone roadmap

Each milestone is independently shippable: lints clean, app runs, no half-features behind a flag.

### M1 — Refactor foundation (no behavior change)

- Split `models/models.dart` into per-entity files behind a barrel
- Split `services/firestore_service.dart` into `users_service`, `groups_service`, `expenses_service`, `settlements_service`, `balances_service`; keep facade
- Split `widgets/common_widgets.dart` into per-widget files behind a barrel
- Extract `_AppRouter` from `main.dart` to `app_router.dart`
- Extract `BottomSheetScaffold`; migrate every existing sheet
- `flutter analyze` clean, `flutter test` green
- **Exit criteria:** zero behavior diff, every screen still renders and works

### M2 — Add member + edit group + ghost users (client side)

- Schema additions: `User.{isGhost, createdByUid, claimedByUid, defaultCurrency, locale}`, `Group.{defaultCurrency, archived}`
- New `MemberPickerSheet` with phone search + ghost create
- `EditGroupScreen` (full screen)
- Wire group detail's "Add member" / "Edit group" / "Delete group" stubs
- Friends screen "Add friend" rewritten to use `MemberPickerSheet`
- Permissions enforced client-side per Q4-2; security rules updated to match
- `GhostBadge` rendered everywhere a ghost UID appears
- **Exit criteria:** can add a non-registered Bob to a group, split an expense with Bob, see "Bob owes you $10" with ghost badge

### M3 — Cloud Functions + claim flow

- Initialize `functions/` (TypeScript), `firebase.json` updated
- Implement `claim_ghosts.ts` (auth onCreate trigger + manual rerun callable)
- Test path: real user signs up with phone matching an existing ghost → all groups/expenses/recurring/activity rewritten → ghost doc marked claimed → 24h later deleted
- Add `activity.ghost.claimed` events
- **Exit criteria:** create ghost Bob, sign in as Bob with same phone, all references rewrite within ~10s, Bob sees the groups in his app

### M4 — Finish expense functionality

- Pure `split_calculator.dart` helper with unit tests for equally / exact / percent (penny distribution)
- Add Expense Step 2 wires real exact + percent inputs with live "remaining" indicator
- `EditExpenseScreen` (payer-only)
- Soft-delete + 5s undo SnackBar; `deletedAt` filter added to all balance queries
- `purge_deleted` scheduled Function
- **Exit criteria:** create exact-split, percent-split, equally-split expenses; edit and delete one; undo within 5s

### M5 — Receipts + comments + activity feed upgrade

- `storage_service.dart` + Storage rules deployed
- Receipts row on Expense Detail (camera + gallery, compress, upload, thumbs, full-screen viewer)
- Comments subcollection + UI on Expense Detail
- `ActivityScreen` rewritten: grouped by day, filter chips, deep links, pull-to-refresh
- Activity events written from every mutating service action
- **Exit criteria:** attach 2 receipts to an expense, post a comment, see the comment + delete event in activity feed

### M6 — Multi-currency + FX

- `currency_picker.dart`, `fx_service.dart`
- Schema migration: backfill existing expenses with `currency='USD'`, `fxRate=1`, `amountInGroupCcy=amount`
- `fx_refresh.ts` scheduled Function + `fxRates` collection
- Currency chip on Add/Edit Expense; group default currency editable; user default currency in Settings
- Group totals compute via `amountInGroupCcy`
- **Exit criteria:** create EUR expense in a USD group, totals show in USD with "≈" indicator

### M7 — Notifications + deep links + invite links

- `firebase_messaging` + permission flow on first auth
- `notification_service.dart` (token register, prefs)
- `send_notifications.ts` triggers
- Settings screen with the 3 toggles + sign out
- `uni_links` integration; `group_invite_screen.dart`
- `inviteCode` lazy generation + share sheet from group detail
- Join via callable Cloud Function
- **Exit criteria:** receive FCM push for new expense / settle, tap → opens correct screen; share invite link from device A, accept on device B

### M8 — Recurring expenses + export

- `recurring_service.dart` + `recurringTemplates` collection
- "Make recurring" toggle in Add Expense form
- Recurring management screen in Settings
- `spawn_recurring.ts` scheduled Function
- `export_service.dart` (CSV via `csv`, PDF via `pdf`, share via `share_plus`)
- **Exit criteria:** rent recurring template fires next morning and creates an expense; export current month CSV

### Cross-cutting

- Each milestone commits a small batch of widget tests for new shared components
- `analysis_options.yaml` — keep clean as files split
- Each milestone bumps `firestore.rules` if needed; deploy in same PR
- Each milestone updates `SETUP.md` if it adds Firebase services (Functions, Storage, Messaging)

### Sequencing rationale

- M1 first because every later milestone touches the files we're reorganizing
- M2 + M3 paired but split because M2 ships value alone (ghosts work, just no auto-claim); M3 makes them seamless
- M4 happens before receipts/comments because Edit/Delete exposes the most user-facing bugs in the current build
- M5/M6/M7/M8 are roughly independent — could be reordered based on user demand
