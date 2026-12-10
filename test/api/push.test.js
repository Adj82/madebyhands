const assert = require('node:assert/strict');
const path = require('node:path');
const { test, beforeEach } = require('node:test');

const SERVER_TIME = Symbol('serverTime');
let store;
let sentMulticasts;
let sentTopics;
let failingTokens;
let currentUser;

// Minimal Firestore double: top-level docs plus one level of subcollection.
function snapshotOf(key) {
  const data = store.get(key);
  const id = key.split('/').pop();
  return { id, exists: data !== undefined, data: () => (data ? { ...data } : undefined), ref: docRef(key) };
}
function docRef(key) {
  return {
    key,
    async get() { return snapshotOf(key); },
    async set(data) { store.set(key, Object.fromEntries(Object.entries(data).map(([k, v]) => [k, v === SERVER_TIME ? new Date() : v]))); },
    async delete() { store.delete(key); },
    collection: (name) => collectionRef(`${key}/${name}`),
  };
}
function collectionRef(prefix, filters = [], max = Infinity) {
  const run = () => {
    const depth = prefix.split('/').length + 1;
    let docs = [...store.keys()]
      .filter((key) => key.startsWith(`${prefix}/`) && key.split('/').length === depth)
      .map(snapshotOf);
    for (const [field, op, value] of filters) {
      docs = docs.filter((doc) => {
        const actual = doc.data()[field];
        return op === 'in' ? value.includes(actual) : actual === value;
      });
    }
    return docs.slice(0, max);
  };
  return {
    doc: (id) => docRef(`${prefix}/${id}`),
    where: (field, op, value) => collectionRef(prefix, [...filters, [field, op, value]], max),
    limit: (n) => collectionRef(prefix, filters, n),
    async get() { const docs = run(); return { docs, empty: docs.length === 0 }; },
  };
}
const firestore = { collection: (name) => collectionRef(name) };
const fakeAdmin = {
  firestore: Object.assign(() => firestore, { FieldValue: { serverTimestamp: () => SERVER_TIME } }),
  messaging: () => ({
    async sendEachForMulticast(message) {
      sentMulticasts.push(message);
      const responses = message.tokens.map((token) => (failingTokens[token]
        ? { success: false, error: { code: failingTokens[token] } }
        : { success: true }));
      return {
        responses,
        successCount: responses.filter((r) => r.success).length,
        failureCount: responses.filter((r) => !r.success).length,
      };
    },
    async send(message) { sentTopics.push(message); return 'projects/x/messages/1'; },
  }),
};

const authPath = require.resolve(path.join(__dirname, '../../server/auth.js'));
require.cache[authPath] = {
  id: authPath, filename: authPath, loaded: true,
  exports: { getFirebaseAdmin: () => fakeAdmin, requireUser: async () => currentUser },
};
const sendPush = require('../../api/send-push');
const broadcastPush = require('../../api/broadcast-push');

function call(handler, body, method = 'POST') {
  return new Promise((resolve) => {
    const res = {
      statusCode: 200,
      setHeader() {},
      status(code) { this.statusCode = code; return this; },
      json(payload) { resolve({ status: this.statusCode, body: payload }); return this; },
      end() { resolve({ status: this.statusCode }); return this; },
    };
    handler({ method, headers: {}, body }, res);
  });
}

beforeEach(() => {
  store = new Map();
  sentMulticasts = [];
  sentTopics = [];
  failingTokens = {};
  currentUser = { uid: 'buyer-1', email: 'buyer@example.com' };
  store.set('users/buyer-1', { name: 'Asha', role: 'buyer', email: 'buyer@example.com' });
  store.set('users/buyer-2', { name: 'Ravi', role: 'buyer', email: 'ravi@example.com' });
  store.set('users/creator-1', { name: 'Clay', role: 'creator', email: 'clay@example.com' });
  store.set('users/admin-1', { name: 'Admin', role: 'admin', email: 'admin@example.com' });
  store.set('users/boss', { name: 'Boss', role: 'buyer', email: 'adhirajjain364@gmail.com' });
  store.set('users/buyer-1/devices/tok-b1', { token: 'tok-b1' });
  store.set('users/buyer-2/devices/tok-b2', { token: 'tok-b2' });
  store.set('users/creator-1/devices/tok-c1', { token: 'tok-c1' });
  store.set('users/creator-1/devices/tok-c1b', { token: 'tok-c1b' });
  store.set('users/admin-1/devices/tok-a1', { token: 'tok-a1' });
  store.set('users/boss/devices/tok-boss', { token: 'tok-boss' });
  store.set('orders/o1', { buyerId: 'buyer-1', creatorId: 'creator-1' });
});

test('a creator can push to the buyer of their order, to every device', async () => {
  currentUser = { uid: 'creator-1', email: 'clay@example.com' };
  const result = await call(sendPush, {
    targetUserId: 'buyer-1', title: 'Order Status Updated', message: 'Shipped', category: 'order', targetId: 'o1',
  });
  assert.deepEqual(result, { status: 200, body: { sent: 1, failed: 0 } });
  const sent = sentMulticasts[0];
  assert.deepEqual(sent.tokens, ['tok-b1']);
  assert.equal(sent.notification.title, 'Order Status Updated');
  assert.deepEqual(sent.data, { category: 'order', targetId: 'o1' });
  assert.equal(sent.android.notification.channelId, 'high_importance_channel');
});

test('a buyer can push to the creator they ordered from, reaching both devices', async () => {
  const result = await call(sendPush, { targetUserId: 'creator-1', title: 'Hi', message: 'Question' });
  assert.equal(result.body.sent, 2);
});

test('strangers cannot be notified by non-admins', async () => {
  const result = await call(sendPush, { targetUserId: 'buyer-2', title: 'Hi', message: 'Spam' });
  assert.equal(result.status, 403);
  assert.equal(sentMulticasts.length, 0);
});

test('anyone can notify the admin team: role admins and listed super-admin emails', async () => {
  const result = await call(sendPush, { targetUserId: 'admin', title: 'Ticket', message: 'New' });
  assert.equal(result.status, 200);
  assert.deepEqual(sentMulticasts[0].tokens.sort(), ['tok-a1', 'tok-boss']);
});

test('anyone can notify themselves', async () => {
  const result = await call(sendPush, { targetUserId: 'buyer-1', title: 'Ticket created', message: 'ok' });
  assert.equal(result.body.sent, 1);
});

test('admins can notify any user', async () => {
  currentUser = { uid: 'admin-1', email: 'admin@example.com' };
  const result = await call(sendPush, { targetUserId: 'buyer-2', title: 'Hello', message: 'From admin' });
  assert.equal(result.body.sent, 1);
});

test('a user with no registered device is a quiet success', async () => {
  currentUser = { uid: 'admin-1', email: 'admin@example.com' };
  store.set('users/nodevice', { role: 'buyer' });
  const result = await call(sendPush, { targetUserId: 'nodevice', title: 'x', message: 'y' });
  assert.deepEqual(result.body, { sent: 0, failed: 0 });
  assert.equal(sentMulticasts.length, 0);
});

test('dead tokens are pruned, working ones kept', async () => {
  failingTokens['tok-c1b'] = 'messaging/registration-token-not-registered';
  const result = await call(sendPush, { targetUserId: 'creator-1', title: 'x', message: 'y' });
  assert.deepEqual(result.body, { sent: 1, failed: 1 });
  assert.equal(store.has('users/creator-1/devices/tok-c1b'), false);
  assert.equal(store.has('users/creator-1/devices/tok-c1'), true);
});

test('other failures keep the token', async () => {
  failingTokens['tok-c1'] = 'messaging/internal-error';
  await call(sendPush, { targetUserId: 'creator-1', title: 'x', message: 'y' });
  assert.equal(store.has('users/creator-1/devices/tok-c1'), true);
});

test('validates input and caps lengths', async () => {
  assert.equal((await call(sendPush, { title: 'x', message: 'y' })).status, 400);
  assert.equal((await call(sendPush, { targetUserId: 'buyer-1' })).status, 400);
  assert.equal((await call(sendPush, { targetUserId: 'a/b', title: 'x' })).status, 400);
  assert.equal((await call(sendPush, { targetUserId: 'buyer-1', title: 'x' }, 'GET')).status, 405);
  await call(sendPush, { targetUserId: 'buyer-1', title: 't'.repeat(500), message: 'm'.repeat(5000) });
  assert.equal(sentMulticasts[0].notification.title.length, 100);
  assert.equal(sentMulticasts[0].notification.body.length, 400);
});

test('requires a signed-in caller', async () => {
  currentUser = null;
  const result = await new Promise((resolve) => {
    const res = { setHeader() {}, status() { return this; }, json: resolve, end: resolve };
    sendPush({ method: 'POST', headers: {}, body: { targetUserId: 'admin', title: 'x' } }, res)
      .then(() => resolve('returned'));
  });
  assert.equal(result, 'returned');
  assert.equal(sentMulticasts.length, 0);
});

test('broadcast: admins send to the announcements topic and it is recorded', async () => {
  currentUser = { uid: 'admin-1', email: 'admin@example.com' };
  const result = await call(broadcastPush, { title: 'Festive sale', message: 'Up to 20% off this week' });
  assert.deepEqual(result, { status: 200, body: { sent: true } });
  assert.equal(sentTopics[0].topic, 'announcements');
  assert.equal(sentTopics[0].data.category, 'announcement');
  const record = [...store.entries()].find(([key]) => key.startsWith('broadcasts/'))[1];
  assert.equal(record.title, 'Festive sale');
  assert.equal(record.sentBy, 'admin-1');
});

test('broadcast: non-admins are refused and nothing is sent', async () => {
  const result = await call(broadcastPush, { title: 'x', message: 'y' });
  assert.equal(result.status, 403);
  assert.equal(sentTopics.length, 0);
});

test('broadcast: needs both title and message', async () => {
  currentUser = { uid: 'admin-1', email: 'admin@example.com' };
  assert.equal((await call(broadcastPush, { title: 'only title' })).status, 400);
  assert.equal(sentTopics.length, 0);
});
