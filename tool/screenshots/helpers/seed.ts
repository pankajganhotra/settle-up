// Seeds the Auth + Firestore emulators with an INR demo account (no real data).
const AUTH = 'http://127.0.0.1:9099';
const FS = 'http://127.0.0.1:8190/v1/projects/demo-settleup/databases/(default)/documents';
const H = { 'Content-Type': 'application/json', Authorization: 'Bearer owner' };

export const EMAIL = 'asha@example.com';
export const PASSWORD = 'demo-pass-123';

type V = string | number | boolean | Date | V[] | { [k: string]: V };
function enc(v: V): any {
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, enc(x)])) } };
}
async function put(path: string, data: Record<string, V>) {
  const r = await fetch(`${FS}/${path}`, {
    method: 'PATCH', headers: H,
    body: JSON.stringify({ fields: Object.fromEntries(Object.entries(data).map(([k, x]) => [k, enc(x)])) }),
  });
  if (!r.ok) throw new Error(`${path}: ${r.status} ${await r.text()}`);
}
const daysAgo = (d: number) => new Date(Date.now() - d * 86400000);

export async function seed(): Promise<void> {
  await fetch(`${AUTH}/emulator/v1/projects/demo-settleup/accounts`, { method: 'DELETE' });
  await fetch(`http://127.0.0.1:8190/emulator/v1/projects/demo-settleup/databases/(default)/documents`, { method: 'DELETE' });
  const su = await (await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=x`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: EMAIL, password: PASSWORD, displayName: 'Asha Mehta' }),
  })).json();
  const me = su.localId as string;
  await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/projects/demo-settleup/accounts:update`, {
    method: 'POST', headers: H, body: JSON.stringify({ localId: me, emailVerified: true }),
  });
  const people: Record<string, string> = { Rohan: 'u_rohan', Meera: 'u_meera', Kabir: 'u_kabir' };
  const user = (name: string) => ({
    name, email: `${name.toLowerCase()}@example.com`, phoneNumber: '', photoUrl: '',
    createdAt: daysAgo(60), defaultCurrency: 'INR', fcmTokens: [] as string[], notificationPrefs: {},
  });
  await put(`users/${me}`, { ...user('Asha Mehta'), email: EMAIL });
  for (const [n, id] of Object.entries(people)) await put(`users/${id}`, user(n));
  const groups = [
    { id: 'g_goa', name: 'Goa trip', emoji: '🏖️', members: [me, 'u_rohan', 'u_meera', 'u_kabir'] },
    { id: 'g_flat', name: 'Flat 4B', emoji: '🏠', members: [me, 'u_rohan'] },
  ];
  for (const g of groups) await put(`groups/${g.id}`, {
    name: g.name, emoji: g.emoji, memberIds: g.members, createdBy: me, createdAt: daysAgo(30),
    totalAmount: 0, settledAmount: 0, defaultCurrency: 'INR', archived: false,
  });
  const ex = [
    { id: 'e1', t: 'Beach villa', e: '🏖️', amt: 24000, g: groups[0], payer: me, d: 5 },
    { id: 'e2', t: 'Scooter rental', e: '🛵', amt: 6400, g: groups[0], payer: 'u_rohan', d: 4 },
    { id: 'e3', t: 'Seafood dinner', e: '🦐', amt: 5310, g: groups[0], payer: 'u_meera', d: 3 },
    { id: 'e4', t: 'Electricity bill', e: '💡', amt: 3200, g: groups[1], payer: me, d: 2 },
    { id: 'e5', t: 'Groceries', e: '🛒', amt: 2850, g: groups[1], payer: 'u_rohan', d: 1 },
  ];
  for (const x of ex) {
    const m = x.g.members, share = Math.round((x.amt / m.length) * 100) / 100;
    await put(`expenses/${x.id}`, {
      title: x.t, emoji: x.e, amount: x.amt, groupId: x.g.id, groupName: x.g.name, currency: 'INR',
      createdBy: x.payer, paidByShares: [{ userId: x.payer, amount: x.amt }], paidByIds: [x.payer],
      splits: m.map((u) => ({ userId: u, amount: share })), splitType: 'equally',
      date: daysAgo(x.d), createdAt: daysAgo(x.d), participantIds: m,
    });
  }
}
