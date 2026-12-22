export const PROJECT_ID = 'demo-settleup';
export const AUTH_HOST = 'http://127.0.0.1:9099';
export const FIRESTORE_HOST = 'http://127.0.0.1:8190';

export async function resetEmulators(): Promise<void> {
  const auth = await fetch(
    `${AUTH_HOST}/emulator/v1/projects/${PROJECT_ID}/accounts`,
    { method: 'DELETE' },
  );
  if (!auth.ok) throw new Error(`Auth emulator reset failed: ${auth.status}`);
  const db = await fetch(
    `${FIRESTORE_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  if (!db.ok) throw new Error(`Firestore emulator reset failed: ${db.status}`);
}

interface VerificationCode {
  phoneNumber: string;
  code: string;
}

export async function latestSmsCode(phoneNumber: string): Promise<string> {
  const res = await fetch(
    `${AUTH_HOST}/emulator/v1/projects/${PROJECT_ID}/verificationCodes`,
  );
  if (!res.ok) throw new Error(`verificationCodes lookup failed: ${res.status}`);
  const body = (await res.json()) as { verificationCodes: VerificationCode[] };
  const matches = body.verificationCodes.filter(
    (c) => c.phoneNumber === phoneNumber,
  );
  const latest = matches[matches.length - 1];
  if (!latest) throw new Error(`No SMS code emulated for ${phoneNumber}`);
  return latest.code;
}
