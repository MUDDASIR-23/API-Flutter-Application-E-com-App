'use strict';

/**
 * Alongside Cloud Functions (2nd gen).
 *
 * 1. pushOnNotification   – mirrors every in-app notification
 *                           (users/{uid}/notifications/{id}) to FCM push.
 * 2. expireAvailability   – every 5 min: flips expired "Available Now"
 *                           windows to active=false and notifies the owner.
 * 3. expireMeetupRequests – every 5 min: expires pending requests after 30 min.
 * 4. expireActivityPosts  – every 10 min: closes plans whose window ended.
 * 5. sendMeetupReminders  – every 5 min: reminds both participants ~15 min
 *                           before an active meetup and stamps reminderSent.
 * 6. expireMeetups        – every 10 min: expires stale active meetups.
 *
 * Deploy: firebase deploy --only functions
 */

const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { logger } = require('firebase-functions');
const { initializeApp } = require('firebase-admin/app');
const {
  FieldValue,
  Timestamp,
  getFirestore,
} = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();
const db = getFirestore();

const REGION = 'us-central1';
const TIME_ZONE = 'Asia/Karachi';

const ACTIVITY_TITLES = {
  smoke: 'Smoke Together',
  chai: 'Chai',
  coffee: 'Coffee',
  lunch: 'Lunch',
  dinner: 'Dinner',
  walk: 'Walk',
  gym: 'Gym',
  gaming: 'Gaming',
  study: 'Study',
  shopping: 'Shopping',
  hangout: 'Hangout',
  talk: 'Just Talk',
};

function activityTitle(activityId) {
  return ACTIVITY_TITLES[activityId] || 'meetup';
}

/**
 * Writes an in-app notification. The pushOnNotification trigger turns it into
 * an FCM push, so in-app and push notifications always stay in sync.
 */
async function createNotification(userId, { title, body, type, data = {} }) {
  if (!userId) return;
  try {
    const ref = db
      .collection('users')
      .doc(userId)
      .collection('notifications')
      .doc();
    await ref.set({
      id: ref.id,
      userId,
      title,
      body,
      type,
      data,
      read: false,
      createdAt: Timestamp.now(),
    });
  } catch (error) {
    logger.warn(`Could not create notification for ${userId}: ${error}`);
  }
}

// -------------------------------------------------------------------- Push

exports.pushOnNotification = onDocumentCreated(
  {
    document: 'users/{userId}/notifications/{notificationId}',
    region: REGION,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const notification = snap.data() || {};
    const userId = event.params.userId;

    const tokensSnap = await db
      .collection('users')
      .doc(userId)
      .collection('tokens')
      .get();
    const entries = tokensSnap.docs
      .map((doc) => ({ ref: doc.ref, token: doc.data().token }))
      .filter((entry) => typeof entry.token === 'string' && entry.token.length > 20);
    if (entries.length === 0) return;

    const data = {};
    const extra = notification.data || {};
    for (const [key, value] of Object.entries(extra)) {
      if (value !== undefined && value !== null) data[key] = String(value);
    }
    data.type = String(notification.type || 'system');
    data.notificationId = snap.id;

    const title = String(notification.title || 'Alongside');
    const body = String(notification.body || '');

    // FCM allows at most 500 tokens per multicast request.
    for (let start = 0; start < entries.length; start += 500) {
      const chunk = entries.slice(start, start + 500);
      try {
        const response = await getMessaging().sendEachForMulticast({
          tokens: chunk.map((entry) => entry.token),
          notification: { title, body },
          data,
          android: { priority: 'high' },
          apns: {
            payload: { aps: { sound: 'default' } },
          },
        });

        const cleanups = [];
        response.responses.forEach((result, index) => {
          if (result.success) return;
          const code = result.error && result.error.code;
          if (
            code === 'messaging/registration-token-not-registered' ||
            code === 'messaging/invalid-registration-token' ||
            code === 'messaging/invalid-argument'
          ) {
            cleanups.push(chunk[index].ref.delete());
          } else {
            logger.warn(`FCM send failed (${code}): ${result.error && result.error.message}`);
          }
        });
        await Promise.all(cleanups);
      } catch (error) {
        logger.error('FCM multicast failed', error);
      }
    }
  },
);

// ------------------------------------------------------- Scheduled expiry

exports.expireAvailability = onSchedule(
  { schedule: 'every 5 minutes', region: REGION, timeZone: TIME_ZONE },
  async () => {
    const now = Timestamp.now();
    const snap = await db
      .collection('availability')
      .where('active', '==', true)
      .where('expiresAt', '<=', now)
      .limit(400)
      .get();
    if (snap.empty) return;

    const batch = db.batch();
    for (const doc of snap.docs) {
      batch.update(doc.ref, { active: false });
    }
    await batch.commit();

    for (const doc of snap.docs) {
      await createNotification(doc.id, {
        title: "You're no longer marked available",
        body:
          "Your Available Now window has ended. Tap I'm Available Now whenever you're free again.",
        type: 'availability',
      });
    }
    logger.info(`Expired ${snap.size} availability window(s)`);
  },
);

exports.expireMeetupRequests = onSchedule(
  { schedule: 'every 5 minutes', region: REGION, timeZone: TIME_ZONE },
  async () => {
    const now = Timestamp.now();
    const snap = await db
      .collection('meetup_requests')
      .where('status', '==', 'pending')
      .where('expiresAt', '<=', now)
      .limit(400)
      .get();
    if (snap.empty) return;

    const batch = db.batch();
    for (const doc of snap.docs) {
      batch.update(doc.ref, { status: 'expired', respondedAt: now });
    }
    await batch.commit();

    for (const doc of snap.docs) {
      const request = doc.data();
      await createNotification(request.fromUserId, {
        title: 'Request expired',
        body: `Your ${activityTitle(request.activityId)} request to ${
          request.toName || 'someone'
        } expired after 30 minutes.`,
        type: 'system',
        data: { requestId: doc.id },
      });
    }
    logger.info(`Expired ${snap.size} meetup request(s)`);
  },
);

exports.expireActivityPosts = onSchedule(
  { schedule: 'every 10 minutes', region: REGION, timeZone: TIME_ZONE },
  async () => {
    const now = Timestamp.now();
    const snap = await db
      .collection('activities')
      .where('status', '==', 'active')
      .where('expiresAt', '<=', now)
      .limit(400)
      .get();
    if (snap.empty) return;

    const batch = db.batch();
    for (const doc of snap.docs) {
      batch.update(doc.ref, { status: 'expired' });
    }
    await batch.commit();
    logger.info(`Expired ${snap.size} activity post(s)`);
  },
);

// ------------------------------------------------ Meetup reminders/expiry

exports.sendMeetupReminders = onSchedule(
  { schedule: 'every 5 minutes', region: REGION, timeZone: TIME_ZONE },
  async () => {
    const nowMs = Date.now();
    const cutoff = Timestamp.fromMillis(nowMs + 15 * 60 * 1000);
    const staleBefore = nowMs - 10 * 60 * 1000;

    const snap = await db
      .collection('meetups')
      .where('reminderSent', '==', false)
      .where('agreedTime', '<=', cutoff)
      .limit(100)
      .get();
    if (snap.empty) return;

    for (const doc of snap.docs) {
      const meetup = doc.data();
      const active = ['scheduled', 'confirmed'].includes(meetup.status);
      const agreedMs =
        meetup.agreedTime && typeof meetup.agreedTime.toMillis === 'function'
          ? meetup.agreedTime.toMillis()
          : 0;

      // Clear stale/closed docs from the reminder queue so they never block
      // fresh meetups from being reminded.
      if (!active || agreedMs === 0 || agreedMs < staleBefore) {
        await doc.ref.update({ reminderSent: true });
        continue;
      }

      await doc.ref.update({ reminderSent: true });

      const participants = Array.isArray(meetup.participantIds)
        ? meetup.participantIds
        : [];
      for (const uid of participants) {
        const otherUid = participants.find((id) => id !== uid);
        const names = meetup.participantNames || {};
        const otherName = names[otherUid] || 'your meetup partner';
        await createNotification(uid, {
          title: 'Meetup soon',
          body: `Your ${activityTitle(
            meetup.activityId,
          )} meetup with ${otherName} starts soon. Meet in a public place.`,
          type: 'reminder',
          data: { meetupId: doc.id, chatId: meetup.chatId || doc.id },
        });
      }
    }
  },
);

exports.expireMeetups = onSchedule(
  { schedule: 'every 10 minutes', region: REGION, timeZone: TIME_ZONE },
  async () => {
    const now = Timestamp.now();
    const snap = await db
      .collection('meetups')
      .where('expiresAt', '<=', now)
      .limit(300)
      .get();
    if (snap.empty) return;

    const batch = db.batch();
    let expired = 0;
    for (const doc of snap.docs) {
      const meetup = doc.data();
      if (['scheduled', 'confirmed'].includes(meetup.status)) {
        batch.update(doc.ref, { status: 'expired', updatedAt: now });
        expired++;
      } else {
        // Already closed — drop expiresAt so it leaves the expiry index.
        batch.update(doc.ref, { expiresAt: FieldValue.delete() });
      }
    }
    await batch.commit();
    logger.info(`Expired ${expired} meetup(s)`);
  },
);
