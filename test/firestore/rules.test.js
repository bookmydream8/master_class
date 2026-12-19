const { readFileSync } = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, test } = require('node:test');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  query,
  where,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  collectionGroup,
  setDoc,
  updateDoc,
  Timestamp,
  serverTimestamp,
  writeBatch,
} = require('firebase/firestore');

const projectId = 'demo-master-class';
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: readFileSync(path.resolve(__dirname, '../../firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

function db(uid) {
  return uid
    ? testEnv.authenticatedContext(uid).firestore()
    : testEnv.unauthenticatedContext().firestore();
}

async function seed(writer) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await writer(context.firestore());
  });
}

const now = () => Timestamp.now();

test('multiple MC invitations remain scoped to one branch and require recipient acceptance', async () => {
  await seed(async (store) => {
    await setDoc(doc(store, 'academies/a1'), { ownerId: 'owner', name: 'Academy' });
    await setDoc(doc(store, 'academies/a1/branches/north'), { name: 'North' });
    await setDoc(doc(store, 'profiles/teacher1'), { mcId: 'MC000001' });
    await setDoc(doc(store, 'profiles/teacher2'), { mcId: 'MC000002' });
  });
  const owner = db('owner');
  const batch = writeBatch(owner);
  const invite = { academyId: 'a1', branchId: 'north', academyName: 'Academy', branchName: 'North', role: 'master', invitedBy: 'owner', status: 'invited', createdAt: serverTimestamp() };
  for (const code of ['MC000001', 'MC000002']) batch.set(doc(owner, `branchInvitesByMc/${code}/items/a1_north`), invite);
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(db('teacher1'), 'branchInvitesByMc/MC000001/items/a1_north')));
  await assertFails(getDoc(doc(db('teacher2'), 'branchInvitesByMc/MC000001/items/a1_north')));
  await assertSucceeds(setDoc(doc(db('teacher1'), 'academies/a1/branches/north/members/teacher1'), { userId: 'teacher1', name: 'Teacher', role: 'master' }));
  await assertSucceeds(updateDoc(doc(db('teacher1'), 'branchInvitesByMc/MC000001/items/a1_north'), { status: 'accepted', memberUid: 'teacher1' }));
  await assertFails(setDoc(doc(db('teacher2'), 'academies/a1/branches/north/members/teacher2'), { userId: 'teacher2', name: 'Teacher', role: 'admin' }));
});

test('branch supervisors and helpers are private name-only staff, not teacher accounts', async () => {
  await seed(async (store) => {
    await setDoc(doc(store, 'academies/a1'), { ownerId: 'owner', name: 'Academy' });
    for (const branch of ['north', 'south']) await setDoc(doc(store, `academies/a1/branches/${branch}`), { name: branch });
    await setDoc(doc(store, 'academies/a1/branches/north/members/admin'), { userId: 'admin', role: 'admin' });
    await setDoc(doc(store, 'academies/a1/owners/coowner'), { userId: 'coowner' });
  });
  const staff = { name: 'Anita', role: 'helper', branchId: 'north', branchName: 'North', phone: '', salaryAmount: 1000, hours: { mon: 4 } };
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/a1/branchStaff/helper1'), staff));
  await assertSucceeds(setDoc(doc(db('admin'), 'academies/a1/branchStaff/supervisor1'), { ...staff, role: 'supervisor' }));
  await assertSucceeds(getDocs(collection(db('coowner'), 'academies/a1/branchStaff')));
  await assertSucceeds(getDocs(query(collection(db('admin'), 'academies/a1/branchStaff'), where('branchId', '==', 'north'))));
  await assertFails(getDocs(collection(db('admin'), 'academies/a1/branchStaff')));
  await assertFails(setDoc(doc(db('admin'), 'academies/a1/branchStaff/other'), { ...staff, branchId: 'south' }));
  await assertFails(updateDoc(doc(db('admin'), 'academies/a1/branchStaff/helper1'), { branchId: 'south' }));
  for (const uid of [null, 'stranger', 'helper1']) {
    await assertFails(getDoc(doc(db(uid), 'academies/a1/branchStaff/helper1')));
    await assertFails(setDoc(doc(db(uid), 'academies/a1/branchStaff/bad'), staff));
  }
  await assertFails(getDocs(collection(db('helper1'), 'academies/a1/batches')));
  await assertFails(setDoc(doc(db('owner'), 'academies/a1/branchStaff/badrole'), { ...staff, role: 'teacher' }));
  await assertFails(setDoc(doc(db('owner'), 'academies/a1/branchStaff/account'), { ...staff, userId: 'helper1' }));
  await assertFails(setDoc(doc(db('owner'), 'academies/a1/branchStaff/negative'), { ...staff, salaryAmount: -1 }));
  await assertSucceeds(deleteDoc(doc(db('admin'), 'academies/a1/branchStaff/helper1')));
});

test('monthly learner fees are owner-only and survive learner deletion', async () => {
  await seed(async (store) => {
    await setDoc(doc(store, 'academies/a1'), { ownerId: 'owner', name: 'Academy' });
    await setDoc(doc(store, 'academies/a1/owners/coowner'), { userId: 'coowner' });
    await setDoc(doc(store, 'academies/a1/branches/b1/members/admin'), { userId: 'admin', role: 'admin' });
  });
  const record = {
    learnerPath: 'academies/a1/students/s1', learnerId: 's1', enrollmentId: 'enrollment1', name: 'Learner',
    mcId: 'MC-0001', branchId: 'b1', branchName: 'North', month: '2026-12',
    billed: 1000, paid: 400, updatedAt: serverTimestamp(),
  };
  const ownerDb = db('owner');
  const batch = writeBatch(ownerDb);
  batch.set(doc(ownerDb, 'academies/a1/students/s1'), { name: 'Learner', amountPaid: 400, feeBilledTotal: 1000 });
  batch.set(doc(ownerDb, 'academies/a1/learnerFees/s1_2026-12'), record);
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDocs(collection(db('coowner'), 'academies/a1/learnerFees')));
  await assertSucceeds(updateDoc(doc(db('coowner'), 'academies/a1/learnerFees/s1_2026-12'), { paid: 700, updatedAt: serverTimestamp() }));
  for (const uid of [null, 'stranger', 'admin', 's1']) {
    await assertFails(getDocs(collection(db(uid), 'academies/a1/learnerFees')));
    await assertFails(setDoc(doc(db(uid), 'academies/a1/learnerFees/bad'), record));
  }
  await assertFails(setDoc(doc(db('owner'), 'academies/a1/learnerFees/negative'), { ...record, paid: -1 }));
  await assertFails(setDoc(doc(db('owner'), 'academies/a1/learnerFees/badmonth'), { ...record, month: '2026-13' }));
  await assertFails(setDoc(doc(db('owner'), 'academies/a1/learnerFees/extra'), { ...record, public: true }));
  await assertSucceeds(deleteDoc(doc(db('owner'), 'academies/a1/students/s1')));
  await assertSucceeds(getDoc(doc(db('owner'), 'academies/a1/learnerFees/s1_2026-12')));
  await assertFails(deleteDoc(doc(db('owner'), 'academies/a1/learnerFees/s1_2026-12')));
});

test('member totals are readable but cannot be forged by clients', async () => {
  await seed(async (store) => {
    await setDoc(doc(store, 'statistics/members'), { learners: 2, masters: 1 });
  });
  await assertSucceeds(getDoc(doc(db(null), 'statistics/members')));
  await assertFails(setDoc(doc(db('member'), 'statistics/members'), { learners: 999, masters: 999 }));
  await assertFails(getDocs(collection(db('member'), 'statistics')));
});

test('profile completion accepts Both and still protects ownership and verification', async () => {
  const profile = {
    name: 'Member', email: 'member@example.com', pictureUrl: '',
    city: 'Bangalore', preferredPhysicalCity: 'Bangalore',
    nearbyAreas: [], preferredPhysicalArea: '', role: 'Both',
    expertDetails: 'Music teacher', registrationCompleted: true, updatedAt: now(),
  };
  await assertSucceeds(setDoc(doc(db('member'), 'profiles/member'), profile));
  await assertFails(setDoc(doc(db('stranger'), 'profiles/member'), profile));
  await assertFails(updateDoc(doc(db('member'), 'profiles/member'), { verified: true }));
  await assertFails(updateDoc(doc(db('member'), 'profiles/member'), { role: 'Admin' }));
  await assertSucceeds(updateDoc(doc(db('member'), 'profiles/member'), {
    role: 'Learner',
    topicInterests: ['Pottery'],
  }));
  await assertSucceeds(updateDoc(doc(db('member'), 'profiles/member'), {
    role: 'Master',
    topicInterests: ['Music · Guitar', 'Pottery'],
  }));
});

test('only the listing master can delete an attendance session', async () => {
  await seed(async (store) => {
    await setDoc(doc(store, 'listings/session-class'), { creatorId: 'master' });
    await setDoc(doc(store, 'listings/session-class/attendance/2026-12-12'), {
      date: '2026-12-12', marks: {},
    });
  });
  const path = 'listings/session-class/attendance/2026-12-12';
  await assertFails(deleteDoc(doc(db('learner'), path)));
  await assertFails(deleteDoc(doc(db('stranger'), path)));
  await assertSucceeds(deleteDoc(doc(db('master'), path)));
});

test('direct chat inbox is visible only to its members', async () => {
  const learner = db('learner');
  const master = db('master');
  const stranger = db('stranger');
  const chat = doc(learner, 'direct_chats/learner__master');
  await assertSucceeds(setDoc(chat, {
    members: ['learner', 'master'],
    updatedAt: serverTimestamp(),
    lastText: 'Hello',
  }));
  await assertSucceeds(getDocs(query(
    collection(master, 'direct_chats'),
    where('members', 'array-contains', 'master'),
  )));
  await assertFails(getDocs(query(
    collection(stranger, 'direct_chats'),
    where('members', 'array-contains', 'master'),
  )));
  await assertFails(getDocs(collection(master, 'direct_chats')));
  await assertSucceeds(updateDoc(doc(master, 'direct_chats/learner__master'), {
    updatedAt: serverTimestamp(),
    lastText: 'Hi there',
  }));
  await assertSucceeds(setDoc(doc(master, 'direct_chats/learner__master/messages/m1'), {
    authorId: 'master', text: 'Hi there', createdAt: serverTimestamp(),
  }));
});

test('academy co-owners and branch admins have separate broadcast scopes', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'academies/a1'), { ownerId: 'owner', name: 'Raga House' });
    await setDoc(doc(adminDb, 'academies/a1/branches/b1'), { name: 'North' });
    await setDoc(doc(adminDb, 'academies/a1/branches/b1/members/admin1'), {
      userId: 'admin1', role: 'admin', name: 'Admin',
    });
  });
  const payload = (authorId, audience, branchId = '', classId = '') => ({
    authorId, audience, branchId, classId,
    title: 'Class update', body: 'Please check the new schedule.',
    createdAt: serverTimestamp(),
  });
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/a1/broadcasts/owner1'),
    payload('owner', 'both')));
  await assertSucceeds(setDoc(doc(db('admin1'), 'academies/a1/broadcasts/branch1'),
    payload('admin1', 'learners', 'b1')));
  await assertFails(setDoc(doc(db('admin1'), 'academies/a1/broadcasts/bad1'),
    payload('admin1', 'teachers', 'b1')));
  await assertFails(setDoc(doc(db('admin1'), 'academies/a1/broadcasts/bad2'),
    payload('admin1', 'learners')));
  await assertFails(setDoc(doc(db('stranger'), 'academies/a1/broadcasts/bad3'),
    payload('stranger', 'learners', 'b1')));

  const address = 'coowner@example.com';
  const coowner = testEnv.authenticatedContext('coowner', { email: address }).firestore();
  const invitePath = `academyOwnerInvitesByEmail/${address}/items/a1`;
  await assertSucceeds(setDoc(doc(db('owner'), invitePath), {
    academyId: 'a1', academyName: 'Raga House', email: address,
    status: 'invited', invitedBy: 'owner', createdAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(coowner, invitePath), { status: 'accepted' }));
  await assertSucceeds(setDoc(doc(coowner, 'academies/a1/owners/coowner'), {
    userId: 'coowner', email: address, joinedAt: serverTimestamp(),
  }));
  await assertSucceeds(setDoc(doc(coowner, 'academies/a1/broadcasts/coowner1'),
    payload('coowner', 'teachers', 'b1')));
});

test('listings are public to read and only the owner can change them', async () => {
  await assertSucceeds(setDoc(doc(db('master'), 'listings/class1'), {
    creatorId: 'master',
    title: 'Tabla hands-on',
  }));
  await assertSucceeds(getDoc(doc(db(null), 'listings/class1')));
  await assertFails(setDoc(doc(db('learner'), 'listings/class1'), {
    creatorId: 'learner',
    title: 'Taken over',
  }));
  await assertFails(deleteDoc(doc(db('learner'), 'listings/class1')));
  await assertSucceeds(updateDoc(doc(db('master'), 'listings/class1'), { title: 'Tabla, evening' }));
});

test('only the owner can hide a listing', async () => {
  await assertSucceeds(setDoc(doc(db('master'), 'listings/class1'), {
    creatorId: 'master',
    title: 'Hindustani vocals',
    hidden: false,
  }));
  await assertFails(updateDoc(doc(db('learner'), 'listings/class1'), {
    hidden: true,
  }));
  await assertSucceeds(updateDoc(doc(db('master'), 'listings/class1'), {
    hidden: true,
  }));
  await assertFails(setDoc(doc(db('master'), 'listings/bad'), {
    creatorId: 'master',
    title: 'Bad hide',
    hidden: 'yes',
  }));
});

test('an admin can delete a listing and nobody can grant themselves admin', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/class1'), { creatorId: 'master', title: 'Tabla' });
    await setDoc(doc(adminDb, 'admins/admin1'), { note: 'console' });
  });
  await assertFails(setDoc(doc(db('learner'), 'admins/learner'), { note: 'no' }));
  await assertFails(getDoc(doc(db('learner'), 'admins/admin1')));
  await assertSucceeds(getDoc(doc(db('admin1'), 'admins/admin1')));
  await assertSucceeds(deleteDoc(doc(db('admin1'), 'listings/class1')));
});

test('the MC ID counter only moves forward by one', async () => {
  await assertFails(setDoc(doc(db(null), 'counters/memberId'), { next: 100001 }));
  await assertSucceeds(setDoc(doc(db('learner'), 'counters/memberId'), { next: 100001 }));
  await assertFails(updateDoc(doc(db('learner'), 'counters/memberId'), { next: 100245 }));
  await assertFails(setDoc(doc(db('learner'), 'counters/memberId'), { next: 100002, extra: true }));
  await assertSucceeds(updateDoc(doc(db('other'), 'counters/memberId'), { next: 100002 }));
  await assertFails(deleteDoc(doc(db('other'), 'counters/memberId')));
});

test('a profile MC ID cannot be changed once it is set', async () => {
  const learner = db('learner');
  await assertFails(getDoc(doc(db(null), 'profiles/learner')));
  await assertSucceeds(setDoc(doc(learner, 'profiles/learner'), {
    mcId: 'MC100245',
    uid: 'learner',
    role: 'Learner',
    upiId: 'learner@oksbi',
    topicInterests: ['Music'],
    updatedAt: now(),
  }));
  await assertFails(updateDoc(doc(learner, 'profiles/learner'), { mcId: 'MC100999' }));
  await assertSucceeds(updateDoc(doc(learner, 'profiles/learner'), {
    city: 'Bangalore',
    fcmTokens: ['token-a'],
    updatedAt: now(),
  }));
  await assertFails(setDoc(doc(db('other'), 'profiles/learner'), { city: 'Elsewhere' }));
  await assertSucceeds(getDoc(doc(db('other'), 'profiles/learner')));
});

test('roster writes stay with the right person', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/class1'), { creatorId: 'master', title: 'Hindustani vocals' });
    await setDoc(doc(adminDb, 'profiles/learner'), { mcId: 'MC100245' });
    await setDoc(doc(adminDb, 'profiles/master'), { mcId: 'MC100001' });
  });
  const learner = db('learner');
  const master = db('master');
  const stranger = db('stranger');

  await assertFails(getDocs(collection(stranger, 'listings/class1/enrollments')));
  await assertSucceeds(setDoc(doc(learner, 'listings/class1/enrollments/MC100245'), {
    mcId: 'MC100245',
    userId: 'learner',
    userName: 'Anita',
    attendees: [{ id: 'asha', name: 'Asha', age: '9', phone: '', batchId: 'morning' }],
  }));
  await assertFails(setDoc(doc(learner, 'listings/class1/enrollments/MC100999'), {
    mcId: 'MC100999',
    userId: 'learner',
    userName: 'Anita',
    attendees: [{ id: 'x', name: 'X', age: '', phone: '', batchId: '' }],
  }));

  await assertSucceeds(setDoc(doc(learner, 'listings/class1/fees/MC100245_asha'), {
    mcId: 'MC100245',
    attendeeId: 'asha',
    amountPaid: 0,
    unitAmount: 800,
    feePeriod: 'month',
  }));
  await assertFails(updateDoc(doc(learner, 'listings/class1/fees/MC100245_asha'), { amountPaid: 800 }));
  await assertSucceeds(updateDoc(doc(learner, 'listings/class1/fees/MC100245_asha'), {
    utr: '123456789012',
    utrStatus: 'submitted',
    claimedAmount: 400,
  }));
  await assertSucceeds(updateDoc(doc(master, 'listings/class1/fees/MC100245_asha'), {
    amountPaid: 400,
    utrStatus: 'verified',
  }));

  await assertFails(setDoc(doc(learner, 'listings/class1/attendance/2026-11-15'), {
    date: '2026-11-15',
    marks: { 'MC100245:asha': 'present' },
  }));
  await assertSucceeds(setDoc(doc(master, 'listings/class1/attendance/2026-11-15'), {
    date: '2026-11-15',
    marks: { 'MC100245:asha': 'present' },
  }));
  await assertSucceeds(getDocs(collection(learner, 'listings/class1/attendance')));
  await assertFails(getDocs(collection(stranger, 'listings/class1/fees')));
  await assertSucceeds(setDoc(doc(master, 'listings/class1/attendancePlaces/2026-11-15'), {
    markedByUid: 'master',
    mcId: 'MC100001',
    date: '2026-11-15',
    locationStatus: 'recorded',
    address: 'Jayanagar',
    lat: 12.93,
    lng: 77.58,
    accuracy: 12,
    distanceMeters: 30,
    away: false,
    markedAt: now(),
  }));
  await assertFails(getDoc(doc(learner, 'listings/class1/attendancePlaces/2026-11-15')));
  await assertFails(updateDoc(doc(master, 'listings/class1/attendancePlaces/2026-11-15'), { address: 'Moved' }));

  await assertSucceeds(updateDoc(doc(master, 'listings/class1/enrollments/MC100245'), {
    attendees: [{ id: 'asha', name: 'Asha', age: '9', phone: '', batchId: 'evening' }],
  }));
});

test('reviews are one per joined learner', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/class1'), { creatorId: 'master', title: 'Hindustani vocals' });
    await setDoc(doc(adminDb, 'profiles/learner'), { mcId: 'MC100245' });
    await setDoc(doc(adminDb, 'profiles/outsider'), { mcId: 'MC100300' });
    await setDoc(doc(adminDb, 'listings/class1/enrollments/MC100245'), {
      mcId: 'MC100245',
      userId: 'learner',
      userName: 'Anita',
      attendees: [],
    });
  });
  const review = {
    listingId: 'class1',
    listingTitle: 'Hindustani vocals',
    masterId: 'master',
    masterName: 'Meera',
    authorId: 'learner',
    authorName: 'Anita',
    mcId: 'MC100245',
    classRating: 5,
    masterRating: 4,
    text: 'Clear and kind.',
    createdAt: '2026-11-15',
  };
  await assertFails(setDoc(doc(db('outsider'), 'listings/class1/reviews/outsider'), {
    ...review,
    authorId: 'outsider',
  }));
  await assertSucceeds(setDoc(doc(db('learner'), 'listings/class1/reviews/learner'), review));
  await assertFails(setDoc(doc(db('learner'), 'listings/class1/reviews/someone-else'), review));
  await assertSucceeds(getDoc(doc(db(null), 'listings/class1/reviews/learner')));
  await assertSucceeds(setDoc(doc(db('learner'), 'profiles/master/receivedReviews/class1_learner'), review));
  await assertFails(getDoc(doc(db('learner'), 'profiles/master/receivedReviews/class1_learner')));
  await assertSucceeds(getDoc(doc(db('master'), 'profiles/master/receivedReviews/class1_learner')));
});

test('batches and announcements are written only by the master', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/class1'), { creatorId: 'master', title: 'Hindustani vocals' });
  });
  const batch = {
    name: 'Morning',
    days: ['Mon', 'Wed'],
    time: '07:00',
    capacity: 8,
    startDate: '2026-11-16',
    endDate: '2026-12-31',
  };
  await assertFails(setDoc(doc(db('learner'), 'listings/class1/batches/morning'), batch));
  await assertSucceeds(setDoc(doc(db('master'), 'listings/class1/batches/morning'), batch));
  await assertFails(setDoc(doc(db('learner'), 'listings/class1/announcements/a1'), {
    title: 'Holiday',
    body: 'No class on Friday.',
    batchId: '',
    authorId: 'learner',
    createdAt: '2026-11-15T00:00:00.000Z',
  }));
  await assertSucceeds(setDoc(doc(db('master'), 'listings/class1/announcements/a1'), {
    title: 'Holiday',
    body: 'No class on Friday.',
    batchId: '',
    authorId: 'master',
    createdAt: '2026-11-15T00:00:00.000Z',
  }));
  await assertSucceeds(getDoc(doc(db(null), 'listings/class1/announcements/a1')));
});

test('a learner records only their own interest and the master can read it', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/class1'), { creatorId: 'master', title: 'Tabla' });
    await setDoc(doc(adminDb, 'profiles/learner'), { mcId: 'MC100245' });
    await setDoc(doc(adminDb, 'listings_contact/class1'), {
      creatorId: 'master',
      contactNumber: '9845000000',
      masterName: 'Meera',
      masterEmail: 'meera@example.com',
      masterPhone: '9845000000',
      upiId: 'meera@oksbi',
    });
  });
  const interest = {
    userId: 'learner',
    listingId: 'class1',
    status: 'interested',
    listingTitle: 'Tabla',
    userName: 'Anita',
    userEmail: 'anita@example.com',
    mcId: 'MC100245',
    contactNumber: '9845011122',
    createdAt: '2026-11-15T03:30:00.000Z',
  };
  await assertFails(getDoc(doc(db(null), 'listings_contact/class1')));
  await assertFails(getDoc(doc(db('learner'), 'listings_contact/class1')));
  await assertFails(getDoc(doc(db('stranger'), 'listings/class1/interests/learner')));
  await assertFails(setDoc(doc(db('learner'), 'listings/class1/interests/stranger'), {
    ...interest,
    userId: 'stranger',
  }));
  await assertFails(setDoc(doc(db('learner'), 'listings/class1/interests/learner'), {
    ...interest,
    mcId: 'not-an-id',
  }));
  await assertSucceeds(setDoc(doc(db('learner'), 'listings/class1/interests/learner'), interest));
  await assertSucceeds(getDoc(doc(db('learner'), 'listings/class1/interests/learner')));
  await assertSucceeds(getDoc(doc(db('master'), 'listings/class1/interests/learner')));
  await assertSucceeds(getDocs(collection(db('master'), 'listings/class1/interests')));
  await assertFails(getDocs(collection(db('stranger'), 'listings/class1/interests')));
  await assertSucceeds(getDoc(doc(db('learner'), 'listings_contact/class1')));
  await assertFails(getDoc(doc(db('stranger'), 'listings_contact/class1')));
  await assertSucceeds(getDoc(doc(db('master'), 'listings_contact/class1')));
});

test('inbox and saved classes belong to the profile owner', async () => {
  const note = {
    title: 'Class reminder',
    body: 'Hindustani vocals starts tomorrow.',
    kind: 'class_reminder',
    read: false,
    createdAt: now(),
  };
  await assertSucceeds(setDoc(doc(db('learner'), 'profiles/learner/notifications/n1'), note));
  await assertFails(getDoc(doc(db('other'), 'profiles/learner/notifications/n1')));
  await assertFails(setDoc(doc(db('other'), 'profiles/learner/notifications/n2'), {
    ...note,
    kind: 'fee_due',
  }));
  await assertSucceeds(setDoc(doc(db('master'), 'profiles/learner/notifications/n3'), {
    ...note,
    kind: 'announcement',
    title: 'Bring the book',
    body: 'Page 12.',
  }));
  await assertSucceeds(setDoc(doc(db('learner'), 'profiles/learner/saved/class1'), {
    listingId: 'class1',
    title: 'Hindustani vocals',
    savedAt: now(),
  }));
  await assertFails(getDocs(collection(db('other'), 'profiles/learner/saved')));
});

function emailDb(uid, email) {
  return testEnv.authenticatedContext(uid, { email }).firestore();
}

test('city areas can be created by auto-fill and extended by one name', async () => {
  const path = 'city_areas/bangalore';
  await assertFails(setDoc(doc(db(null), path), {
    names: ['Indiranagar'],
    source: 'seed',
    updatedAt: now(),
  }));
  await assertFails(setDoc(doc(db('master'), path), {
    names: ['Indiranagar'],
    source: 'custom',
    updatedAt: now(),
  }));
  await assertSucceeds(setDoc(doc(db('master'), path), {
    names: ['Indiranagar', 'Jayanagar'],
    source: 'seed',
    updatedAt: now(),
  }));
  await assertSucceeds(updateDoc(doc(db('learner'), path), {
    names: ['Indiranagar', 'Jayanagar', 'Whitefield'],
    added: 'Whitefield',
    updatedAt: now(),
  }));
  await assertFails(updateDoc(doc(db('learner'), path), {
    names: ['Indiranagar'],
    added: 'Indiranagar',
    updatedAt: now(),
  }));
  await assertFails(updateDoc(doc(db('learner'), path), {
    names: ['Indiranagar', 'Jayanagar', 'Whitefield', 'A'],
    added: 'A',
    updatedAt: now(),
  }));
  await assertFails(deleteDoc(doc(db('master'), path)));
});

test('an online listing cannot expire more than 31 days out', async () => {
  const postedAt = Timestamp.fromMillis(Date.now());
  const soon = Timestamp.fromMillis(Date.now() + 10 * 24 * 60 * 60 * 1000);
  const late = Timestamp.fromMillis(Date.now() + 40 * 24 * 60 * 60 * 1000);
  await assertSucceeds(setDoc(doc(db('master'), 'listings/online1'), {
    creatorId: 'master',
    title: 'Online Hindi',
    listing_type: 'online',
    postedAt,
    expires_at: soon,
  }));
  await assertFails(setDoc(doc(db('master'), 'listings/online2'), {
    creatorId: 'master',
    title: 'Too long',
    listing_type: 'online',
    postedAt,
    expires_at: late,
  }));
  await assertSucceeds(setDoc(doc(db('master'), 'listings/academy1'), {
    creatorId: 'master',
    title: 'Academy batch',
    listing_type: 'online',
    is_academy: true,
    academyId: 'academy-1',
    postedAt,
    expires_at: late,
  }));
  await assertSucceeds(updateDoc(doc(db('master'), 'listings/online1'), {
    creatorId: 'master',
    title: 'Online Hindi',
    listing_type: 'online',
    renewedAt: Timestamp.fromMillis(Date.now()),
    expires_at: Timestamp.fromMillis(Date.now() + 20 * 24 * 60 * 60 * 1000),
  }));
  await assertFails(updateDoc(doc(db('master'), 'listings/online1'), {
    creatorId: 'master',
    title: 'Online Hindi',
    listing_type: 'online',
    renewedAt: Timestamp.fromMillis(Date.now()),
    expires_at: late,
  }));
});

test('an owner can extend a physical, event, or competition expiry with no 31-day cap', async () => {
  const far = Timestamp.fromMillis(Date.now() + 400 * 24 * 60 * 60 * 1000);
  const renewedAt = Timestamp.fromMillis(Date.now());
  for (const [id, listingType] of [
    ['physical1', 'physical'],
    ['event1', 'event'],
    ['comp1', 'competition'],
  ]) {
    await assertSucceeds(setDoc(doc(db('master'), `listings/${id}`), {
      creatorId: 'master',
      title: listingType,
      listing_type: listingType,
      expires_at: far,
    }));
    await assertSucceeds(updateDoc(doc(db('master'), `listings/${id}`), {
      creatorId: 'master',
      title: listingType,
      listing_type: listingType,
      renewedAt,
      expires_at: far,
    }));
    await assertFails(updateDoc(doc(db('stranger'), `listings/${id}`), {
      creatorId: 'master',
      title: 'Taken',
      listing_type: listingType,
      renewedAt,
      expires_at: far,
    }));
  }
});

test('an academy owner can add a branch with city and areas', async () => {
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/branch-academy'), {
    ownerId: 'owner',
    name: 'Raga House',
  }));
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/branch-academy/branches/north'), {
    name: 'North',
    city: 'Bangalore',
    address: 'Jayanagar 4th block',
    areas: ['Jayanagar', 'JP Nagar'],
  }));
  await assertFails(setDoc(doc(db('stranger'), 'academies/branch-academy/branches/east'), {
    name: 'East',
    city: 'Bangalore',
  }));
});

test('an owner can activate a teacher, and that teacher can leave', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'profiles/teacher'), { mcId: 'MC100245', name: 'Asha' });
  });
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/direct-academy'), {
    ownerId: 'owner',
    name: 'Raga House',
  }));
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/direct-academy/teachers/teacher'), {
    userId: 'teacher',
    name: 'Asha',
    status: 'active',
    salaryAmount: 12000,
  }));
  await assertFails(setDoc(doc(db('stranger'), 'academies/direct-academy/teachers/stranger'), {
    userId: 'stranger',
    name: 'Stranger',
    status: 'active',
  }));
  await assertSucceeds(deleteDoc(doc(db('teacher'), 'academies/direct-academy/teachers/teacher')));
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/direct-academy/teachers/other'), {
    userId: 'other',
    name: 'Other',
    status: 'active',
  }));
  await assertFails(deleteDoc(doc(db('stranger'), 'academies/direct-academy/teachers/other')));
  await assertSucceeds(setDoc(doc(db('teacher'), 'memberIds/MC100245'), {
    uid: 'teacher',
    name: 'Asha',
  }));
  await assertFails(setDoc(doc(db('stranger'), 'memberIds/MC100245'), {
    uid: 'stranger',
    name: 'Taken',
  }));
});

test('teachers and learners can find their academy, and branch classes are readable', async () => {
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/schedule-academy'), {
    ownerId: 'owner',
    name: 'Raga House',
  }));
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/schedule-academy/teachers/teacher'), {
    userId: 'teacher',
    name: 'Asha',
    status: 'active',
  }));
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/schedule-academy/students/learner-row'), {
    userId: 'learner',
    name: 'Leela',
    status: 'pending',
  }));
  await assertSucceeds(setDoc(doc(db('owner'), 'academies/schedule-academy/branches/north/classes/evening'), {
    name: 'Evening raag',
  }));
  await assertSucceeds(getDocs(query(
    collectionGroup(db('teacher'), 'teachers'),
    where('userId', '==', 'teacher'),
  )));
  await assertSucceeds(getDocs(query(
    collectionGroup(db('learner'), 'students'),
    where('userId', '==', 'learner'),
  )));
  await assertFails(getDocs(query(
    collectionGroup(db('stranger'), 'students'),
    where('userId', '==', 'learner'),
  )));
  await assertSucceeds(updateDoc(doc(db('owner'), 'academies/schedule-academy/students/learner-row'), {
    status: 'active',
  }));
  await assertSucceeds(getDoc(doc(db('learner'), 'academies/schedule-academy/branches/north/classes/evening')));
  await assertFails(getDoc(doc(db('stranger'), 'academies/schedule-academy/students/learner-row')));
});

test('academy owner, teacher, and student stay in their roles', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'profiles/learner'), { mcId: 'MC100245', phoneNumber: '9845011122' });
  });
  const owner = db('owner');
  await assertSucceeds(setDoc(doc(owner, 'academies/ac1'), {
    ownerId: 'owner',
    name: 'Raga Academy',
    address: 'Jayanagar, Bangalore',
  }));
  await assertFails(setDoc(doc(db('stranger'), 'academies/ac1/teachers/stranger'), {
    userId: 'stranger',
    status: 'active',
    salaryAmount: 1,
    name: 'Nope',
  }));
  const invite = {
    academyId: 'ac1',
    academyName: 'Raga Academy',
    ownerId: 'owner',
    status: 'invited',
    salaryAmount: 15000,
    teacherName: 'Asha',
  };
  await assertSucceeds(setDoc(doc(owner, 'academyInvitesByEmail/asha@example.com/items/ac1'), invite));
  await assertFails(getDoc(doc(db('stranger'), 'academyInvitesByEmail/asha@example.com/items/ac1')));
  const teacher = emailDb('teacher', 'asha@example.com');
  await assertSucceeds(getDoc(doc(teacher, 'academyInvitesByEmail/asha@example.com/items/ac1')));
  await assertSucceeds(updateDoc(doc(teacher, 'academyInvitesByEmail/asha@example.com/items/ac1'), {
    status: 'accepted',
    teacherUid: 'teacher',
  }));
  await assertSucceeds(setDoc(doc(teacher, 'academies/ac1/teachers/teacher'), {
    userId: 'teacher',
    status: 'active',
    salaryAmount: 15000,
    name: 'Asha',
  }));
  await assertSucceeds(setDoc(doc(owner, 'academies/ac1/batches/morning'), {
    name: 'Morning',
    schedule: 'Mon 7:00',
    capacity: 12,
    teacherUid: 'teacher',
  }));
  await assertSucceeds(setDoc(doc(owner, 'academies/ac1/batches/evening'), {
    name: 'Evening',
    schedule: 'Tue 18:00',
    capacity: 12,
    teacherUid: 'someone',
  }));
  await assertSucceeds(setDoc(doc(teacher, 'academies/ac1/attendance/morning_2026-11-22'), {
    batchId: 'morning',
    date: '2026-11-22',
    marks: { s1: 'present' },
    authorId: 'teacher',
    teacherUid: 'teacher',
  }));
  await assertFails(setDoc(doc(teacher, 'academies/ac1/attendance/evening_2026-11-22'), {
    batchId: 'evening',
    date: '2026-11-22',
    marks: {},
    authorId: 'teacher',
    teacherUid: 'teacher',
  }));
  await assertSucceeds(setDoc(doc(teacher, 'academies/ac1/announcements/a1'), {
    batchId: 'morning',
    title: 'Bring the book',
    body: 'Page 4.',
    authorId: 'teacher',
    teacherUid: 'teacher',
    createdAt: '2026-11-22T00:00:00.000Z',
  }));
  await assertFails(setDoc(doc(teacher, 'academies/ac1/announcements/a2'), {
    batchId: 'evening',
    title: 'Wrong batch',
    body: 'No.',
    authorId: 'teacher',
    teacherUid: 'teacher',
    createdAt: '2026-11-22T00:00:00.000Z',
  }));
  await assertSucceeds(setDoc(doc(owner, 'academies/ac1/students/MC100245'), {
    name: 'Anita',
    mcId: 'MC100245',
    userId: 'learner',
    batchId: 'morning',
    batchTeacherUid: 'teacher',
    unitAmount: 2000,
    feePeriod: 'month',
    monthsBilled: 1,
    amountPaid: 500,
  }));
  await assertSucceeds(setDoc(doc(owner, 'academies/ac1/students/MC100999'), {
    name: 'Other',
    mcId: 'MC100999',
    userId: 'other',
    batchId: 'evening',
    batchTeacherUid: 'someone',
    unitAmount: 1000,
    feePeriod: 'course',
    monthsBilled: 1,
    amountPaid: 0,
  }));
  await assertSucceeds(getDoc(doc(db('learner'), 'academies/ac1/students/MC100245')));
  await assertFails(getDoc(doc(db('learner'), 'academies/ac1/students/MC100999')));
  await assertSucceeds(setDoc(doc(owner, 'academies/ac1/salaries/teacher_2026-11'), {
    teacherUid: 'teacher',
    month: '2026-11',
    total: 15000,
    paid: 5000,
  }));
  await assertSucceeds(getDoc(doc(teacher, 'academies/ac1/salaries/teacher_2026-11')));
  await assertFails(updateDoc(doc(teacher, 'academies/ac1/salaries/teacher_2026-11'), { paid: 15000 }));
  await assertFails(getDoc(doc(db('learner'), 'academies/ac1/salaries/teacher_2026-11')));
  await assertSucceeds(getDocs(collection(owner, 'academies/ac1/students')));
  const place = {
    markedByUid: 'teacher',
    mcId: 'MC100300',
    date: '2026-11-24',
    batchId: 'morning',
    locationStatus: 'recorded',
    address: 'Jayanagar, Bangalore',
    lat: 12.93,
    lng: 77.58,
    accuracy: 15,
    distanceMeters: 40,
    away: false,
    markedAt: now(),
  };
  await assertSucceeds(setDoc(doc(teacher, 'academies/ac1/attendancePlaces/morning_2026-11-24'), place));
  await assertFails(setDoc(doc(teacher, 'academies/ac1/attendancePlaces/evening_2026-11-24'), {
    ...place,
    batchId: 'evening',
  }));
  await assertFails(updateDoc(doc(teacher, 'academies/ac1/attendancePlaces/morning_2026-11-24'), { away: true }));
  await assertSucceeds(getDoc(doc(owner, 'academies/ac1/attendancePlaces/morning_2026-11-24')));
  await assertFails(getDoc(doc(db('learner'), 'academies/ac1/attendancePlaces/morning_2026-11-24')));
});

test('follows, verification, chat, coupons, materials, and session requests', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'profiles/master'), { name: 'Meera', followerCount: 0, role: 'Master' });
    await setDoc(doc(adminDb, 'profiles/learner'), { mcId: 'MC100245', role: 'Learner' });
    await setDoc(doc(adminDb, 'admins/admin1'), { note: 'console' });
    await setDoc(doc(adminDb, 'listings/class1'), { creatorId: 'master', title: 'Tabla' });
  });
  await assertSucceeds(setDoc(doc(db('learner'), 'profiles/master/followers/learner'), {
    userId: 'learner',
    name: 'Anita',
  }));
  await assertFails(setDoc(doc(db('learner'), 'profiles/master/followers/other'), {
    userId: 'other',
    name: 'No',
  }));
  await assertSucceeds(updateDoc(doc(db('learner'), 'profiles/master'), { followerCount: 1 }));
  await assertFails(updateDoc(doc(db('learner'), 'profiles/master'), { followerCount: 9 }));
  await assertFails(updateDoc(doc(db('learner'), 'profiles/learner'), { verified: true }));
  await assertSucceeds(updateDoc(doc(db('admin1'), 'profiles/learner'), { verified: true }));

  await assertSucceeds(setDoc(doc(db('learner'), 'listings/class1/interests/learner'), {
    userId: 'learner',
    listingId: 'class1',
    status: 'interested',
    listingTitle: 'Tabla',
    userName: 'Anita',
  }));
  await assertSucceeds(setDoc(doc(db('master'), 'listings/class1/materials/m1'), {
    title: 'Warmup notes',
    kind: 'note',
    authorId: 'master',
    size: 12,
  }));
  await assertSucceeds(getDoc(doc(db('learner'), 'listings/class1/materials/m1')));
  await assertFails(getDoc(doc(db('stranger'), 'listings/class1/materials/m1')));

  await assertSucceeds(setDoc(doc(db('learner'), 'listings/class1/chats/learner'), {
    listingId: 'class1',
  }));
  await assertSucceeds(setDoc(doc(db('learner'), 'listings/class1/chats/learner/messages/m1'), {
    authorId: 'learner',
    text: 'Hello',
  }));
  await assertFails(setDoc(doc(db('stranger'), 'listings/class1/chats/learner/messages/m2'), {
    authorId: 'stranger',
    text: 'Nope',
  }));
  await assertSucceeds(setDoc(doc(db('master'), 'profiles/master/blocks/learner'), { userId: 'learner' }));
  await assertFails(setDoc(doc(db('learner'), 'listings/class1/chats/learner/messages/m3'), {
    authorId: 'learner',
    text: 'Blocked',
  }));

  await assertSucceeds(setDoc(doc(db('master'), 'listings/class1/coupons/SAVE10'), {
    kind: 'percent',
    value: 10,
    used: 0,
    limit: 5,
  }));
  const learner = db('learner');
  await assertSucceeds(setDoc(doc(learner, 'listings/class1/couponUses/learner'), {
    userId: 'learner',
    code: 'SAVE10',
    counted: false,
  }));
  const batch = writeBatch(learner);
  batch.update(doc(learner, 'listings/class1/coupons/SAVE10'), { used: 1 });
  batch.update(doc(learner, 'listings/class1/couponUses/learner'), {
    counted: true,
    userId: 'learner',
    code: 'SAVE10',
  });
  await assertSucceeds(batch.commit());

  await assertSucceeds(setDoc(doc(db('learner'), 'listings/class1/sessionRequests/r1'), {
    userId: 'learner',
    status: 'pending',
    kind: 'cancel',
    note: 'Travel',
  }));
  await assertSucceeds(updateDoc(doc(db('master'), 'listings/class1/sessionRequests/r1'), {
    status: 'approved',
    userId: 'learner',
  }));
  await assertFails(updateDoc(doc(db('learner'), 'listings/class1/sessionRequests/r1'), {
    status: 'declined',
  }));
});

test('a master offer stores only that master fee and a public profile stays public', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/ask1'), { creatorId: 'learner', title: 'Kannada help' });
    await setDoc(doc(adminDb, 'admins/admin1'), { note: 'console' });
  });
  const learnerDb = db('learner');
  const masterDb = db('master');
  await assertFails(setDoc(doc(masterDb, 'registrations/response_ask1_master'), {
    userId: 'master',
    listingId: 'ask1',
    status: 'interested',
    userName: 'Meera',
    userEmail: 'meera@example.com',
    feeAmount: 500,
    feePeriod: 'month',
    timing: 'Tue 6 pm',
  }));
  const offer = writeBatch(masterDb);
  offer.set(doc(masterDb, 'registrations/response_ask1_master'), {
    userId: 'master',
    listingId: 'ask1',
    status: 'master_ready',
    userName: 'Meera',
    userEmail: 'meera@example.com',
    feeAmount: 800,
    feePeriod: 'month',
    timing: 'Tue, Thu · 6 pm',
  });
  offer.set(doc(masterDb, 'community_responses/ask1/members/master'), {
    listingId: 'ask1',
    responseId: 'response_ask1_master',
    userId: 'master',
    userName: 'Meera',
    status: 'master_ready',
    feeAmount: 800,
    feePeriod: 'month',
    timing: 'Tue, Thu · 6 pm',
  });
  await assertSucceeds(offer.commit());
  const mismatch = writeBatch(masterDb);
  mismatch.set(doc(masterDb, 'registrations/response_ask1_master'), {
    userId: 'master',
    listingId: 'ask1',
    status: 'master_ready',
    userName: 'Meera',
    userEmail: 'meera@example.com',
    feeAmount: 100,
    feePeriod: 'class',
    timing: 'Weekends',
  });
  mismatch.set(doc(masterDb, 'community_responses/ask1/members/master'), {
    listingId: 'ask1',
    responseId: 'response_ask1_master',
    userId: 'master',
    userName: 'Meera',
    status: 'master_ready',
    feeAmount: 900,
    feePeriod: 'month',
    timing: 'Tue, Thu · 6 pm',
  });
  await assertFails(mismatch.commit());
  const card = {
    name: 'Meera',
    pictureUrl: '',
    city: 'Bangalore',
    area: 'Indiranagar',
    categoryId: 'music',
    skills: ['Vocal'],
    experience: '12 years',
    rating: 4.8,
    verified: false,
    classCount: 2,
    updatedAt: now(),
  };
  await assertSucceeds(setDoc(doc(masterDb, 'master_profiles/master'), card));
  await assertFails(setDoc(doc(masterDb, 'master_profiles/master'), {
    ...card,
    nearbyAreas: ['Indiranagar'],
  }));
  await assertSucceeds(setDoc(doc(masterDb, 'master_profiles/master'), {
    ...card,
    areas: ['Indiranagar', 'Jayanagar'],
  }));
  await assertFails(updateDoc(doc(masterDb, 'master_profiles/master'), { verified: true }));
  await assertSucceeds(updateDoc(doc(db('admin1'), 'master_profiles/master'), { verified: true }));
  await assertSucceeds(getDoc(doc(learnerDb, 'master_profiles/master')));
  await assertSucceeds(getDoc(doc(db(null), 'master_profiles/master')));
});

test('a learner can cast and retract one request vote', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/ask1'), {
      creatorId: 'asha',
      title: 'Hindustani evening batch',
      listing_kind: 'class_request',
      vote_count: 0,
    });
  });
  const learner = db('learner');
  const vote = doc(learner, 'class_requests_votes/ask1/votes/learner');
  const listing = doc(learner, 'listings/ask1');
  const increase = writeBatch(learner);
  increase.set(vote, { uid: 'learner', createdAt: now() });
  increase.update(listing, { vote_count: 1 });
  await assertSucceeds(increase.commit());

  const again = writeBatch(learner);
  again.update(listing, { vote_count: 2 });
  await assertFails(again.commit());

  const other = db('other');
  await assertFails(setDoc(doc(other, 'class_requests_votes/ask1/votes/learner'), {
    uid: 'learner',
    createdAt: now(),
  }));

  const down = writeBatch(learner);
  down.delete(vote);
  down.update(listing, { vote_count: 0 });
  await assertSucceeds(down.commit());

  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/ask1'), { vote_count: 1 }, { merge: true });
  });
  const learner2 = db('learner2');
  const jump = writeBatch(learner2);
  jump.set(doc(learner2, 'class_requests_votes/ask1/votes/learner2'), {
    uid: 'learner2',
    createdAt: now(),
  });
  jump.update(doc(learner2, 'listings/ask1'), { vote_count: 3 });
  await assertFails(jump.commit());
});

test('only the owning master can write a class group', async () => {
  await seed(async (adminDb) => {
    await setDoc(doc(adminDb, 'listings/class1'), {
      creatorId: 'master',
      title: 'Hindustani vocals',
      groupId: 'group1',
    });
    await setDoc(doc(adminDb, 'listings/otherClass'), {
      creatorId: 'other',
      title: 'Not mine',
    });
    await setDoc(doc(adminDb, 'profiles/learner'), { mcId: 'MC100245' });
    await setDoc(doc(adminDb, 'listings/class1/enrollments/MC100245'), {
      mcId: 'MC100245',
      userId: 'learner',
      userName: 'Anita',
      attendees: [{ id: 'asha', name: 'Asha' }],
    });
  });
  const master = db('master');
  const group = {
    ownerId: 'master',
    name: 'Morning music',
    description: 'Vocal classes',
    color: 'lilac',
    classIds: [],
    createdAt: now(),
    updatedAt: now(),
  };
  await assertSucceeds(setDoc(doc(master, 'groups/group1'), group));
  await assertSucceeds(getDoc(doc(master, 'groups/group1')));
  await assertFails(getDoc(doc(db('stranger'), 'groups/group1')));
  await assertFails(getDoc(doc(db('learner'), 'groups/group1')));
  await assertFails(setDoc(doc(db('stranger'), 'groups/stolen'), {
    ...group,
    ownerId: 'master',
  }));
  await assertFails(updateDoc(doc(master, 'groups/group1'), { ownerId: 'stranger' }));

  const batch = writeBatch(master);
  batch.update(doc(master, 'listings/class1'), { groupId: 'group1' });
  batch.update(doc(master, 'groups/group1'), {
    ...group,
    classIds: ['class1'],
    updatedAt: now(),
  });
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(db('learner'), 'groups/group1')));

  await assertFails(updateDoc(doc(master, 'groups/group1'), {
    ...group,
    classIds: ['otherClass'],
    updatedAt: now(),
  }));
  await assertSucceeds(deleteDoc(doc(master, 'groups/group1')));
  await assertFails(deleteDoc(doc(db('stranger'), 'groups/group1')));
});

test('branch admin manages only their branch and cannot promote a master', async () => {
  const owner = db('owner');
  const admin = emailDb('admin', 'admin@example.com');
  const master = emailDb('master', 'master@example.com');
  await assertSucceeds(setDoc(doc(owner, 'academies/a1'), { ownerId: 'owner', name: 'Academy' }));
  await assertSucceeds(setDoc(doc(owner, 'academies/a1/branches/b1'), { name: 'North' }));
  await assertSucceeds(setDoc(doc(owner, 'academies/a1/branches/b2'), { name: 'South' }));
  const adminInvite = { academyId: 'a1', branchId: 'b1', academyName: 'Academy', branchName: 'North', role: 'admin', status: 'invited', invitedBy: 'owner' };
  await assertSucceeds(setDoc(doc(owner, 'branchInvitesByEmail/admin@example.com/items/a1_b1'), adminInvite));
  await assertSucceeds(setDoc(doc(admin, 'academies/a1/branches/b1/members/admin'), { userId: 'admin', role: 'admin', name: 'Admin' }));
  await assertSucceeds(setDoc(doc(admin, 'academies/a1/branches/b1/classes/c1'), { name: 'Music' }));
  await assertFails(setDoc(doc(admin, 'academies/a1/branches/b2/classes/c2'), { name: 'Yoga' }));
  await assertFails(setDoc(doc(admin, 'branchInvitesByEmail/other@example.com/items/a1_b1'), { ...adminInvite, invitedBy: 'admin' }));
  const masterInvite = { ...adminInvite, role: 'master', invitedBy: 'admin' };
  await assertSucceeds(setDoc(doc(admin, 'branchInvitesByEmail/master@example.com/items/a1_b1'), masterInvite));
  await assertSucceeds(setDoc(doc(master, 'academies/a1/branches/b1/members/master'), { userId: 'master', role: 'master', name: 'Master' }));
  await assertFails(updateDoc(doc(admin, 'academies/a1/branches/b1/members/master'), { role: 'admin' }));
  await assertSucceeds(setDoc(doc(owner, 'academies/a1/branches/b2/classes/c2'), { name: 'Yoga' }));
});

test('academy locations are public and people records stay private', async () => {
  const owner = db('owner');
  const stranger = db('stranger');
  await assertSucceeds(setDoc(doc(owner, 'academies/near1'), {
    ownerId: 'owner',
    name: 'Raga Academy',
    city: 'Bangalore',
    lat: 12.93,
    lng: 77.62,
  }));
  await assertSucceeds(setDoc(doc(owner, 'academies/near1/branches/south'), {
    name: 'Jayanagar',
    city: 'Bangalore',
    lat: 12.93,
    lng: 77.58,
    classCount: 4,
  }));
  await assertSucceeds(getDoc(doc(stranger, 'academies/near1')));
  await assertSucceeds(getDocs(collection(stranger, 'academies')));
  await assertSucceeds(getDoc(doc(stranger, 'academies/near1/branches/south')));
  await assertFails(getDocs(collection(stranger, 'academies/near1/teachers')));
  await assertFails(getDocs(collection(stranger, 'academies/near1/branches/south/members')));
  await assertFails(updateDoc(doc(stranger, 'academies/near1'), { name: 'Taken' }));
});

test('teacher rows and check-ins stay with the owner and that teacher', async () => {
  const owner = db('owner');
  const teacher = db('teacher');
  const stranger = db('stranger');
  await assertSucceeds(setDoc(doc(owner, 'academies/a1'), { ownerId: 'owner', name: 'Academy' }));
  await assertSucceeds(setDoc(doc(owner, 'academies/a1/teachers/teacher'), {
    userId: 'teacher',
    name: 'Meera',
    status: 'active',
  }));
  const row = {
    mcId: 'MC-0001',
    name: 'Meera',
    salaryAmount: 15000,
    branchId: 'b1',
    branchName: 'Koramangala',
    phone: '9845011122',
    userId: 'teacher',
    hours: { sat: 3, sun: 3, mon: 2, tue: 2 },
  };
  await assertFails(setDoc(doc(owner, 'academies/a1/teacherRows/bad'), { ...row, mcId: 'MC-0009', hours: { sat: 0 } }));
  await assertSucceeds(setDoc(doc(owner, 'academies/a1/teacherRows/row1'), row));
  await assertFails(setDoc(doc(teacher, 'academies/a1/teacherRows/row2'), { ...row, mcId: 'MC-0002', userId: 'teacher' }));
  await assertFails(getDoc(doc(stranger, 'academies/a1/teacherRows/row1')));
  await assertSucceeds(getDoc(doc(teacher, 'academies/a1/teacherRows/row1')));
  await assertFails(updateDoc(doc(teacher, 'academies/a1/teacherRows/row1'), { salaryAmount: 1 }));
  await assertFails(updateDoc(doc(teacher, 'academies/a1/teacherRows/row1'), { hours: { sat: 8 } }));
  await assertSucceeds(updateDoc(doc(owner, 'academies/a1/teacherRows/row1'), { hours: { sat: 3, sun: 3 } }));

  const bucket = Math.floor(Date.now() / 120000);
  const checkin = {
    teacherUid: 'teacher',
    rowId: 'row1',
    name: 'Meera',
    branchId: 'b1',
    branchName: 'Koramangala',
    kind: 'in',
    at: new Date().toISOString(),
    month: '2026-12',
    address: 'Koramangala, Bengaluru',
    lat: 12.93,
    lng: 77.62,
    accuracy: 12,
  };
  await assertSucceeds(setDoc(doc(teacher, `academies/a1/checkins/teacher_${bucket}_in`), checkin));
  await assertFails(setDoc(doc(teacher, `academies/a1/checkins/teacher_${bucket}_in`), checkin));
  await assertFails(setDoc(doc(stranger, `academies/a1/checkins/stranger_${bucket}_in`), {
    ...checkin,
    teacherUid: 'stranger',
  }));
  await assertFails(getDoc(doc(stranger, `academies/a1/checkins/teacher_${bucket}_in`)));
  await assertSucceeds(getDoc(doc(owner, `academies/a1/checkins/teacher_${bucket}_in`)));
  await assertSucceeds(getDoc(doc(teacher, `academies/a1/checkins/teacher_${bucket}_in`)));
});

test('learner tables stay with the owning master', async () => {
  const owner = db('owner');
  const stranger = db('stranger');
  const teacher = db('teacher');
  await assertSucceeds(setDoc(doc(owner, 'academies/a1'), { ownerId: 'owner', name: 'Academy' }));
  await assertSucceeds(setDoc(doc(stranger, 'academies/other'), { ownerId: 'stranger', name: 'Other' }));
  const columns = [{ id: 'c1', name: 'Instrument', type: 'dropdown', options: ['Vocals', 'Guitar'] }];
  await assertFails(setDoc(doc(stranger, 'learnerTables/a1'), {
    ownerId: 'stranger', academyId: 'a1', columns,
  }));
  await assertFails(setDoc(doc(owner, 'learnerTables/other'), {
    ownerId: 'owner', academyId: 'other', columns: [],
  }));
  await assertFails(setDoc(doc(owner, 'learnerTables/a1'), {
    ownerId: 'owner',
    academyId: 'a1',
    columns: [{ id: 'c1', name: 'Bad', type: 'video', options: [] }],
  }));
  await assertSucceeds(setDoc(doc(owner, 'learnerTables/a1'), {
    ownerId: 'owner', academyId: 'a1', columns,
  }));
  await assertSucceeds(setDoc(doc(owner, 'learnerTables/owner'), {
    ownerId: 'owner', academyId: '', columns: [],
  }));
  const row = {
    mcId: 'LR-0001',
    name: 'Ananya',
    phone: '9845012345',
    email: 'ananya@example.com',
    feeAmount: 2500,
    feePeriod: 'month',
    className: 'Hindustani vocals',
    groupName: 'Weekend music',
    branchName: 'Jayanagar',
    joinedAt: '2026-06-12',
    feeStatus: 'paid',
    amountPaid: 2500,
    sourceKey: 'vocals:1',
    custom: [{ id: 'c1', value: 'Vocals' }],
  };
  await assertFails(setDoc(doc(owner, 'learnerTables/a1/rows/bad'), { ...row, mcId: 'MC-0001' }));
  await assertSucceeds(setDoc(doc(owner, 'learnerTables/a1/rows/LR-0001'), row));
  await assertFails(getDoc(doc(stranger, 'learnerTables/a1')));
  await assertFails(getDoc(doc(teacher, 'learnerTables/a1/rows/LR-0001')));
  await assertFails(getDocs(collection(stranger, 'learnerTables/a1/rows')));
  await assertSucceeds(getDoc(doc(owner, 'learnerTables/a1/rows/LR-0001')));
  await assertFails(updateDoc(doc(teacher, 'learnerTables/a1'), { columns: [] }));
  await assertFails(updateDoc(doc(owner, 'learnerTables/a1'), { ownerId: 'stranger' }));
  await assertSucceeds(deleteDoc(doc(owner, 'learnerTables/a1/rows/LR-0001')));
  await assertFails(getDoc(doc(stranger, 'learnerTables/owner')));
});

test('uploaded photos stay in their own documents', async () => {
  const owner = db('owner');
  const stranger = db('stranger');
  const guest = testEnv.unauthenticatedContext().firestore();
  const image = {
    data: 'a'.repeat(128),
    ownerUid: 'owner',
    createdAt: serverTimestamp(),
  };
  await assertFails(setDoc(doc(stranger, 'images/pic1'), image));
  await assertSucceeds(setDoc(doc(stranger, 'images/mine'), {
    ...image,
    ownerUid: 'stranger',
  }));
  await assertSucceeds(setDoc(doc(owner, 'images/pic1'), image));
  await assertSucceeds(getDoc(doc(stranger, 'images/pic1')));
  await assertFails(getDoc(doc(guest, 'images/pic1')));
  await assertFails(getDocs(collection(owner, 'images')));
  await assertFails(setDoc(doc(owner, 'images/huge'), {
    ...image,
    data: 'a'.repeat(210001),
  }));
  await assertFails(updateDoc(doc(owner, 'images/pic1'), { data: 'bbbb' }));
  await assertFails(deleteDoc(doc(stranger, 'images/pic1')));
  await assertSucceeds(deleteDoc(doc(owner, 'images/pic1')));
});
