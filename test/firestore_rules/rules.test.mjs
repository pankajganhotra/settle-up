import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, updateDoc, getDoc, deleteDoc, Timestamp } from 'firebase/firestore';
import { readFileSync } from 'node:fs';

const env = await initializeTestEnvironment({
  projectId: 'demo-settleup',
  firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
});

const ALICE = 'alice', BOB = 'bob', EVE = 'eve', CAROL = 'carol';
const tok = (email, verified = true) => ({ email, email_verified: verified });
const db = (uid, email, verified) => env.authenticatedContext(uid, tok(email, verified)).firestore();
const alice = db(ALICE, 'alice@x.com');           // creates the ghost
const bob = db(BOB, 'Bob@X.com');                 // ghost's real person (mixed case in token)
const eve = db(EVE, 'eve@x.com');                 // attacker
const carol = db(CAROL, 'carol@x.com');
const bobUnverified = db(BOB, 'bob@x.com', false);

const results = [];
async function check(name, p, expect) {
  try { await (expect ? assertSucceeds(p) : assertFails(p)); results.push(`PASS ${name}`); }
  catch (e) { results.push(`FAIL ${name}: ${e.message.split('\n')[0]}`); }
}

await env.withSecurityRulesDisabled(async (ctx) => {
  const a = ctx.firestore();
  await setDoc(doc(a, 'ghosts/g1'), { name: 'Bob', email: 'bob@x.com', createdByUid: ALICE, createdAt: Timestamp.now() });
  await setDoc(doc(a, 'groups/grp'), { name: 'Trip', createdBy: ALICE, archived: false, memberIds: [ALICE, CAROL, 'g1'] });
  await setDoc(doc(a, 'expenses/e1'), {
    groupId: 'grp', createdBy: ALICE, participantIds: [ALICE, CAROL, 'g1'], paidByIds: [ALICE],
    paidByShares: [{ userId: ALICE, amount: 90 }], splits: [{ userId: ALICE, amount: 30 }, { userId: CAROL, amount: 30 }, { userId: 'g1', amount: 30 }],
  });
  await setDoc(doc(a, 'settlements/s1'), { fromUserId: 'g1', toUserId: ALICE, amount: 20, participantIds: [ALICE, 'g1'], createdBy: ALICE });
  await setDoc(doc(a, 'users/alice'), { name: 'Alice', email: 'alice@x.com' });
});

// Profiles: email must match the verified token email.
await check('bob creates own profile with token email', setDoc(doc(bob, 'users/bob'), { name: 'Bob', email: 'bob@x.com' }), true);
await check('eve cannot create profile with bob email', setDoc(doc(eve, 'users/eve'), { name: 'E', email: 'bob@x.com' }), false);
await check('bob cannot change his email', updateDoc(doc(bob, 'users/bob'), { email: 'other@x.com' }), false);
await check('unverified user cannot read anything', getDoc(doc(bobUnverified, 'users/alice')), false);

// Claim.
await check('eve cannot claim bob ghost', updateDoc(doc(eve, 'ghosts/g1'), { claimedByUid: EVE }), false);
await check('bob cannot claim ghost for someone else', updateDoc(doc(bob, 'ghosts/g1'), { claimedByUid: EVE }), false);
await check('carol hand-over refused before claim', updateDoc(doc(carol, 'groups/grp'), { memberIds: [ALICE, CAROL, BOB], claimedGhostId: 'g1' }), false);
await check('bob claims his ghost', updateDoc(doc(bob, 'ghosts/g1'), { claimedByUid: BOB }), true);
await check('eve cannot re-claim', updateDoc(doc(eve, 'ghosts/g1'), { claimedByUid: EVE }), false);
await check('alice cannot reset claim', updateDoc(doc(alice, 'ghosts/g1'), { claimedByUid: null }), false);

// Hand-over.
const exp = (who) => ({ participantIds: [ALICE, CAROL, who], paidByIds: [ALICE], paidByShares: [{ userId: ALICE, amount: 90 }],
  splits: [{ userId: ALICE, amount: 30 }, { userId: CAROL, amount: 30 }, { userId: who, amount: 30 }], claimedGhostId: 'g1' });
await check('carol swap to wrong uid refused', updateDoc(doc(carol, 'expenses/e1'), exp(EVE)), false);
await check('carol cannot sneak other fields into swap', updateDoc(doc(carol, 'expenses/e1'), { ...exp(BOB), title: 'hacked' }), false);
await check('carol group swap to wrong uid refused', updateDoc(doc(carol, 'groups/grp'), { memberIds: [ALICE, CAROL, EVE], claimedGhostId: 'g1' }), false);
await check('eve (outsider) cannot swap group', updateDoc(doc(eve, 'groups/grp'), { memberIds: [ALICE, CAROL, BOB], claimedGhostId: 'g1' }), false);
await check('carol swaps group ghost -> bob', updateDoc(doc(carol, 'groups/grp'), { memberIds: [ALICE, CAROL, BOB], claimedGhostId: 'g1' }), true);
await check('carol swaps expense ghost -> bob', updateDoc(doc(carol, 'expenses/e1'), exp(BOB)), true);
await check('settlement swap cannot change amount', updateDoc(doc(alice, 'settlements/s1'), {
  participantIds: [ALICE, BOB], fromUserId: BOB, amount: 1, claimedGhostId: 'g1' }), false);
await check('alice swaps settlement ghost -> bob', updateDoc(doc(alice, 'settlements/s1'), {
  participantIds: [ALICE, BOB], fromUserId: BOB, claimedGhostId: 'g1' }), true);
await check('bob now reads the group', getDoc(doc(bob, 'groups/grp')), true);
await check('bob now reads the settlement', getDoc(doc(bob, 'settlements/s1')), true);

// Account deletion.
await check('eve cannot delete bob profile', deleteDoc(doc(eve, 'users/bob')), false);
await check('bob deletes own profile', deleteDoc(doc(bob, 'users/bob')), true);

console.log(results.join('\n'));
await env.cleanup();
process.exit(results.some((r) => r.startsWith('FAIL')) ? 1 : 0);
