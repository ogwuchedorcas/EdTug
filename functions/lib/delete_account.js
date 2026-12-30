// Deletes everything we keep about one player: profile, progress, saved
// quizzes and counters, and then the sign-in itself. A player can only ever
// delete themselves: the uid comes from their own sign-in pass.

const { QuizError } = require('./quiz_error');

// `verifyPass(token)` returns the decoded sign-in pass, or throws.
// `deleteUser(uid)` removes the sign-in.
function createAccountDeleter({ db, verifyPass, deleteUser }) {
  return async function deleteAccount({ token }) {
    if (!token) throw new QuizError('unauthenticated', 'Please sign in first.');
    let uid;
    try {
      ({ uid } = await verifyPass(token));
    } catch (e) {
      // A real pass, but its owner is already deleted: the same case as below.
      if (e.code === 'auth/user-not-found') return { deleted: true };
      console.error('delete_account: pass refused', e.code ?? e.name);
      throw new QuizError('unauthenticated', 'Please sign in again.');
    }

    // The data goes first. If the second step fails, the player can still sign
    // in and try again; the other way round, their data would be stranded.
    await db.recursiveDelete(db.doc(`users/${uid}`));
    try {
      await deleteUser(uid);
    } catch (e) {
      // Already gone: an earlier try worked, but its reply got lost.
      if (e.code !== 'auth/user-not-found') throw e;
    }
    return { deleted: true };
  };
}

module.exports = { createAccountDeleter };
