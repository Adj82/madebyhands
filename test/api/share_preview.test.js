const assert = require('node:assert/strict');
const path = require('node:path');
const { test, beforeEach } = require('node:test');

const { creatorPreview, injectPreview, productPreview } = require('../../server/share');

const PAGE = `<!DOCTYPE html>
<html>
<head>
  <base href="/">
  <meta name="description" content="MadeByHands — a creator-first marketplace for handmade art and crafts.">
  <meta property="og:title" content="MadeByHands — handmade art and crafts">
  <meta property="og:image" content="https://www.madebyhands.shop/icons/Icon-512.png">
  <meta name="twitter:card" content="summary">
  <title>MadeByHands</title>
</head>
<body><script src="flutter_bootstrap.js" async></script></body>
</html>`;

const VASE = {
  isActive: true,
  name: 'Blue Pottery Vase',
  price: 1899,
  creatorName: 'Jaipur Clay Studio',
  description: 'A hand-painted ceramic vase inspired by Jaipur blue pottery.',
  images: ['https://firebasestorage.googleapis.com/v0/b/x/o/vase.jpg?alt=media&token=t'],
};

test('product preview has name, price, maker and first photo', () => {
  const preview = productPreview('vase1', VASE);
  assert.equal(preview.title, 'Blue Pottery Vase · ₹1,899');
  assert.match(preview.description, /^Handmade by Jaipur Clay Studio\. A hand-painted/);
  assert.equal(preview.image, VASE.images[0]);
  assert.equal(preview.path, '/p/vase1');
});

test("the creator's current store name wins over the one saved on the listing", () => {
  const preview = productPreview('v', VASE, 'Renamed Studio');
  assert.match(preview.description, /Handmade by Renamed Studio\./);
});

test('unpublished products and unverified creators get no preview', () => {
  assert.equal(productPreview('x', { ...VASE, isActive: false }), null);
  assert.equal(creatorPreview('c', { name: 'A', verificationStatus: 'In-Process' }), null);
});

test('creator preview uses the shop name, bio and photo', () => {
  const preview = creatorPreview('c1', {
    verificationStatus: 'Verified',
    name: 'Asha',
    businessName: 'Asha Weaves',
    bio: 'Natural-dye baskets from Odisha.',
    profileImage: 'https://example.test/asha.jpg',
  });
  assert.equal(preview.title, 'Asha Weaves on MadeByHands');
  assert.equal(preview.image, 'https://example.test/asha.jpg');
  assert.equal(preview.path, '/s/c1');
});

test('long descriptions are cut at a word boundary', () => {
  const preview = productPreview('v', { ...VASE, creatorName: '', description: 'word '.repeat(100) });
  assert.ok(preview.description.length <= 180);
  assert.ok(preview.description.endsWith('…'));
  assert.ok(!preview.description.includes('wor…'));
});

test('the page keeps loading the app and swaps in the preview tags', () => {
  const html = injectPreview(PAGE, productPreview('vase1', VASE), 'https://www.madebyhands.shop');
  assert.match(html, /<title>Blue Pottery Vase · ₹1,899<\/title>/);
  assert.match(html, /<meta property="og:image" content="https:\/\/firebasestorage[^"]*&amp;token=t">/);
  assert.match(html, /<meta property="og:url" content="https:\/\/www\.madebyhands\.shop\/p\/vase1">/);
  assert.match(html, /<meta name="twitter:card" content="summary_large_image">/);
  // The home-page tags are replaced, not duplicated.
  assert.equal((html.match(/property="og:title"/g) || []).length, 1);
  assert.equal((html.match(/name="twitter:card"/g) || []).length, 1);
  assert.doesNotMatch(html, /Icon-512/);
  assert.match(html, /<base href="\/">/);
  assert.match(html, /flutter_bootstrap\.js/);
});

test('text from the database cannot break out of the tags', () => {
  const html = injectPreview(
    PAGE,
    productPreview('v', { ...VASE, name: '"><script>alert(1)</script>' }),
    'https://www.madebyhands.shop',
  );
  assert.doesNotMatch(html, /<script>alert/);
  assert.match(html, /&quot;&gt;&lt;script&gt;/);
});

test('dollar signs in a name are copied as they are', () => {
  const html = injectPreview(
    PAGE,
    productPreview('v', { ...VASE, name: "Price $& $' $` $$ vase" }),
    'https://www.madebyhands.shop',
  );
  assert.match(html, /<title>Price \$&amp; \$&#39; \$` \$\$ vase · /);
  assert.equal(html.split('</head>').length, 2);
});

test('a product without photos falls back to the logo', () => {
  const html = injectPreview(PAGE, productPreview('v', { ...VASE, images: [] }), 'https://www.madebyhands.shop');
  assert.match(html, /og:image" content="https:\/\/www\.madebyhands\.shop\/icons\/Icon-512\.png"/);
  assert.match(html, /twitter:card" content="summary"/);
});

// ---- handler

let docs;
const authPath = require.resolve(path.join(__dirname, '../../server/auth.js'));
require.cache[authPath] = {
  id: authPath, filename: authPath, loaded: true,
  exports: {
    requireUser: async () => null,
    getFirebaseAdmin: () => ({
      firestore: () => ({
        collection: (name) => ({
          doc: (id) => ({
            get: async () => ({
              id,
              exists: docs.has(`${name}/${id}`),
              data: () => docs.get(`${name}/${id}`),
            }),
          }),
        }),
      }),
    }),
  },
};
const handler = require('../../api/share-preview');

function call(query) {
  return new Promise((resolve) => {
    const headers = {};
    const res = {
      statusCode: 200,
      setHeader(key, value) { headers[key] = value; },
      status(code) { this.statusCode = code; return this; },
      send(body) { resolve({ status: this.statusCode, body, headers }); return this; },
      end() { resolve({ status: this.statusCode, headers }); return this; },
    };
    handler({ method: 'GET', headers: { host: 'www.madebyhands.shop' }, query }, res);
  });
}

beforeEach(() => {
  docs = new Map([['products/vase1', VASE]]);
  global.fetch = async (url) => {
    assert.equal(url, 'https://www.madebyhands.shop/');
    return { ok: true, status: 200, text: async () => PAGE };
  };
});

test('handler serves the app page with the product preview', async () => {
  const result = await call({ product: 'vase1' });
  assert.equal(result.status, 200);
  assert.match(result.body, /<title>Blue Pottery Vase/);
  assert.match(result.headers['Content-Type'], /text\/html/);
});

test('handler serves the plain app for unknown or odd ids', async () => {
  assert.equal((await call({ product: 'missing' })).body, PAGE);
  assert.equal((await call({ product: '../../etc' })).body, PAGE);
  assert.equal((await call({})).body, PAGE);
});
