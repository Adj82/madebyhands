const { getFirebaseAdmin } = require('../server/auth');
const { istDayKey } = require('../server/admin');
const { applyCors, readBody } = require('../server/http');

const VISITOR_ID = /^[A-Za-z0-9-]{16,64}$/;
const PLATFORMS = ['android', 'ios', 'web'];

/**
 * POST /api/track-visit
 * Body: { visitorId: string, platform?: 'android' | 'ios' | 'web' }
 *
 * Counts people who open the app, including people who have not signed in,
 * so it takes no ID token. The app sends a random id it generated on first
 * launch (no personal data). Each id is counted once per day, which keeps
 * repeated launches from inflating the numbers and makes casual abuse costly.
 *
 * Writes (Admin SDK only; firestore.rules deny clients):
 *   site_visitors/{visitorId}  first seen / last day seen
 *   site_stats/total           { uniqueVisitors, visitDays }
 *   site_stats_daily/{day}     { visitors, newVisitors, byPlatform }
 */
module.exports = async (req, res) => {
  if (applyCors(req, res)) return;
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method Not Allowed' });

  const body = readBody(req);
  const visitorId = typeof body.visitorId === 'string' ? body.visitorId.trim() : '';
  if (!VISITOR_ID.test(visitorId)) return res.status(400).json({ error: 'Invalid visitorId' });
  const platform = PLATFORMS.includes(body.platform) ? body.platform : 'web';

  try {
    const admin = getFirebaseAdmin();
    const firestore = admin.firestore();
    const { FieldValue } = admin.firestore;
    const day = istDayKey();

    const visitorRef = firestore.collection('site_visitors').doc(visitorId);
    const totalRef = firestore.collection('site_stats').doc('total');
    const dailyRef = firestore.collection('site_stats_daily').doc(day);

    const counted = await firestore.runTransaction(async (tx) => {
      const snapshot = await tx.get(visitorRef);
      const known = snapshot.exists;
      if (known && snapshot.data().lastDay === day) return false;

      tx.set(visitorRef, known
        ? { lastDay: day, platform, updatedAt: FieldValue.serverTimestamp() }
        : { firstDay: day, lastDay: day, platform, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() },
      { merge: true });
      tx.set(totalRef, {
        uniqueVisitors: FieldValue.increment(known ? 0 : 1),
        visitDays: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
      tx.set(dailyRef, {
        visitors: FieldValue.increment(1),
        newVisitors: FieldValue.increment(known ? 0 : 1),
        byPlatform: { [platform]: FieldValue.increment(1) },
      }, { merge: true });
      return true;
    });

    return res.status(200).json({ counted });
  } catch (error) {
    console.error('track-visit failed:', error.message || error);
    return res.status(500).json({ error: 'Could not record the visit' });
  }
};
