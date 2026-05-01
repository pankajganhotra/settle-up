# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

SettleUp — a Flutter + Firebase app for splitting expenses and settling balances between friends and groups. Dart `>=3.2.0 <4.0.0`, Flutter 3.35+. Tested on iOS, Android, and web targets defined in `pubspec.yaml`.

## Commands

```bash
flutter pub get              # install/refresh deps
flutter analyze              # lint + static analysis (uses analysis_options.yaml + flutter_lints)
flutter test                 # all tests in test/
flutter test test/widget_test.dart -p "name of test"   # single test
flutter run                  # run on default device (use `flutter devices` to list)
flutter run -d chrome        # run on web
flutter build apk / ipa / web / macos
```

Firestore rules / indexes are deployed via the Firebase CLI:

```bash
firebase deploy --only firestore:rules
firebase deploy --only firestore:indexes
```

`firestore.indexes.json` is the source of truth for composite indexes; SETUP.md lists the required ones (all use `participantIds` / `memberIds` array-contains + a date sort).

## Firebase Setup (required before `flutter run` succeeds)

The repo does **not** check in Firebase config files. Without them, `Firebase.initializeApp()` in `main.dart` throws on launch. Before running:

- Android: drop `google-services.json` into `android/app/`
- iOS: drop `GoogleService-Info.plist` into `ios/Runner/` (and add reversed client ID for Google Sign-In per SETUP.md §7)
- Web/macOS: generate `firebase_options.dart` via `flutterfire configure` and pass `options:` to `Firebase.initializeApp()`

Full instructions live in `SETUP.md`.

## Architecture

### State flow — single Provider, derived balances

`AppProvider` (lib/providers/app_provider.dart) is the **only** ChangeNotifier. Every screen reads via `context.watch<AppProvider>()` / `context.read<AppProvider>()`. It owns:

- the auth subscription (`_authService.authStateChanges` → drives `AppState { loading, unauthenticated, authenticated }`)
- live Firestore streams for groups and expenses (re-subscribed in `_initForUser`)
- the `_balances` map, which is **not** stored — it is recomputed by `FirestoreService.computeBalances` from expense splits + settlements. Convention: positive = the other user owes the current user; negative = current user owes them. Any write that affects balances must be followed by `refreshBalances()` (see `addExpense` / `settleUp` for the pattern).

`main.dart`'s `_AppRouter` switches between `_SplashScreen`, `LoginScreen`, and `ShellScreen` purely off `AppState`. Do not introduce a separate Navigator stack for auth; route by state.

### Firestore service is the one I/O boundary

All reads/writes go through `FirestoreService` (lib/services/firestore_service.dart). Two non-obvious invariants the service enforces and any new code must preserve:

1. **`participantIds` denormalization.** Every expense and settlement document must include a `participantIds` array. Queries (`expensesForUser`, `settlementsForUser`, `computeBalances`) and the security rules in `firestore.rules` both depend on it. The `Expense.toMap()` model does *not* include this field; the service patches it in before `batch.set` (see `addExpense` and `recordSettlement`). Any new write path must do the same.
2. **Group totals are mirrored fields.** `groups.totalAmount` and `groups.settledAmount` are kept in sync with expenses/settlements via `FieldValue.increment` inside the same batch as the expense/settlement write. Adding/deleting an expense or recording a settlement must update them atomically.

`getUsersByIds` chunks at 30 to respect Firestore's `whereIn` limit — keep this when adding new bulk-fetch paths.

### Models

`lib/models/models.dart` defines `AppUser`, `Group`, `Expense` (with `SplitType` enum: `equally | exact | percent` and `SplitEntry { userId, amount }`), `Settlement` (with `PaymentMethod`), and the UI-only `FriendBalance`. Splits sum must equal `amount` — this is validated in `add_expense_screen.dart`, not in the service.

### Security rules mirror the participant model

`firestore.rules`: reads on expenses/settlements require `request.auth.uid in resource.data.participantIds`; group reads require membership; writes require the actor be the document's owner field (`createdBy` / `paidByUserId` / `fromUserId`). Settlements are immutable post-create. Any schema change that adds a new collection or write path almost certainly needs a matching rule.

### UI

- `ShellScreen` owns the four tabs (`Home`, `Groups`, `Friends`, `Activity`) via an `IndexedStack` + a center-docked FAB that opens `AddExpenseScreen` as a modal sheet. There is no nested Navigator per tab — pushed routes cover the whole shell.
- Theming: `lib/theme.dart` exposes `AppTheme.dark`, the color tokens (`bg`, `surface`, `accent`, `positive`, `negative`, …), and DM Sans text styles (`headingLarge`, `bodyMedium`, etc.). Use these tokens; do not hardcode hex or `TextStyle(...)` literally.
- Reusable primitives live in `lib/widgets/common_widgets.dart`.
