const assert = require('node:assert/strict');
const path = require('node:path');
const { test, beforeEach } = require('node:test');

const INCREMENT = Symbol('increment');
const SERVER_TIME = Symbol('serverTime');
let store;

function merge(target, data) {
  for (const [field, value] of Object.entries(data)) {
    if (value && value[INCREMENT] !== undefined) target[field] = (Number(target[field]) || 0) + value[INCREMENT];
    else if (value === SERVER_TIME) target[field] = new Date();
    else if (value && typeof value === 'object' && !(value instanceof Date)) {
      target[field] = merge({ ...(target[field] || {}) }, value);
    } else target[field] = value;
  }
  return target;
}

function docRef(collection, id) {
  const key = `${collection}/${id}`;
  return {
    key,
    async get() {
      const data = store.get(key);
      return { exists: data !== undefined, data: () => (data ? { ...data } : undefined) };
    },
  };
}

const firestore = {
  collection: (name) => ({ doc: (id) => docRef(name, id) }),
  async runTransaction(fn) {
    const writes = [];
    const tx = {
      get: (ref) => ref.get(),
      set: (ref, data, options = {}) => writes.push(() => {
        store.set(ref.key, merge(options.merge ? { ...(store.get(ref.key) || {}) } : {}, data));
      }),
    };
    const result = await fn(tx);
    writes.forEach((write) => write());
    return result;
  },
};
const fakeAdmin = {
  firestore: Object.assign(() => firestore, {
    FieldValue: { serverTimestamp: () => SERVER_TIME, increment: (n) => ({ [INCREMENT]: n }) },
  }),
};

const authPath = require.resolve(path.join(__dirname, '../../server/auth.js'));
require.cache[authPath] = {
  id: authPath, filename: authPath, loaded: true,
  exports: { getFirebaseAdmin: () => fakeAdmin, requireUser: async () => null },
};
const { istDayKey } = require('../../server/admin');
const trackVisit = require('../../api/track-visit');

function call(body, method = 'POST') {
  return new Promise((resolve) => {
    const res = {
      statusCode: 200,
      setHeader() {},
      status(code) { this.statusCode = code; return this; },
      json(payload) { resolve({ status: this.statusCode, body: payload }); return this; },
      end() { resolve({ status: this.statusCode }); return this; },
    };
    trackVisit({ method, headers: {}, body }, res);
  });
}

const ID = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';

beforeEach(() => { store = new Map(); });

test('first visit counts a new visitor', async () => {
  const result = await call({ visitorId: ID, platform: 'android' });
  assert.deepEqual(result, { status: 200, body: { counted: true } });
  const day = istDayKey();
  assert.equal(store.get('site_stats/total').uniqueVisitors, 1);
  assert.equal(store.get('site_stats/total').visitDays, 1);
  assert.equal(store.get(`site_stats_daily/${day}`).visitors, 1);
  assert.equal(store.get(`site_stats_daily/${day}`).newVisitors, 1);
  assert.equal(store.get(`site_stats_daily/${day}`).byPlatform.android, 1);
  assert.equal(store.get(`site_visitors/${ID}`).lastDay, day);
});

test('the same visitor is counted once per day', async () => {
  await call({ visitorId: ID, platform: 'ios' });
  const again = await call({ visitorId: ID, platform: 'ios' });
  assert.equal(again.body.counted, false);
  assert.equal(store.get('site_stats/total').visitDays, 1);
  assert.equal(store.get(`site_stats_daily/${istDayKey()}`).visitors, 1);
});

test('a returning visitor on a later day is not a new unique visitor', async () => {
  store.set(`site_visitors/${ID}`, { firstDay: '2020-01-01', lastDay: '2020-01-01' });
  store.set('site_stats/total', { uniqueVisitors: 5, visitDays: 9 });
  const result = await call({ visitorId: ID, platform: 'web' });
  assert.equal(result.body.counted, true);
  assert.equal(store.get('site_stats/total').uniqueVisitors, 5);
  assert.equal(store.get('site_stats/total').visitDays, 10);
  assert.equal(store.get(`site_stats_daily/${istDayKey()}`).newVisitors, 0);
});

test('different visitors add up', async () => {
  await call({ visitorId: ID, platform: 'android' });
  await call({ visitorId: 'bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee', platform: 'web' });
  const daily = store.get(`site_stats_daily/${istDayKey()}`);
  assert.equal(daily.visitors, 2);
  assert.deepEqual(daily.byPlatform, { android: 1, web: 1 });
});

test('rejects malformed ids and wrong methods; unknown platform falls back to web', async () => {
  assert.equal((await call({ visitorId: 'short' })).status, 400);
  assert.equal((await call({})).status, 400);
  assert.equal((await call({ visitorId: '../../etc/passwd/../../xxxxxxxxxxxx' })).status, 400);
  assert.equal((await call({ visitorId: ID }, 'GET')).status, 405);
  await call({ visitorId: ID, platform: '<script>' });
  assert.equal(store.get(`site_visitors/${ID}`).platform, 'web');
});
