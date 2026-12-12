const assert = require('node:assert/strict');
const path = require('node:path');
const { test, beforeEach } = require('node:test');

let currentUser;
const authPath = require.resolve(path.join(__dirname, '../../server/auth.js'));
require.cache[authPath] = {
  id: authPath, filename: authPath, loaded: true,
  exports: {
    getFirebaseAdmin: () => { throw new Error('not used'); },
    requireUser: async (req, res) => {
      if (!currentUser) { res.status(401).json({ error: 'Authentication required' }); return null; }
      return currentUser;
    },
  },
};

const { lookupPincode, reverseGeocode, isInIndia } = require('../../server/address');
const handler = require('../../api/address-lookup');

const INDIA_POST_751024 = [{
  Status: 'Success',
  PostOffice: [
    { Name: 'K I I T', Block: 'Bhubaneswar', District: 'Khorda', State: 'Odisha' },
    { Name: 'Kalarahanga', Block: 'Bhubaneswar', District: 'Khorda', State: 'Odisha' },
    { Name: 'Patia Gds', Block: 'Bhubaneswar', District: 'Khorda', State: 'Odisha' },
  ],
}];

function fakeFetch(routes) {
  const calls = [];
  const impl = async (url, options) => {
    calls.push({ url, options });
    for (const [prefix, body] of routes) {
      if (url.startsWith(prefix)) {
        if (body instanceof Error) throw body;
        return { ok: true, status: 200, json: async () => body };
      }
    }
    return { ok: false, status: 404, json: async () => ({}) };
  };
  impl.calls = calls;
  return impl;
}

beforeEach(() => { currentUser = { uid: 'u1' }; });

test('PIN lookup returns city, state and areas', async () => {
  const fetchImpl = fakeFetch([['https://api.postalpincode.in/pincode/751024', INDIA_POST_751024]]);
  const result = await lookupPincode('751024', fetchImpl);
  assert.deepEqual(result, {
    postalCode: '751024',
    city: 'Bhubaneswar',
    state: 'Odisha',
    areas: ['K I I T', 'Kalarahanga', 'Patia Gds'],
  });
  assert.match(fetchImpl.calls[0].options.headers['User-Agent'], /MadeByHands/);
});

test('falls back to the district when the block is NA', async () => {
  const fetchImpl = fakeFetch([['https://api.postalpincode.in', [{
    Status: 'Success',
    PostOffice: [{ Name: 'A', Block: 'NA', District: 'Mumbai', State: 'Maharashtra' }],
  }]]]);
  assert.equal((await lookupPincode('400001', fetchImpl)).city, 'Mumbai');
});

test('unknown and malformed PIN codes return null', async () => {
  const fetchImpl = fakeFetch([['https://api.postalpincode.in', [{ Status: 'Error', PostOffice: null }]]]);
  assert.equal(await lookupPincode('999999', fetchImpl), null);
  assert.equal(await lookupPincode('012345', fetchImpl), null);
  assert.equal(await lookupPincode('12345', fetchImpl), null);
  assert.equal(fetchImpl.calls.length, 1);
});

test('reverse geocoding builds an address and trusts India Post for state', async () => {
  const fetchImpl = fakeFetch([
    ['https://nominatim.openstreetmap.org/reverse', {
      address: {
        house_number: '12', road: 'KIIT Road', suburb: 'Patia',
        city: 'Bhubaneswar', state: 'Orissa', postcode: '751 024',
      },
    }],
    ['https://api.postalpincode.in/pincode/751024', INDIA_POST_751024],
  ]);
  const result = await reverseGeocode(20.35, 85.81, fetchImpl);
  assert.deepEqual(result, {
    addressLine: '12, KIIT Road, Patia',
    city: 'Bhubaneswar',
    state: 'Odisha',
    postalCode: '751024',
  });
});

test('reverse geocoding still answers when India Post is down', async () => {
  const fetchImpl = fakeFetch([
    ['https://nominatim.openstreetmap.org/reverse', {
      address: { road: 'MG Road', town: 'Indore', state: 'Madhya Pradesh', postcode: '452001' },
    }],
    ['https://api.postalpincode.in', new Error('timeout')],
  ]);
  const result = await reverseGeocode(22.7, 75.8, fetchImpl);
  assert.equal(result.city, 'Indore');
  assert.equal(result.state, 'Madhya Pradesh');
});

test('India bounding box', () => {
  assert.equal(isInIndia(20.3, 85.8), true);
  assert.equal(isInIndia(51.5, -0.1), false);
});

function call(body, method = 'POST') {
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

test('handler validates input before calling anything', async () => {
  assert.equal((await call({ pincode: '12' })).status, 400);
  assert.equal((await call({})).status, 400);
  assert.equal((await call({ latitude: 51.5, longitude: -0.1 })).status, 422);
  assert.equal((await call({ pincode: '751024' }, 'GET')).status, 405);
  currentUser = null;
  assert.equal((await call({ pincode: '751024' })).status, 401);
});
