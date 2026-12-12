/**
 * Address lookups for the address form: India Post PIN code data and
 * OpenStreetMap reverse geocoding. Both are free public services, called from
 * the server so the web app isn't blocked by CORS and the apps send no third-
 * party requests themselves.
 */

const PINCODE = /^[1-9][0-9]{5}$/;
const USER_AGENT = 'MadeByHands/1.0 (+https://www.madebyhands.shop)';
const TIMEOUT_MS = 6000;

async function getJson(url, fetchImpl = fetch) {
  const response = await fetchImpl(url, {
    headers: { 'User-Agent': USER_AGENT, 'Accept-Language': 'en' },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (!response.ok) throw new Error(`Lookup failed with HTTP ${response.status}`);
  return response.json();
}

/** Most frequent non-empty value of [field] across [offices]. */
function mostCommon(offices, field) {
  const counts = new Map();
  for (const office of offices) {
    const value = String(office[field] || '').trim();
    if (!value || value.toUpperCase() === 'NA') continue;
    counts.set(value, (counts.get(value) || 0) + 1);
  }
  let best = '';
  let bestCount = 0;
  for (const [value, count] of counts) {
    if (count > bestCount) [best, bestCount] = [value, count];
  }
  return best;
}

/**
 * { postalCode, city, state, areas } for an Indian PIN code, or null when
 * India Post doesn't know it.
 */
async function lookupPincode(pincode, fetchImpl) {
  if (!PINCODE.test(pincode)) return null;
  const body = await getJson(`https://api.postalpincode.in/pincode/${pincode}`, fetchImpl);
  const result = Array.isArray(body) ? body[0] : null;
  const offices = result && result.Status === 'Success' && Array.isArray(result.PostOffice)
    ? result.PostOffice
    : [];
  if (offices.length === 0) return null;
  return {
    postalCode: pincode,
    // The block is usually the town people write ("Bhubaneswar"); the
    // district is the fallback ("Khorda").
    city: mostCommon(offices, 'Block') || mostCommon(offices, 'District'),
    state: mostCommon(offices, 'State'),
    areas: [...new Set(offices.map((office) => String(office.Name || '').trim()).filter(Boolean))].slice(0, 10),
  };
}

/** Rough bounding box of India, to refuse lookups we can't serve. */
function isInIndia(lat, lng) {
  return lat >= 6 && lat <= 37.5 && lng >= 68 && lng <= 97.5;
}

/**
 * { addressLine, city, state, postalCode } for a position, using
 * OpenStreetMap, with city and state from India Post when the PIN is known.
 */
async function reverseGeocode(lat, lng, fetchImpl) {
  const url = 'https://nominatim.openstreetmap.org/reverse?format=jsonv2&addressdetails=1&zoom=18'
    + `&lat=${encodeURIComponent(lat)}&lon=${encodeURIComponent(lng)}`;
  const body = await getJson(url, fetchImpl);
  const address = (body && body.address) || {};
  const postalCode = String(address.postcode || '').replace(/\s/g, '');
  const line = [
    address.house_number,
    address.building,
    address.road,
    address.neighbourhood || address.residential,
    address.suburb,
  ].filter(Boolean).join(', ');
  const result = {
    addressLine: line,
    city: address.city || address.town || address.village || address.county || address.state_district || '',
    state: address.state || '',
    postalCode: PINCODE.test(postalCode) ? postalCode : '',
  };
  if (result.postalCode) {
    try {
      const pin = await lookupPincode(result.postalCode, fetchImpl);
      if (pin) {
        result.state = pin.state || result.state;
        result.city = result.city || pin.city;
      }
    } catch (_) { /* OpenStreetMap's values are good enough */ }
  }
  return result;
}

module.exports = { PINCODE, isInIndia, lookupPincode, reverseGeocode };
