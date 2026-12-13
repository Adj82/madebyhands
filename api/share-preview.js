const { getFirebaseAdmin } = require('../server/auth');
const { ID, creatorPreview, injectPreview, productPreview } = require('../server/share');

const HOST = /^[A-Za-z0-9.-]+(:[0-9]+)?$/;
const PAGE_CACHE_MS = 5 * 60 * 1000;
let cachedPage = null;

/** The app's own index.html, fetched from this deployment and cached briefly. */
async function appPage(origin) {
  if (cachedPage && cachedPage.origin === origin && Date.now() - cachedPage.at < PAGE_CACHE_MS) {
    return cachedPage.html;
  }
  const response = await fetch(`${origin}/`, { signal: AbortSignal.timeout(5000) });
  if (!response.ok) throw new Error(`index.html returned HTTP ${response.status}`);
  const html = await response.text();
  cachedPage = { origin, html, at: Date.now() };
  return html;
}

async function findPreview(query) {
  const productId = typeof query.product === 'string' ? query.product.trim() : '';
  const creatorId = typeof query.creator === 'string' ? query.creator.trim() : '';
  if (!ID.test(productId) && !ID.test(creatorId)) return null;
  const firestore = getFirebaseAdmin().firestore();
  if (ID.test(productId)) {
    const doc = await firestore.collection('products').doc(productId).get();
    if (!doc.exists) return null;
    const product = doc.data();
    const ownerId = String(product.creatorUid || product.creatorId || '');
    let makerName = '';
    if (ID.test(ownerId)) {
      try {
        const owner = await firestore.collection('creator_profiles').doc(ownerId).get();
        const profile = owner.exists ? owner.data() : {};
        makerName = String(profile.businessName || profile.name || '').trim();
      } catch (error) {
        // The name saved on the listing is a fine fallback.
      }
    }
    return productPreview(doc.id, product, makerName);
  }
  const doc = await firestore.collection('creator_profiles').doc(creatorId).get();
  return doc.exists ? creatorPreview(doc.id, doc.data()) : null;
}

/**
 * GET /p/<productId> and /s/<creatorId> are routed here (see vercel.json).
 * Always answers with the app page: with the item's preview tags when it is
 * public, otherwise unchanged.
 */
module.exports = async (req, res) => {
  const host = String(req.headers['x-forwarded-host'] || req.headers.host || '');
  const origin = HOST.test(host) ? `https://${host}` : 'https://www.madebyhands.shop';

  let html;
  try {
    html = await appPage(origin);
  } catch (error) {
    console.error('share-preview: could not load the app page:', error.message || error);
    // Fall back to the plain app so the link still works.
    res.setHeader('Location', '/');
    return res.status(302).end();
  }

  let preview = null;
  try {
    preview = await findPreview(req.query || {});
  } catch (error) {
    console.warn('share-preview: lookup failed:', error.message || error);
  }

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  // Short CDN cache so edits to a product show in new shares soon.
  res.setHeader('Cache-Control', 'public, max-age=0, s-maxage=600, stale-while-revalidate=3600');
  return res.status(200).send(preview ? injectPreview(html, preview, origin) : html);
};
