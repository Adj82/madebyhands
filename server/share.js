/**
 * Link previews for shared product and shop links.
 *
 * WhatsApp, Telegram, iMessage and others build a preview from <meta> tags in
 * the page itself and don't run JavaScript, so the single-page web app can't
 * set them. For `/p/<productId>` and `/s/<creatorId>` links (see vercel.json
 * and lib/core/constants/share_links.dart) the server takes the app's own
 * index.html and puts that item's title, description and photo into it.
 * People who open the link get the normal app.
 */

const SITE_NAME = 'MadeByHands';
const DEFAULT_DESCRIPTION = 'A creator-first marketplace for handmade art and crafts.';
const ID = /^[A-Za-z0-9_-]{1,128}$/;

function escapeHtml(value) {
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function shorten(text, max) {
  const clean = String(text || '').replace(/\s+/g, ' ').trim();
  if (clean.length <= max) return clean;
  return `${clean.slice(0, max - 1).replace(/\s+\S*$/, '')}…`;
}

function firstHttpsUrl(values) {
  return (Array.isArray(values) ? values : [values])
    .find((value) => typeof value === 'string' && /^https:\/\//.test(value.trim())) || '';
}

/**
 * Preview fields for a published product, or null. [makerName] is the
 * creator's current public name; it wins over the name saved on the listing,
 * which goes stale when a store is renamed.
 */
function productPreview(id, data, makerName = '') {
  if (!data || data.isActive !== true) return null;
  const name = shorten(data.name || 'Handmade piece', 80);
  const price = Number.isFinite(Number(data.price)) ? Math.round(Number(data.price)) : null;
  const maker = shorten(makerName || data.creatorName || data.artisan || '', 60);
  return {
    title: price !== null ? `${name} · ₹${price.toLocaleString('en-IN')}` : name,
    description: shorten(
      [maker ? `Handmade by ${maker}.` : '', data.description || DEFAULT_DESCRIPTION].join(' '),
      180,
    ),
    image: firstHttpsUrl(data.images),
    path: `/p/${encodeURIComponent(id)}`,
    type: 'product',
  };
}

/** Preview fields for a verified creator's shop, or null. */
function creatorPreview(id, data) {
  if (!data || data.verificationStatus !== 'Verified') return null;
  const name = shorten(data.businessName || data.name || 'An artisan', 80);
  return {
    title: `${name} on ${SITE_NAME}`,
    description: shorten(data.bio || `Handmade work by ${name}.`, 180),
    image: firstHttpsUrl([data.profileImage, ...(Array.isArray(data.portfolio) ? data.portfolio : [])]),
    path: `/s/${encodeURIComponent(id)}`,
    type: 'profile',
  };
}

/**
 * [html] with its title, description and Open Graph / Twitter tags replaced
 * by [preview]. Existing og:* and twitter:* tags are removed first.
 */
function injectPreview(html, preview, origin) {
  const url = `${origin}${preview.path}`;
  const image = preview.image || `${origin}/icons/Icon-512.png`;
  const tags = [
    ['property', 'og:site_name', SITE_NAME],
    ['property', 'og:type', preview.type === 'product' ? 'product' : 'profile'],
    ['property', 'og:title', preview.title],
    ['property', 'og:description', preview.description],
    ['property', 'og:url', url],
    ['property', 'og:image', image],
    ['property', 'og:image:alt', preview.title],
    ['name', 'twitter:card', preview.image ? 'summary_large_image' : 'summary'],
    ['name', 'twitter:title', preview.title],
    ['name', 'twitter:description', preview.description],
    ['name', 'twitter:image', image],
  ].map(([attr, key, value]) => `  <meta ${attr}="${key}" content="${escapeHtml(value)}">`);

  // Function replacers: a plain replacement string would treat `$&` or `$'`
  // inside a product name or description as special patterns.
  return html
    .replace(/\s*<meta (?:property|name)="(?:og|twitter):[^"]*"[^>]*>/g, '')
    .replace(/<title>[\s\S]*?<\/title>/, () => `<title>${escapeHtml(preview.title)}</title>`)
    .replace(
      /<meta name="description" content="[^"]*">/,
      () => `<meta name="description" content="${escapeHtml(preview.description)}">`,
    )
    .replace(
      /<\/head>/,
      () => `${tags.join('\n')}\n  <link rel="canonical" href="${escapeHtml(url)}">\n</head>`,
    );
}

module.exports = { ID, creatorPreview, escapeHtml, injectPreview, productPreview };
