const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onDocumentCreated, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

// Only aggregate totals are public; profile documents remain private.
exports.memberStatistics = onDocumentWritten({
  document: 'profiles/{uid}',
  database: 'ai-studio-4f9c3b89-deb9-417f-9fa3-d37237f1fe74',
}, async () => {
  const db = getFirestore('ai-studio-4f9c3b89-deb9-417f-9fa3-d37237f1fe74');
  // Serializing through the stats document prevents concurrent profile events
  // from replacing a newer total with an older one.
  await db.runTransaction(async (transaction) => {
    const ref = db.doc('statistics/members');
    await transaction.get(ref);
    const profiles = await transaction.get(db.collection('profiles')
      .where('registrationCompleted', '==', true));
    let learners = 0;
    let masters = 0;
    for (const profile of profiles.docs) {
      const role = profile.get('role');
      if (role === 'Learner' || role === 'Both') learners++;
      if (role === 'Master' || role === 'Both') masters++;
    }
    transaction.set(ref, { learners, masters, updatedAt: Timestamp.now() });
  });
});

const DAY = 24 * 60 * 60 * 1000;
// Keep this aligned with feeReminderAfterDue in lib/notification_inbox.dart.
const REMIND_AGAIN_AFTER_DAYS = 3;

function dayKey(date) {
  return date.toISOString().slice(0, 10);
}

function isDueTodayOrOverdue(enrolledAt, now) {
  const start = Date.parse(enrolledAt);
  if (Number.isNaN(start)) return false;
  const due = new Date(start);
  due.setHours(0, 0, 0, 0);
  const today = new Date(now);
  today.setHours(0, 0, 0, 0);
  const late = new Date(today.getTime() - REMIND_AGAIN_AFTER_DAYS * DAY);
  const dueKey = dayKey(due);
  return dueKey === dayKey(today) || dueKey === dayKey(late);
}

async function notifyUser(uid, title, body, kind, noteId, push = true) {
  const db = getFirestore();
  const notes = db.collection('profiles').doc(uid).collection('notifications');
  const payload = {
    title,
    body,
    kind,
    read: false,
    createdAt: Timestamp.now(),
  };
  if (noteId) {
    const existing = await notes.doc(noteId).get();
    if (existing.exists) return;
    await notes.doc(noteId).set(payload);
  } else {
    await notes.add(payload);
  }
  if (!push) return;
  const profile = await db.collection('profiles').doc(uid).get();
  const tokens = profile.get('fcmTokens') || [];
  if (!Array.isArray(tokens) || tokens.length === 0) return;
  const response = await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
  });
  const stale = [];
  response.responses.forEach((item, index) => {
    if (item.error && item.error.code === 'messaging/registration-token-not-registered') {
      stale.push(tokens[index]);
    }
  });
  if (stale.length > 0) {
    await db.collection('profiles').doc(uid).update({
      fcmTokens: tokens.filter((token) => !stale.includes(token)),
    });
  }
}

exports.feeReminders = onSchedule('every day 09:00', async () => {
  const db = getFirestore();
  const now = new Date();
  const listings = await db.collection('listings').get();
  for (const listing of listings.docs) {
    const title = listing.get('title') || 'Your class';
    const fees = await listing.ref.collection('fees').get();
    for (const fee of fees.docs) {
      const due = Number(fee.get('unitAmount') || 0) * Number(fee.get('monthsBilled') || 1);
      const paid = Number(fee.get('amountPaid') || 0);
      if (due <= 0 || paid >= due) continue;
      if (!isDueTodayOrOverdue(fee.get('enrolledAt') || '', now)) continue;
      const pending = due - paid;
      const enrolment = await listing.ref.collection('enrollments').doc(fee.get('mcId')).get();
      const userId = enrolment.get('userId');
      if (!userId || String(userId).startsWith('demo_')) continue;
      await notifyUser(
        userId,
        'Fee pending',
        `${title}: ₹${pending} is still pending for ${fee.get('attendeeName') || 'an attendee'}.`,
        'fee_due',
      );
    }
  }
});

exports.interestNotice = onDocumentCreated(
  'listings/{listingId}/interests/{userId}',
  async (event) => {
    const data = event.data ? event.data.data() : null;
    if (!data || data.status !== 'interested') return;
    const listingId = event.params.listingId;
    const learnerId = event.params.userId;
    const db = getFirestore();
    const listing = await db.collection('listings').doc(listingId).get();
    const masterId = listing.get('creatorId');
    if (!masterId || masterId === learnerId || String(masterId).startsWith('demo_')) return;
    const classTitle = listing.get('title') || data.listingTitle || 'your class';
    const learner = data.userName || 'A learner';
    const mcId = data.mcId ? ` (${data.mcId})` : '';
    await notifyUser(
      masterId,
      'New interest',
      `${learner}${mcId} wants to join ${classTitle}.`,
      'interest',
    );
  },
);

function citySlug(city) {
  return String(city || '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
}

function sameCity(left, right) {
  const a = String(left || '').trim().toLowerCase();
  const b = String(right || '').trim().toLowerCase();
  return a.length > 0 && a === b;
}

function istDayKey(offsetDays) {
  const istMillis = Date.now() + 5.5 * 60 * 60 * 1000 + offsetDays * DAY;
  return new Date(istMillis).toISOString().slice(0, 10);
}

// 03:30 UTC is 09:00 IST.
exports.eventReminders = onSchedule({ schedule: '30 3 * * *', timeZone: 'UTC' }, async () => {
  const db = getFirestore();
  const tomorrow = istDayKey(1);
  const listings = await db.collection('listings').where('start_date', '==', tomorrow).get();
  const profiles = await db.collection('profiles').get();
  for (const listing of listings.docs) {
    if (String(listing.id).startsWith('demo_')) continue;
    const format = listing.get('listing_type') || listing.get('type') || '';
    if (format !== 'event') continue;
    const eventCity = listing.get('city') || '';
    const slug = citySlug(eventCity);
    if (!slug) continue;
    const markerRef = db.collection('eventReminders').doc(`${listing.id}_${tomorrow}`);
    if ((await markerRef.get()).exists) continue;
    const title = listing.get('title') || 'An event';
    const body = `${title} is in ${eventCity} tomorrow.`;
    for (const profile of profiles.docs) {
      const uid = profile.id;
      if (String(uid).startsWith('demo_')) continue;
      const matches =
        sameCity(profile.get('city'), eventCity) ||
        sameCity(profile.get('preferredEventCity'), eventCity);
      if (!matches) continue;
      await notifyUser(
        uid,
        'Event tomorrow',
        body,
        'event_reminder',
        `event_${listing.id}_${tomorrow}`,
        false,
      );
    }
    try {
      await getMessaging().send({
        topic: `city_${slug}`,
        notification: { title: 'Event tomorrow', body },
      });
    } catch (error) {
      console.error('Event topic push failed', listing.id, error);
    }
    await markerRef.set({
      listingId: listing.id,
      city: eventCity,
      date: tomorrow,
      sentAt: Timestamp.now(),
    });
  }
});

function istKeyFromDate(date) {
  return new Date(date.getTime() + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

function expiryReminderCopy(listing) {
  const type = (listing.get('listing_type') || '').toString();
  const title = listing.get('title') || 'Your listing';
  const label = type === 'physical'
    ? 'Physical class'
    : type === 'event'
      ? 'Event'
      : type === 'competition'
        ? 'Competition'
        : 'Online class';
  return {
    heading: `${label} expires tomorrow`,
    body: `${title} expires tomorrow. Extend the date to keep it listed.`,
  };
}

// Daily fallback for when Cloud Functions are deployed. The app also schedules
// a local notification on the master's device when a class, event, or
// competition is posted or extended. Academy classes and requests are skipped.
exports.onlineExpiryReminders = onSchedule({ schedule: '30 3 * * *', timeZone: 'UTC' }, async () => {
  const db = getFirestore();
  const tomorrow = istDayKey(1);
  const listings = await db.collection('listings')
    .where('listing_type', 'in', ['online', 'physical', 'event', 'competition'])
    .get();
  for (const listing of listings.docs) {
    if (listing.get('is_academy') === true || listing.get('academyId')) continue;
    if (listing.get('listing_kind') === 'class_request') continue;
    const expires = listing.get('expires_at');
    if (!expires || typeof expires.toDate !== 'function') continue;
    if (istKeyFromDate(expires.toDate()) !== tomorrow) continue;
    const markerRef = db.collection('expiryReminders').doc(`${listing.id}_${tomorrow}`);
    if ((await markerRef.get()).exists) continue;
    const owner = listing.get('creatorId');
    if (!owner || String(owner).startsWith('demo_')) continue;
    const copy = expiryReminderCopy(listing);
    await notifyUser(
      owner,
      copy.heading,
      copy.body,
      'listing_expiry',
      `expiry_${listing.id}_${tomorrow}`,
    );
    await markerRef.set({
      listingId: listing.id,
      date: tomorrow,
      sentAt: Timestamp.now(),
    });
  }
});

// Inbox push is optional and stays off while the project is on Spark.
// If you later deploy functions, this sends FCM when an inbox note is created.
exports.inboxPush = onDocumentCreated('profiles/{uid}/notifications/{noteId}', async (event) => {
  const data = event.data ? event.data.data() : null;
  if (!data || data.pushSent === true) return;
  const uid = event.params.uid;
  if (!uid || String(uid).startsWith('demo_')) return;
  const profile = await getFirestore().collection('profiles').doc(uid).get();
  const tokens = profile.get('fcmTokens') || [];
  if (!Array.isArray(tokens) || tokens.length === 0) return;
  await getMessaging().sendEachForMulticast({
    tokens,
    notification: {
      title: data.title || 'Master Class',
      body: data.body || '',
    },
  });
});

// A new class request fans out by topic. Leave this undeployed on Spark.
// The app already shows the request in the inbox from the public listing.
exports.classRequestNotice = onDocumentCreated('listings/{listingId}', async (event) => {
  const data = event.data ? event.data.data() : null;
  if (!data || data.listing_kind !== 'class_request') return;
  const city = (data.city || '').toString().trim();
  const topic = city ? `city_${citySlug(city)}` : 'all_users';
  await getMessaging().send({
    topic,
    notification: {
      title: 'New class request',
      body: (data.title || 'Someone asked for a class').toString(),
    },
  });
});

exports.announce = onDocumentCreated('listings/{listingId}/announcements/{announcementId}', async (event) => {
  const data = event.data ? event.data.data() : null;
  if (!data) return;
  const listingId = event.params.listingId;
  const db = getFirestore();
  const listing = await db.collection('listings').doc(listingId).get();
  const classTitle = listing.get('title') || 'Your class';
  const batchId = data.batchId || '';
  const enrolments = await db.collection('listings').doc(listingId).collection('enrollments').get();
  for (const enrolment of enrolments.docs) {
    const attendees = enrolment.get('attendees') || [];
    const included = !batchId || attendees.some((person) => person && person.batchId === batchId);
    const userId = enrolment.get('userId');
    if (!included || !userId || String(userId).startsWith('demo_')) continue;
    await notifyUser(
      userId,
      data.title || classTitle,
      data.body || `New announcement in ${classTitle}.`,
      'announcement',
    );
  }
});

// Resolve academy/branch recipients on the server so clients never read a
// private learner roster to broadcast. The note ID makes retries idempotent.
exports.academyBroadcast = onDocumentCreated({
  document: 'academies/{academyId}/broadcasts/{broadcastId}',
  timeoutSeconds: 540,
  memory: '512MiB',
}, async (event) => {
  const data = event.data?.data();
  if (!data) return;
  const db = getFirestore();
  const { academyId, broadcastId } = event.params;
  const root = db.collection('academies').doc(academyId);
  const academy = await root.get();
  if (!academy.exists) return;
  const authorId = String(data.authorId || '');
  const branchId = String(data.branchId || '');
  const classId = String(data.classId || '');
  const audience = String(data.audience || '');
  const owner = academy.get('ownerId') === authorId ||
    (await root.collection('owners').doc(authorId).get()).exists;
  const branch = branchId ? root.collection('branches').doc(branchId) : null;
  const branchData = branch ? await branch.get() : null;
  const admin = branchData?.exists &&
    (await branch.collection('members').doc(authorId).get()).data()?.role === 'admin';
  const authorized = owner || (admin && audience === 'learners');
  if (!authorized || (classId && audience !== 'learners') ||
      !['teachers', 'learners', 'both'].includes(audience) ||
      (branch && !branchData.exists) || (classId && !branch)) {
    await event.data.ref.update({ status: 'rejected', recipientCount: 0 });
    return;
  }
  if (classId && !(await branch.collection('classes').doc(classId).get()).exists) {
    await event.data.ref.update({ status: 'rejected', recipientCount: 0 });
    return;
  }
  const branches = branch ? [branch] :
    (await root.collection('branches').get()).docs.map((doc) => doc.ref);
  const recipients = new Set();
  const mcCache = new Map();
  async function learnerUid(row, fallbackId) {
    const direct = String(row.userId || row.uid || '');
    if (direct) return direct;
    const mcId = String(row.mcId || fallbackId || '');
    if (!mcId.startsWith('MC')) return '';
    if (!mcCache.has(mcId)) {
      const profile = await db.collection('profiles').where('mcId', '==', mcId).limit(1).get();
      mcCache.set(mcId, profile.docs[0]?.id || '');
    }
    return mcCache.get(mcId);
  }
  if (audience === 'teachers' || audience === 'both') {
    for (const branchRef of branches) {
      const members = await branchRef.collection('members').where('role', '==', 'master').get();
      for (const member of members.docs) recipients.add(member.id);
    }
    if (!branch) {
      const teachers = await root.collection('teachers').get();
      for (const teacher of teachers.docs) recipients.add(teacher.id);
    }
  }
  if (audience === 'learners' || audience === 'both') {
    for (const branchRef of branches) {
      const classes = classId ? [branchRef.collection('classes').doc(classId)] :
        (await branchRef.collection('classes').get()).docs.map((doc) => doc.ref);
      for (const classRef of classes) {
        const learners = await classRef.collection('learners').get();
        for (const learner of learners.docs) {
          const uid = await learnerUid(learner.data(), learner.id);
          if (uid) recipients.add(uid);
        }
      }
    }
    if (!branch) {
      const students = await root.collection('students').get();
      for (const student of students.docs) {
        const uid = await learnerUid(student.data(), student.id);
        if (uid) recipients.add(uid);
      }
    }
  }
  recipients.delete(authorId);
  const ids = [...recipients].filter((id) => !id.startsWith('demo_'));
  const title = String(data.title || academy.get('name') || 'Academy update');
  const body = String(data.body || '');
  const noteId = `academy_${academyId}_${broadcastId}`;
  for (let index = 0; index < ids.length; index += 20) {
    await Promise.all(ids.slice(index, index + 20).map((uid) =>
      notifyUser(uid, title, body, 'announcement', noteId, false)));
  }
  await event.data.ref.update({ status: 'sent', recipientCount: ids.length,
    sentAt: Timestamp.now() });
});
