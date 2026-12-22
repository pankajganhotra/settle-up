# Screenshot harness (TVC-141)

Seeds the Firebase emulators with an INR demo account and shoots Home + the 3 add-expense steps at 390dp @2x, light and dark, into `docs/tvc-141/after-<scheme>-<screen>.png`.

    npm ci
    npm run build:web     # flutter build web with USE_FIREBASE_EMULATORS
    npm run shots         # needs JDK 17+, firebase-tools, Playwright chromium

The emulator banner is hidden by CSS; seed data is fictional (`helpers/seed.ts`).
Other apps: copy `helpers/seed.ts` and adjust the data model and labels.
