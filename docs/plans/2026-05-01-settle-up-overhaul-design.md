---
title: SettleUp Overhaul — Data Model Cleanup + UX Pass
date: 2026-05-01
status: in-progress
owner: pankaj.ganhotra@catalyst.sh
---

# SettleUp Overhaul

This plan captures a multi-cluster refactor + UX pass on the SettleUp Flutter
app. It is written so a successor tool can resume mid-stream — every cluster
lists current state with file:line refs, the decision, and the work required.

> Read `CLAUDE.md` first. The invariants in §Architecture (participantIds
> denormalization, atomic group totals, single-Provider state flow) MUST be
> preserved. Any new write path that touches expenses or settlements must
> patch in `participantIds` and update group totals in the same batch.

## Goals

Drop fresh-app back-compat shims, fix several bugs (friends list empty,
ghost name not resolving, net balance green when negative), wire stub UI
(see-all, tab tappability), add missing surfaces (account screen, group
member CRUD, group-scoped FAB), and lighten an over-dark theme.

## Non-goals

- Notifications. Bell icon is hidden, not implemented. Re-add when there's
  an actual notification source.
- Light theme. Dark stays — just lighter dark.
- Web/macOS polish. iOS + Android only for this pass.
- Migrations. Fresh app, no production data — schema changes go in cleanly.

---

## Cluster 1 — Data model cleanup (foundation)

This unblocks everything else. Do this first.

### 1.1 Drop `paidByUserId`, standardize on `paidByShares`

**Current state.** `lib/models/expense.dart` carries both `paidByUserId`
(single payer, kept "for back-compat and Firestore rules") and
`paidByShares: List<SplitEntry>?` (multi-payer, nullable). `Expense`
exposes `isMultiPayer` (line 51) and `effectivePaidByShares()` (line 56)
to paper over the dual shape. Firestore rules check `paidByUserId`.

**Decision.** Single source of truth: `paidByShares: List<SplitEntry>`,
non-nullable, length ≥ 1. One entry = single payer; many = multi-payer.
Denormalize a `paidByIds: List<String>` array onto each expense doc for
rule checks and indexable queries (mirrors the `participantIds` pattern
already used per CLAUDE.md).

**Work.**
- `lib/models/expense.dart`: remove `paidByUserId` field; require
  `paidByShares`; remove `isMultiPayer` / `effectivePaidByShares` (callers
  use `paidByShares` directly; `paidByShares.length > 1` is the multi
  test). Keep `paidByLabel(resolveName)` but simplify.
- `Expense.toMap()`: emit `paidByShares` (list of `{userId, amount}`)
  and `paidByIds` (list of uids).
- `lib/services/firestore_service.dart`: in `addExpense` /
  `updateExpense`, write `paidByIds` alongside `participantIds` in the
  same batch.
- `firestore.rules`: change ownership check from
  `request.auth.uid == resource.data.paidByUserId` to
  `request.auth.uid in resource.data.paidByIds`. Update both create and
  update predicates.
- `firestore.indexes.json`: if any composite uses `paidByUserId`, drop /
  replace.
- All UI call sites: `add_expense_screen.dart`, `edit_expense_screen.dart`,
  `expense_detail_screen.dart`, `activity_screen.dart`,
  `group_detail_screen.dart`, `home_screen.dart` — replace
  `paidByUserId` reads with `paidByShares.first.userId` for single-payer
  display, or full list for multi.

**Acceptance.** App compiles, all expense reads/writes use the new shape,
Firestore rules deploy cleanly, existing tests pass.

### 1.2 Split `phoneNumber` into `countryCode` + `phoneNumber`

**Current state.** `lib/models/app_user.dart:6` — single `phoneNumber`
field, presumably E.164. Login flow uses it as one string.

**Decision.** Two fields: `countryCode: String` (e.g. `"+91"`),
`phoneNumber: String` (digits only). Computed getter `e164` returns
`"$countryCode$phoneNumber"`. Storage and indexes use both.

**Work.**
- Update `AppUser` model + `toMap` / `fromMap`.
- `lib/screens/auth/login_screen.dart`: country picker (default to user's
  locale; fallback `+1`) + plain-digits field. Use `firebase_auth`
  with the joined E.164.
- `firestore_service.dart`: `searchUsersByPhone(countryCode, number)`
  rather than a single string. Keep a Firestore index on the joined
  field if needed for fallback.
- Account screen (Cluster 7) renders both fields.

**Acceptance.** Login still works. Account screen shows two fields.
Search-by-phone matches both halves.

### 1.3 Fully separate `AppUser` and `GhostUser`

**Current state.** `GhostUser` model exists at
`lib/models/ghost_user.dart` (with `isGhost`, `createdByUid`,
`claimedByUid`). But `lib/services/users_service.dart:59` passes
`isGhost: true` and `createdByUid: ...` to the `AppUser()` constructor —
those fields don't exist on `AppUser`. The type system is currently
inconsistent. This is likely the root cause of "friends list empty" and
"Paid by shows ID not name."

**Decision.** Two models, two services, type-discriminate at every call
site. A `Participant` sealed class (or a tagged union via interface +
factory) wraps both for places that don't care which kind it is (e.g.
"Paid by" rendering, expense detail, friends list).

**Work.**
- Confirm `lib/models/ghost_user.dart` shape; add fields if needed.
- Add `lib/models/participant.dart`: `sealed class Participant { String
  get id; String get name; }` with `RealParticipant(AppUser)` and
  `GhostParticipant(GhostUser)` subtypes (or equivalent).
- Rename `users_service.dart` → keep, but only handle `AppUser`. Remove
  the `isGhost: true` constructor call.
- Add `lib/services/ghost_users_service.dart`: `createGhost`, `getGhost`,
  `getGhostsByIds`, `getGhostsCreatedBy(uid)`, `claimGhost(ghostId,
  realUid)`. The existing `functions/src/claim_ghosts.ts` Cloud Function
  remains the authority for claiming.
- `app_provider.dart`: maintain a unified `userById(id)` that resolves
  to a `Participant` (real first, ghost fallback). Keep separate caches
  internally if useful.
- Update every UI ID-resolution site to render `participant.name`.
- Firestore rules: ensure ghost creation requires
  `request.auth.uid == request.resource.data.createdByUid`.

**Acceptance.** No more `isGhost` field on `AppUser`. Ghost names render
everywhere a real user name renders. Friends list (Cluster 5.1) shows
ghosts as a section.

---

## Cluster 2 — Theme & polish

### 2.1 Lighten palette
**Current state.** `lib/theme.dart`:
`bg=#111111` (line 6), `surface=#1A1A1A` (7), `surfaceAlt=#1E1E1E` (8).

**Decision.** Step up by ~14 luminance points across the stack:
- `bg`: `#1E1E1E`
- `surface`: `#2A2A2A`
- `surfaceAlt`: `#333333`
- `border`: keep but verify contrast against new surfaces

Verify text tokens still pass WCAG AA against the new backgrounds; if
`textSecondary` becomes too dim, lift its lightness too.

### 2.2 Fix net-balance color logic
**Current state.** `lib/screens/home_screen.dart:65-67` — net balance
shown green when `>= 0`, but actually shown green even for negative
values per the survey (logic bug). Same green is used for the home
"total" amount where it doesn't belong.

**Decision.** Color rule: `positive` (green) only when amount > 0
representing money owed to the current user; `negative` (red) when < 0
(user owes); neutral text token when zero or for non-direction totals
(e.g., total expense for a group). Apply consistently on home tiles,
group detail summary, friend rows.

### 2.3 Remove parent border on amount input
**Current state.** `add_expense_screen.dart:183` — amount input
container wraps the field with `border: Border.all(color:
AppTheme.border)`. Inner field already has `InputBorder.none`.

**Decision.** Drop the outer border. Use a soft surface-tone background
(`surfaceAlt`) and 12-px radius for affordance. Same treatment in
`edit_expense_screen.dart`.

### 2.4 Currency dropdown
**Current state.** `add_expense_screen.dart:178-218` — text input with
hardcoded `$` prefix. `AppUser.defaultCurrency` exists but isn't used.

**Decision.** Replace prefix text with a `DropdownButton<String>`
populated from a curated list:
`['USD','EUR','GBP','INR','JPY','CAD','AUD','CHF','CNY','SGD']`.
Default to `currentUser.defaultCurrency ?? 'USD'`. Persist the chosen
currency on the expense doc (already supported by the model).

---

## Cluster 3 — Add Expense flow

### 3.1 Allow empty / non-self split list
**Current state.** `add_expense_screen.dart:337` validates
`_splitResult?.isValid` (likely requires non-empty + self present).
SplitEditor at lines 304–333 forces current user as a payer and
participant.

**Decision.**
- Empty split list is valid → expense is recorded but not split (e.g.
  "I paid $X, will allocate later"). Balances treat unsplit expenses as
  owed-to-payer with no debtors.
- Self may be omitted from both Paid By and Split With (recording an
  expense between two other people, e.g. for a friend's group).
- Validation: `paidByShares.length >= 1` AND
  `sum(paidByShares.amount) == total` AND
  (`splitWith.isEmpty` OR `sum(splitWith.amount) == total`).

**Work.** Update `_SplitResult.isValid`, remove auto-add-self in
SplitEditor init, allow trash icon next to self chip. Update help text.

**Status (2026-05-03).** Done. `Expense.createdBy` plumbed end-to-end;
Firestore rule now allows creator OR payer to write. SplitEditor allows
self-toggle in both Paid By (`_payerIds` no longer locks self) and Split
With (`_includesSelfAsConsumer` flag); zero-payer is invalid, zero-
consumer is valid (unallocated expense). `SplitCalculator.computeMulti`
treats empty `participantIds` as valid empty splits. Edit-screen guard
expanded to creator OR payer. Test
`SplitCalculator.computeMulti rejects empty participant list` flipped
to assert validity.

### 3.2 Ghost names in Paid By dropdown
**Current state.** `expense.dart:95-108` `paidByLabel` uses
`resolveName` which falls back to `'…'` when nil. Ghost users currently
don't resolve because `users_service` mis-stuffs them as `AppUser`
(see 1.3).

**Decision.** Once 1.3 lands, `resolveName(id)` returns the ghost's
name. No additional work here beyond verifying the rendering after
Cluster 1.

---

## Cluster 4 — Group detail

### 4.1 Repro & fix missing-expenses bug
**Current state.** `group_detail_screen.dart:164-250` *does* render an
expenses list — survey confirmed. User reports they're not appearing.

**Hypothesis.** Likely caused by 1.1 fallout (`paidByUserId` removed,
old data shape) OR a stale `participantIds` write OR an indexing miss.
Verify after 1.1 lands.

**Work.** Run app with seeded group + expense, watch the group detail
screen. If empty: log the `expensesForGroup` stream output, check
Firestore rule denial, check index. Fix root cause.

**Status (2026-05-03).** Done. Root cause: `ExpensesService.expensesForGroup`
filtered only by `groupId`, but the read rule requires
`auth.uid in resource.data.participantIds`. Firestore rules don't act as
filters — a list query whose constraints don't prove every matching doc
is readable is rejected wholesale (the entire stream returns empty /
permission_denied). Fix: dropped the dedicated stream and switched
`group_detail_screen` to filter the provider's already-subscribed
`expenses` list by `groupId` client-side. Removed dead methods on
`ExpensesService` / `FirestoreService` and the now-unused
`expenses(groupId, date)` composite index.

### 4.2 FAB on group detail
**Current state.** Only shell has a FAB
(`shell_screen.dart:38`). Group detail has a "+ Add" inline button
(line 170).

**Decision.** Add a `FloatingActionButton.extended` on group detail
that opens `AddExpenseScreen(prefilledGroup: group)`. Remove or
demote the inline `+ Add` to avoid duplication. Shell FAB remains for
"any expense" flows.

**Status (2026-05-03).** Done. Extended FAB ("Add expense", accent)
added on `GroupDetailScreen`; the inline `+ Add` action was dropped
from the Expenses section header so the FAB is the single entry point.
The shell FAB is hidden underneath since pushed routes cover the shell.
The actual constructor param is `preselectedGroup` (not
`prefilledGroup` as the plan named it).

### 4.3 Group member CRUD
**Current state.** `addMemberToGroup` exists in `firestore_service`. No
UI for member management inside group detail.

**Decision.** Add a "Members" section action: tap → bottom sheet with
- list of current members (real + ghost)
- "Add member" → search by phone (real) or "Create ghost" (name only)
- swipe-to-remove (or trailing × icon) on each member, with confirmation
- "Leave group" if current user is a member

Update Firestore rules to permit member removal only by group `createdBy`
(or by self for "leave"). Add `removeMemberFromGroup(groupId, uid)` to
service. When removing a member with non-zero balance, block with a
toast: "Settle their balance first."

**Status (2026-05-03).** Done. New `_showMembersSheet` on
`GroupDetailScreen` (entered via the Members section header's "Manage"
action AND from the kebab menu's "Manage members" tile, which replaces
the duplicate "Add member" entry). Owner sees "Remove" on every other
member; non-owners see "Leave" on their own row; owners can't leave (no
action shown for self — they delete/transfer instead). Removal is
gated client-side by `provider.balances[uid].abs() > 0.01` with the
"Settle their balance first." snackbar. Confirmation dialog before
both Remove and Leave. After self-leave the screen pops back to the
shell automatically. `removeMemberFromGroup` already existed on
`GroupsService`; doc comment updated to describe the new owner-OR-self
authorization. `firestore.rules` extended with a third clause on
`groups.update` that admits a self-leave (only diff: caller no longer
in `memberIds`; owner / archived / other members untouched). Deploy
with `firebase deploy --only firestore:rules`.

---

## Cluster 5 — Friends & Home

### 5.1 Fix friends list source
**Current state.** `friends_screen.dart` derives from
`AppProvider.friendBalances` which is computed from `_balances` map
(only includes users with non-zero balance > 0.01). Plus an explicitly-
added picker. Ghosts don't appear because of the type bug in 1.3.

**Decision.** Source = union of:
- users with non-zero balance (real + ghost)
- explicitly added via picker
- ghosts the current user has created (`getGhostsCreatedBy(uid)`)

Render in two sections: "Friends" (real) and "Ghosts" (with a
"Claim/Invite" CTA per ghost). Keep the existing filter chips (Owed /
You owe / Settled).

**Status (2026-05-03).** Done. `AppProvider` gained a
`ghostsCreatedBy(uid)` subscription and a `friends` getter that unions
`friendBalances` with zero-balance ghosts the user has created. Friends
screen renders two sections (Friends / Ghosts) over the same filter
chips; ghost rows show an "Invite" CTA in place of a balance badge.
The picker exclusion list now uses the unified `friends` so already-
added ghosts don't reappear in the search results. Note: persistent
"explicitly added real friends" (real users with zero balance picked
via search) still requires a per-user `friendUids` field that's out
of scope for this pass — the picker keeps the existing snackbar nudge.

### 5.2 Tappable home tiles → per-friend breakdown
**Current state.** `home_screen.dart:74-89` — tiles are static
containers, no `InkWell`.

**Decision.** Wrap each in `InkWell`. On tap, push a new screen
`OwedBreakdownScreen(direction: Direction.owedToMe | iOwe)` that lists
each friend with the amount they owe (or you owe them) in that
direction only. Reuses `friendBalances` filtered by sign.

Add `lib/screens/owed_breakdown_screen.dart`.

**Status (2026-05-03).** Done. `_MiniBalanceTile` rebuilt as a
`Material + InkWell` so taps ripple. Each tile pushes
`OwedBreakdownScreen` with the matching `BreakdownDirection`. The new
screen lists each friend (sorted by absolute amount), shows a hero
total in the direction's accent color, and tapping a row jumps to
`SettleScreen` for that friend.

### 5.3 Wire "See all"
**Current state.** `home_screen.dart:137` — `onAction: () {}` stub.

**Decision.** "See all" on the recent-expenses card pushes the
`ActivityScreen` (or jumps to the Activity tab in shell — pick
whichever doesn't break the back stack; tab-switch via shell controller
is preferable).

**Status (2026-05-03).** Done via tab switch. `ShellScreen` exposes a
public `static final ValueNotifier<int> tabIndex` and named-tab
constants (`homeTab`, `activityTab`, …). Shell wraps its body in a
`ValueListenableBuilder<int>` so external mutations flip the
IndexedStack live. Home's "See all" sets
`ShellScreen.tabIndex.value = ShellScreen.activityTab` — no Navigator
push, shell chrome / bottom nav / FAB stay in place.

### 5.4 Hide bell icon
**Current state.** `home_screen.dart:46` — `_NotifButton` with empty
`onTap`.

**Decision.** Remove from the AppBar entirely until notifications are
real. Re-introduce in a future PR with the notifications surface.

**Status (2026-05-03).** Done. `_NotifButton` widget removed entirely
from `home_screen.dart`; the header collapses to a single-column greeting.

---

## Cluster 6 — Activity & expense lists

### 6.1 Interleave settlements in expense lists
**Current state.** Activity screen has separate Expenses / Payments
tabs. Home and group detail show only expenses; settlements live only on
the Payments tab.

**Decision.** Unified list item shape: `LedgerEntry` (sealed) with
`ExpenseEntry(Expense)` and `SettlementEntry(Settlement)` variants.
Sorted by date desc. Settlements render with:
- a different leading icon (✓ vs receipt)
- a "Paid" pill badge
- muted text style
- "Marked paid" label instead of amount split

Apply on home recent-expenses card and group detail expenses card.
Keep the Activity tabs as filtered views over the same unified list.

---

## Cluster 7 — Account/Settings (new screen)

**Current state.** Absent.

**Decision.** New `lib/screens/account_screen.dart`. Entry point: avatar
icon top-right of home AppBar (replaces the bell). Sections:
- Profile: display name (editable, write to `users/{uid}`),
  phone (`countryCode` + `phoneNumber`, read-only post-OTP),
  email (read-only).
- Preferences: default currency dropdown.
- Account: sign out, delete account (calls `purge_deleted` Cloud
  Function — see `functions/src/purge_deleted.ts`).

---

## Implementation order

1. Cluster 1.1 — paidByUserId removal (blocker for all expense rendering).
2. Cluster 1.3 — AppUser/GhostUser separation (unblocks ghost name + friends list).
3. Cluster 1.2 — phone split (small, isolated).
4. Cluster 2.1, 2.2, 2.3, 2.4 — theme + amount/currency UI (independent, parallelizable).
5. Cluster 3 — add expense flow (depends on 1.1 + 1.3).
6. Cluster 4 — group detail (4.1 will reveal itself after 1.1; 4.2 + 4.3 follow).
7. Cluster 5 — friends + home (5.1 depends on 1.3; rest independent).
8. Cluster 6 — ledger interleave (depends on stable expense + settlement shapes).
9. Cluster 7 — account screen.

## Cross-cutting checklist

After each cluster:
- [ ] `flutter analyze` clean
- [ ] `flutter test` passes
- [ ] App launches on iOS + Android
- [ ] No new orange/yellow analyzer warnings

After all clusters:
- [ ] Repo-wide grep for `paidByUserId` returns zero hits.
- [ ] Repo-wide grep for `isGhost` on `AppUser` returns zero hits.
- [ ] All theme colors come from `AppTheme.*` tokens (no inline hex).
- [ ] Firestore rules deploy cleanly (`firebase deploy --only firestore:rules`).
- [ ] All composite indexes still resolve (`firebase deploy --only firestore:indexes`).

## Successor-tool notes

If picking this up mid-stream:
1. Read `CLAUDE.md` first — its invariants are non-negotiable.
2. Run `git log --oneline -20` to see how far the prior session got.
3. Check the live task list (the harness's TaskList tool) — task statuses
   reflect real progress.
4. Start the next `pending` task in the order defined above.
5. After each task, update its status to `completed` and commit with a
   message that names the cluster + sub-task (e.g.
   `cluster-1.1: drop paidByUserId, denormalize paidByIds`).
