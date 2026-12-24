# SettleUp — Flutter + Firebase Setup Guide

## Project Structure

```
settle_up/
├── pubspec.yaml                        # Dependencies
├── firestore.rules                     # Security rules
├── lib/
│   ├── main.dart                       # Entry point + router
│   ├── theme.dart                      # Dark monochromatic theme
│   ├── models/
│   │   └── models.dart                 # AppUser, Group, Expense, Settlement, FriendBalance
│   ├── services/
│   │   ├── auth_service.dart           # Email + Google auth
│   │   └── firestore_service.dart      # All Firestore CRUD + balance computation
│   ├── providers/
│   │   └── app_provider.dart           # ChangeNotifier state management
│   ├── widgets/
│   │   └── common_widgets.dart         # Reusable UI components
│   └── screens/
│       ├── shell_screen.dart           # Bottom nav shell + FAB
│       ├── home_screen.dart            # Balance hero, settle cards, recent expenses
│       ├── activity_screen.dart        # Full expense + payment history
│       ├── add_expense_screen.dart     # 2-step expense creation
│       ├── settle_screen.dart          # Settle up flow
│       ├── expense_detail_screen.dart  # Expense breakdown + delete
│       ├── auth/
│       │   └── login_screen.dart       # Sign up / sign in
│       ├── groups/
│       │   ├── groups_screen.dart      # Group list + create
│       │   └── group_detail_screen.dart
│       └── friends/
│           └── friends_screen.dart     # Friends + balances
```

---

## Firestore Data Model

```
users/{userId}
  name:         string
  email:        string
  photoUrl:     string | null
  createdAt:    timestamp

groups/{groupId}
  name:         string
  emoji:        string
  memberIds:    string[]
  createdBy:    string (userId)
  createdAt:    timestamp
  totalAmount:  number
  settledAmount: number

expenses/{expenseId}
  title:          string
  emoji:          string
  amount:         number
  groupId:        string
  groupName:      string
  paidByUserId:   string
  paidByName:     string
  splits:         [{userId, amount}]
  splitType:      "equally" | "exact" | "percent"
  participantIds: string[]           ← for Firestore array-contains queries
  date:           timestamp
  createdAt:      timestamp

settlements/{settlementId}
  fromUserId:     string
  fromUserName:   string
  toUserId:       string
  toUserName:     string
  amount:         number
  method:         "bankTransfer" | "debitCard" | "cash"
  groupId:        string | null
  participantIds: string[]
  date:           timestamp
```

---

## Step-by-step Firebase Setup

### 1. Create a Firebase project

1. Go to [console.firebase.google.com](https://console.firebase.google.com)
2. Click **Add project** → name it `settle-up`
3. Disable Google Analytics (optional) → **Create project**

---

### 2. Enable Authentication

1. In Firebase Console → **Authentication** → **Get started**
2. **Sign-in method** tab → enable:
   - **Email/Password**
   - **Google** (set a support email)
3. Under **Settings → Authorized domains**, add your domain if needed

---

### 3. Create Firestore Database

1. **Firestore Database** → **Create database**
2. Choose **Production mode** (we'll add rules next)
3. Select a region close to your users → **Done**

---

### 4. Deploy security rules

Copy the contents of `firestore.rules` into the **Rules** tab of your Firestore database, then click **Publish**.

Or install the Firebase CLI and run:
```bash~
npm install -g firebase-tools
firebase login
firebase init firestore
firebase deploy --only firestore:rules
```

---

### 5. Create Firestore Indexes

In **Firestore → Indexes → Composite**, add:

| Collection   | Fields                                      | Query scope |
|--------------|---------------------------------------------|-------------|
| expenses     | participantIds (Arrays), date (Desc)        | Collection  |
| expenses     | groupId (Asc), date (Desc)                  | Collection  |
| settlements  | participantIds (Arrays), date (Desc)        | Collection  |
| settlements  | fromUserId (Asc), date (Desc)               | Collection  |
| settlements  | toUserId (Asc), date (Desc)                 | Collection  |
| groups       | memberIds (Arrays), createdAt (Desc)        | Collection  |

---

### 6. Add Flutter app to Firebase

#### Android
1. Firebase Console → **Project settings** → **Add app** → Android
2. Package name: `in.co.thevibecoder.settleup` (or your own)
3. Download `google-services.json`
4. Place it at `android/app/google-services.json`
5. In `android/build.gradle` add:
   ```groovy
   classpath 'com.google.gms:google-services:4.4.0'
   ```
6. In `android/app/build.gradle` add at the bottom:
   ```groovy
   apply plugin: 'com.google.gms.google-services'
   ```

#### iOS
1. Firebase Console → **Add app** → iOS
2. Bundle ID: `com.example.settleUp`
3. Download `GoogleService-Info.plist`
4. Drag it into `ios/Runner/` in Xcode
5. Run `cd ios && pod install`

---

### 7. Configure Google Sign-In (iOS)

In `ios/Runner/Info.plist` add your reversed client ID:
```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>YOUR_REVERSED_CLIENT_ID</string>
      <!-- Find this in GoogleService-Info.plist → REVERSED_CLIENT_ID -->
    </array>
  </dict>
</array>
```

---

### 8. Install dependencies and run

```bash
cd settle_up
flutter pub get
flutter run
```

---

## Features

| Feature | Details |
|---|---|
| **Authentication** | Email/password + Google Sign-In |
| **Balance tracking** | Real-time net balance computed from expenses + settlements |
| **Groups** | Create groups with emoji, add members, track group totals |
| **Expenses** | Add expenses, split equally / exact amounts / by percent |
| **Settle up** | Record payments via bank transfer, debit card, or cash |
| **Activity feed** | Full history of expenses and payments |
| **Friends** | View per-friend balances, filter by owed/owing/settled |

---

## Recommended Next Steps

- **Push notifications** — Use `firebase_messaging` to notify users when added to an expense
- **Deep linking** — Share group invite links
- **Offline support** — Firestore's offline cache works automatically; add a connectivity banner
- **Recurring expenses** — Add a `recurrence` field to expenses
- **Receipt photos** — Use `firebase_storage` + `image_picker` to attach receipts
- **Currency support** — Add a `currency` field and a conversion service
- **Export to CSV** — Let users download their expense history
