const { getFirebaseAdmin, requireUser } = require('../server/auth');
const { isAdminCaller } = require('../server/admin');
const { applyCors, readBody } = require('../server/http');
const { MAX_BODY, MAX_TITLE, adminUids, clean, deviceTokens, sendToDevices } = require('../server/push');

/**
 * POST /api/send-push
 * Body: { targetUserId: uid | 'admin', title, message, category?, targetId? }
 *
 * Delivers a phone notification through Firebase Cloud Messaging. Clients
 * cannot read other people's device tokens (firestore.rules), so the server
 * looks them up and sends.
 *
 * Who may notify whom:
 *   - admins and managers: anyone
 *   - everyone signed in: the admin team ('admin'), or themselves
 *   - a creator and a buyer who share an order: each other
 *
 * The in-app notification documents are written separately by the app; this
 * only adds the push. It is best-effort for the caller, which ignores errors.
 */
module.exports = async (req, res) => {
  if (applyCors(req, res)) return;
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method Not Allowed' });

  try {
    const caller = await requireUser(req, res);
    if (!caller) return;

    const body = readBody(req);
    const target = typeof body.targetUserId === 'string' ? body.targetUserId.trim() : '';
    const title = clean(body.title, MAX_TITLE);
    const message = clean(body.message, MAX_BODY);
    if (!target || target.includes('/')) return res.status(400).json({ error: 'targetUserId is required' });
    if (!title && !message) return res.status(400).json({ error: 'A title or message is required' });

    const admin = getFirebaseAdmin();
    const firestore = admin.firestore();

    let allowed = target === 'admin' || target === caller.uid;
    if (!allowed) allowed = await isAdminCaller(firestore, caller);
    if (!allowed) allowed = await sharesOrder(firestore, caller.uid, target);
    if (!allowed) return res.status(403).json({ error: 'You cannot notify this user' });

    const uids = target === 'admin' ? await adminUids(firestore) : [target];
    const devices = await deviceTokens(firestore, uids);
    const result = await sendToDevices(admin, devices, {
      title: title || 'MadeByHands',
      body: message,
      data: {
        category: clean(body.category, 40) || 'general',
        targetId: clean(body.targetId, 128),
      },
    });
    return res.status(200).json(result);
  } catch (error) {
    console.error('send-push failed:', error.message || error);
    return res.status(500).json({ error: 'Could not send the notification' });
  }
};

async function sharesOrder(firestore, callerUid, otherUid) {
  const orders = firestore.collection('orders');
  const asCreator = await orders
    .where('creatorId', '==', callerUid).where('buyerId', '==', otherUid).limit(1).get();
  if (!asCreator.empty) return true;
  const asBuyer = await orders
    .where('buyerId', '==', callerUid).where('creatorId', '==', otherUid).limit(1).get();
  return !asBuyer.empty;
}
