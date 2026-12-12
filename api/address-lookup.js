const { requireUser } = require('../server/auth');
const { applyCors, readBody } = require('../server/http');
const { PINCODE, isInIndia, lookupPincode, reverseGeocode } = require('../server/address');

/**
 * POST /api/address-lookup
 * Body: { pincode: '751024' }            → { postalCode, city, state, areas }
 *    or { latitude: 20.35, longitude: 85.8 } → { addressLine, city, state, postalCode }
 *
 * Signed-in users only, so this can't be used as an open proxy.
 */
module.exports = async (req, res) => {
  if (applyCors(req, res)) return;
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method Not Allowed' });

  try {
    const user = await requireUser(req, res);
    if (!user) return;

    const body = readBody(req);
    if (body.pincode !== undefined) {
      const pincode = String(body.pincode).trim();
      if (!PINCODE.test(pincode)) return res.status(400).json({ error: 'Enter a valid 6-digit PIN code' });
      const result = await lookupPincode(pincode);
      if (!result) return res.status(404).json({ error: 'We could not find that PIN code' });
      return res.status(200).json(result);
    }

    const lat = Number(body.latitude);
    const lng = Number(body.longitude);
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
      return res.status(400).json({ error: 'A PIN code or a location is required' });
    }
    if (!isInIndia(lat, lng)) {
      return res.status(422).json({ error: 'Delivery is only available in India' });
    }
    return res.status(200).json(await reverseGeocode(lat, lng));
  } catch (error) {
    console.error('address-lookup failed:', error.message || error);
    return res.status(502).json({ error: 'Address lookup is unavailable right now. Please type the address.' });
  }
};
