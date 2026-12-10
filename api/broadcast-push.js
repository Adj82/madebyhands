const { getFirebaseAdmin, requireUser } = require('../server/auth');
const { isAdminCaller } = require('../server/admin');
const { applyCors, readBody } = require('../server/http');
const { MAX_BODY, MAX_TITLE, androidOptions, clean } = require('../server/push');

const ANNOUNCEMENTS_TOPIC = 'announcements';

/**
 * POST /api/broadcast-push
 * Body: { title, message }
 *
 * Admin-only announcement to every installed app. Devices subscribe to the
 * `announcements` topic when the app starts (see
 * notification_messaging_service.dart), so no device list is needed. Each
 * send is also recorded in `broadcasts` for the admin's history.
 */
module.exports = async (req, res) => {
  if (applyCors(req, res)) return;
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method Not Allowed' });

  try {
    const caller = await requireUser(req, res);
    if (!caller) return;

    const body = readBody(req);
    const title = clean(body.title, MAX_TITLE);
    const message = clean(body.message, MAX_BODY);
    if (!title || !message) return res.status(400).json({ error: 'A title and a message are required' });

    const admin = getFirebaseAdmin();
    const firestore = admin.firestore();
    if (!(await isAdminCaller(firestore, caller))) {
      return res.status(403).json({ error: 'Only admins can send announcements' });
    }

    await admin.messaging().send({
      topic: ANNOUNCEMENTS_TOPIC,
      notification: { title, body: message },
      data: { category: 'announcement', targetId: '' },
      android: androidOptions(),
    });

    const profile = await firestore.collection('users').doc(caller.uid).get();
    await firestore.collection('broadcasts').doc().set({
      title,
      message,
      sentBy: caller.uid,
      sentByName: profile.exists ? String(profile.data().name || '') : '',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return res.status(200).json({ sent: true });
  } catch (error) {
    console.error('broadcast-push failed:', error.message || error);
    return res.status(500).json({ error: 'Could not send the announcement' });
  }
};
