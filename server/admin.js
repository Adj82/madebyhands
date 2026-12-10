/**
 * Who counts as an admin for the push and stats endpoints. Mirrors the list in
 * firestore.rules, storage.rules and api/suspend-user.js.
 */
const SUPER_ADMIN_EMAILS = [
  'adhirajjain364@gmail.com',
  'mayankjaisw8673@gmail.com',
  'suhanimahajan2810@gmail.com',
  'majumdarpayal50@gmail.com',
  'reshob.rc12345@gmail.com',
];
const ADMIN_ROLES = ['admin', 'manager', 'super_admin'];

/** True when the verified ID token [caller] belongs to an admin or manager. */
async function isAdminCaller(firestore, caller) {
  if (caller.email_verified === true &&
      SUPER_ADMIN_EMAILS.includes(String(caller.email || '').toLowerCase())) {
    return true;
  }
  const snapshot = await firestore.collection('users').doc(caller.uid).get();
  if (!snapshot.exists) return false;
  return ADMIN_ROLES.includes(String(snapshot.data().role || '').toLowerCase());
}

/** Today's date as YYYY-MM-DD in India Standard Time (the app's home market). */
function istDayKey(now = new Date()) {
  return new Date(now.getTime() + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

module.exports = { ADMIN_ROLES, SUPER_ADMIN_EMAILS, isAdminCaller, istDayKey };
