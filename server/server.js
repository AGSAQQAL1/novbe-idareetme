const http = require('http');
const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const { WebSocketServer } = require('ws');
const { Firestore } = require('@google-cloud/firestore');
const {
  ADMIN_EMAIL,
  hashPassword,
  verifyPassword,
  DEFAULT_DEPARTMENTS,
  DEFAULT_AVATARS,
  ensureSeeded,
} = require('./seed');

const PORT = Number(process.env.PORT || 8080);
const DATABASE_ID = process.env.FIRESTORE_DATABASE_ID || 'novbe-db';
const SECRET = process.env.JWT_SECRET || crypto.randomBytes(32).toString('hex');

const db = new Firestore({ databaseId: DATABASE_ID });
const app = express();
app.use(cors());
app.use(express.json({ limit: '4mb' }));

// ---------- Signed Session Tokens (HMAC-SHA256) ----------
function signToken(payload) {
  const data = Buffer.from(JSON.stringify({
    ...payload,
    exp: Date.now() + 30 * 24 * 60 * 60 * 1000, // 30 days
  })).toString('base64url');
  const sig = crypto.createHmac('sha256', SECRET).update(data).digest('base64url');
  return `${data}.${sig}`;
}

function verifyToken(token) {
  if (!token || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 2) return null;
  const [data, sig] = parts;
  const expected = crypto.createHmac('sha256', SECRET).update(data).digest('base64url');
  const a = Buffer.from(sig);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const parsed = JSON.parse(Buffer.from(data, 'base64url').toString('utf8'));
    if (parsed.exp && Date.now() > parsed.exp) return null;
    return parsed;
  } catch {
    return null;
  }
}

function sanitizeUser(u) {
  if (!u) return null;
  const { passwordHash, ...safe } = u;
  const active = isUserOnline(u.id);
  return {
    ...safe,
    isOnline: active,
    lastSeen: u.lastSeen || null,
  };
}

function sanitizeRoom(r) {
  if (!r) return null;
  const { passwordHash, ...safe } = r;
  return { ...safe, hasPassword: Boolean(passwordHash) };
}

// ---------- Real-Time WebSocket Hub & Presence ----------
const server = http.createServer(app);
const wss = new WebSocketServer({ server, path: '/ws' });
const socketsByUser = new Map(); // userId -> Set<WebSocket>
const lastPingByUser = new Map(); // userId -> timestamp ms

function isUserOnline(userId) {
  const set = socketsByUser.get(userId);
  if (set && set.size > 0) return true;
  const lp = lastPingByUser.get(userId);
  return Boolean(lp && Date.now() - lp < 75000);
}

function broadcast(event) {
  const msg = JSON.stringify(event);
  for (const set of socketsByUser.values()) {
    for (const ws of set) {
      if (ws.readyState === 1) {
        try { ws.send(msg); } catch {}
      }
    }
  }
}

async function setPresence(userId, online) {
  const nowIso = new Date().toISOString();
  if (online) lastPingByUser.set(userId, Date.now());
  else lastPingByUser.delete(userId);

  try {
    await db.collection('users').doc(userId).set(
      { isOnline: online, lastSeen: nowIso },
      { merge: true }
    );
  } catch {}
  broadcast({ type: 'presence', userId, isOnline: online, lastSeen: nowIso });
}

wss.on('connection', async (ws, req) => {
  try {
    const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
    const token = url.searchParams.get('token');
    const claims = verifyToken(token);
    if (!claims?.uid) {
      ws.close(4001, 'Unauthorized');
      return;
    }
    const uid = claims.uid;
    ws.userId = uid;
    if (!socketsByUser.has(uid)) socketsByUser.set(uid, new Set());
    socketsByUser.get(uid).add(ws);
    await setPresence(uid, true);

    ws.on('message', (raw) => {
      try {
        const msg = JSON.parse(String(raw));
        if (msg.type === 'ping') {
          lastPingByUser.set(uid, Date.now());
          ws.send(JSON.stringify({ type: 'pong', ts: Date.now() }));
        } else if (msg.type === 'offline') {
          setPresence(uid, false);
        } else if (msg.type === 'online') {
          setPresence(uid, true);
        }
      } catch {}
    });

    ws.on('close', () => {
      const set = socketsByUser.get(uid);
      if (set) {
        set.delete(ws);
        if (set.size === 0) {
          socketsByUser.delete(uid);
          setPresence(uid, false);
        }
      }
    });
  } catch {
    try { ws.close(); } catch {}
  }
});

// Sweep stale HTTP-only presence heartbeats every 30s
setInterval(() => {
  const cutoff = Date.now() - 90000;
  for (const [uid, ts] of lastPingByUser.entries()) {
    const set = socketsByUser.get(uid);
    if ((!set || set.size === 0) && ts < cutoff) {
      setPresence(uid, false);
    }
  }
}, 30000).unref();

// ---------- Auth Middleware ----------
async function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
  const claims = verifyToken(token);
  if (!claims?.uid) {
    return res.status(401).json({ error: 'Sessiya bitib, yenidən daxil olun.' });
  }
  const snap = await db.collection('users').doc(claims.uid).get();
  if (!snap.exists) {
    return res.status(401).json({ error: 'İstifadəçi tapılmadı.' });
  }
  const user = snap.data();
  if (user.isBlocked) {
    return res.status(403).json({ error: 'Bu hesab Admin tərəfindən bloklanıb.' });
  }
  req.user = user;
  lastPingByUser.set(user.id, Date.now());
  next();
}

// ---------- Health ----------
app.get('/health', (_req, res) => {
  res.json({
    ok: true,
    service: 'novbe-central-server',
    database: DATABASE_ID,
    onlineSockets: socketsByUser.size,
  });
});

// ---------- Auth Routes ----------
app.post('/api/auth/register', async (req, res) => {
  try {
    const {
      firstName = '',
      lastName = '',
      email = '',
      password = '',
      specialty = 'Həkim',
      facility = 'Mərkəzi Klinika',
      department = '',
      phone = '',
      avatarId = 'av_doctor',
    } = req.body || {};

    const fn = String(firstName).trim();
    const ln = String(lastName).trim();
    const em = String(email).trim().toLowerCase();
    if (!fn || !ln) return res.status(400).json({ error: 'Ad və soyad daxil edin.' });
    if (String(password).length < 4) return res.status(400).json({ error: 'Parol ən azı 4 simvol olmalıdır.' });

    const usersSnap = await db.collection('users').get();
    const allUsers = usersSnap.docs.map((d) => d.data());
    if (em) {
      if (!em.includes('@') || !em.includes('.')) {
        return res.status(400).json({ error: 'Düzgün e-poçt ünvanı daxil edin.' });
      }
      if (allUsers.some((u) => (u.email || '').toLowerCase() === em)) {
        return res.status(409).json({ error: 'Bu e-poçt ünvanı artıq qeydiyyatdan keçib.' });
      }
    }

    let baseUser = fn.toLowerCase()
      .replaceAll('ə', 'e').replaceAll('ğ', 'g').replaceAll('ı', 'i')
      .replaceAll('ş', 's').replaceAll('ç', 'c').replaceAll('ö', 'o').replaceAll('ü', 'u')
      .replace(/[^a-z0-9]/g, '');
    if (!baseUser) baseUser = 'user';
    let uname = baseUser;
    let suffix = 1;
    while (allUsers.some((u) => (u.username || '').toLowerCase() === uname)) {
      uname = `${baseUser}${suffix++}`;
    }

    const nowIso = new Date().toISOString();
    const isAdmin = em === ADMIN_EMAIL.toLowerCase();
    const user = {
      id: `u_${crypto.randomBytes(6).toString('hex')}`,
      firstName: fn,
      lastName: ln,
      username: uname,
      email: em,
      emailVerified: false,
      phone: String(phone).trim(),
      specialty: String(specialty).trim() || 'Digər',
      facility: String(facility).trim(),
      department: String(department).trim(),
      avatarId,
      passwordHash: hashPassword(password),
      isBlocked: false,
      isAdmin,
      isSubAdmin: false,
      subAdminPermissions: {},
      messagePrivacy: 'everyone',
      blockedUserIds: [],
      isOnline: true,
      lastSeen: nowIso,
      createdAt: nowIso,
    };

    await db.collection('users').doc(user.id).set(user);
    const token = signToken({ uid: user.id });
    lastPingByUser.set(user.id, Date.now());
    broadcast({ type: 'sync', scope: 'users' });
    res.status(201).json({ token, user: sanitizeUser(user) });
  } catch (e) {
    console.error('register error', e);
    res.status(500).json({ error: 'Qeydiyyat zamanı server xətası.' });
  }
});

app.post('/api/auth/login', async (req, res) => {
  try {
    const key = String(req.body?.identifier || '').trim().toLowerCase();
    const password = String(req.body?.password || '');
    if (!key || !password) {
      return res.status(400).json({ error: 'İstifadəçi adı/e-poçt və parolu daxil edin.' });
    }
    const usersSnap = await db.collection('users').get();
    const matched = usersSnap.docs
      .map((d) => d.data())
      .find((u) =>
        (u.username || '').toLowerCase() === key ||
        (u.email || '').toLowerCase() === key ||
        `${u.firstName} ${u.lastName}`.trim().toLowerCase() === key
      );
    if (!matched) return res.status(404).json({ error: 'İstifadəçi tapılmadı.' });
    if (matched.isBlocked) return res.status(403).json({ error: 'Bu hesab Admin tərəfindən bloklanıb.' });
    if (!verifyPassword(password, matched.passwordHash)) {
      return res.status(401).json({ error: 'Parol yanlışdır.' });
    }

    const token = signToken({ uid: matched.id });
    await setPresence(matched.id, true);
    res.json({ token, user: sanitizeUser(matched) });
  } catch (e) {
    console.error('login error', e);
    res.status(500).json({ error: 'Giriş zamanı server xətası.' });
  }
});

app.post('/api/auth/logout', requireAuth, async (req, res) => {
  await setPresence(req.user.id, false);
  res.json({ ok: true });
});

app.post('/api/presence', requireAuth, async (req, res) => {
  const online = req.body?.online !== false;
  await setPresence(req.user.id, online);
  res.json({ ok: true, isOnline: online });
});

// ---------- Unified Central Bootstrap Snapshot ----------
async function fetchCollection(name) {
  const snap = await db.collection(name).get();
  return snap.docs.map((d) => d.data());
}

app.get('/api/bootstrap', requireAuth, async (req, res) => {
  try {
    const [
      metaSnap,
      users,
      rooms,
      announcements,
      availabilities,
      configs,
      assignments,
      absenceAlerts,
      invites,
      joinRequests,
      swaps,
      directMessages,
      notifications,
    ] = await Promise.all([
      db.collection('meta').doc('platform').get(),
      fetchCollection('users'),
      fetchCollection('rooms'),
      fetchCollection('announcements'),
      fetchCollection('availabilities'),
      fetchCollection('configs'),
      fetchCollection('assignments'),
      fetchCollection('absenceAlerts'),
      fetchCollection('invites'),
      fetchCollection('joinRequests'),
      fetchCollection('swaps'),
      fetchCollection('directMessages'),
      fetchCollection('notifications'),
    ]);

    const meta = metaSnap.exists
      ? metaSnap.data()
      : { departments: DEFAULT_DEPARTMENTS, avatarLibrary: DEFAULT_AVATARS, platformRules: '' };
    const me = req.user;
    const myDMs = directMessages.filter(
      (m) => m.fromUserId === me.id || m.toUserId === me.id
    );
    const myNotifs = notifications.filter(
      (n) => n.recipientId === me.id && n.type !== 'directMessage'
    );

    res.json({
      serverTime: new Date().toISOString(),
      departments: meta.departments || DEFAULT_DEPARTMENTS,
      avatarLibrary: meta.avatarLibrary || DEFAULT_AVATARS,
      platformRules: meta.platformRules || '',
      users: users.map(sanitizeUser),
      rooms: rooms.map(sanitizeRoom),
      announcements,
      availabilities,
      configs,
      assignments,
      absenceAlerts,
      invites,
      joinRequests,
      swaps,
      directMessages: myDMs,
      notifications: myNotifs,
    });
  } catch (e) {
    console.error('bootstrap error', e);
    res.status(500).json({ error: 'Məlumatların yüklənməsi alınmadı.' });
  }
});

// Helper to push a notification document
async function pushNotif(payload) {
  const id = `n_${crypto.randomBytes(6).toString('hex')}`;
  await db.collection('notifications').doc(id).set({
    id,
    isRead: false,
    createdAt: new Date().toISOString(),
    ...payload,
  });
}

function hasSubPerm(user, perm) {
  return Boolean(user.isAdmin || (user.isSubAdmin && user.subAdminPermissions?.[perm]));
}

// ---------- Profile & Privacy ----------
app.patch('/api/me', requireAuth, async (req, res) => {
  const allowed = ['firstName', 'lastName', 'phone', 'specialty', 'facility', 'department', 'avatarId', 'profileImageBase64', 'messagePrivacy', 'blockedUserIds'];
  const patch = {};
  for (const k of allowed) {
    if (req.body[k] !== undefined) patch[k] = req.body[k];
  }
  await db.collection('users').doc(req.user.id).set(patch, { merge: true });
  broadcast({ type: 'sync', scope: 'users' });
  const updated = (await db.collection('users').doc(req.user.id).get()).data();
  res.json({ user: sanitizeUser(updated) });
});

app.post('/api/me/change-password', requireAuth, async (req, res) => {
  const { oldPassword = '', newPassword = '' } = req.body || {};
  if (!verifyPassword(oldPassword, req.user.passwordHash)) {
    return res.status(400).json({ error: 'Mövcud parol yanlışdır.' });
  }
  if (String(newPassword).length < 4) {
    return res.status(400).json({ error: 'Yeni parol ən azı 4 simvol olmalıdır.' });
  }
  await db.collection('users').doc(req.user.id).update({ passwordHash: hashPassword(newPassword) });
  res.json({ ok: true });
});

app.post('/api/me/verify-email', requireAuth, async (req, res) => {
  const email = String(req.body?.email || '').trim().toLowerCase();
  if (!email.includes('@')) return res.status(400).json({ error: 'Düzgün Gmail ünvanı daxil edin.' });
  // Head Admin privilege stays immutable after registration
  await db.collection('users').doc(req.user.id).set({ email, emailVerified: true }, { merge: true });
  broadcast({ type: 'sync', scope: 'users' });
  res.json({ ok: true });
});

// ---------- Direct Messaging (Server-enforced 3-tier privacy & blocks) ----------
// NOTE: Direct messages do NOT push into the bell notification panel;
// they aggregate directly on the Home screen message icon badge.
app.post('/api/messages', requireAuth, async (req, res) => {
  try {
    const { toUserId, body } = req.body || {};
    const text = String(body || '').trim();
    if (!text) return res.status(400).json({ error: 'Mesaj boş ola bilməz.' });
    const me = req.user;
    const targetSnap = await db.collection('users').doc(String(toUserId || '')).get();
    if (!targetSnap.exists) return res.status(404).json({ error: 'İstifadəçi tapılmadı.' });
    const target = targetSnap.data();

    if ((me.blockedUserIds || []).includes(target.id)) {
      return res.status(403).json({ error: 'Siz bu istifadəçini bloklamısınız.' });
    }
    if ((target.blockedUserIds || []).includes(me.id) || target.isBlocked) {
      return res.status(403).json({ error: 'Bu istifadəçiyə mesaj göndərə bilməzsiniz.' });
    }
    if (target.messagePrivacy === 'nobody') {
      return res.status(403).json({ error: 'Bu istifadəçi hazırda heç kəsdən mesaj qəbul etmir.' });
    }
    if (target.messagePrivacy === 'sharedRoomsOnly') {
      const rooms = await fetchCollection('rooms');
      const shares = rooms.some(
        (r) => (r.memberIds || []).includes(me.id) && (r.memberIds || []).includes(target.id)
      );
      if (!shares) {
        return res.status(403).json({
          error: 'Bu istifadəçi yalnız birgə otaqlarda olduğu şəxslərdən mesaj qəbul edir.',
        });
      }
    }

    const msg = {
      id: `dm_${crypto.randomBytes(6).toString('hex')}`,
      fromUserId: me.id,
      toUserId: target.id,
      body: text,
      isRead: false,
      createdAt: new Date().toISOString(),
    };
    await db.collection('directMessages').doc(msg.id).set(msg);
    broadcast({ type: 'sync', scope: 'messages', users: [me.id, target.id] });
    res.status(201).json({ message: msg });
  } catch (e) {
    console.error('messages error', e);
    res.status(500).json({ error: 'Mesaj göndərilmədi.' });
  }
});

app.post('/api/messages/read', requireAuth, async (req, res) => {
  const otherId = String(req.body?.otherUserId || '');
  const snap = await db.collection('directMessages')
    .where('fromUserId', '==', otherId)
    .where('toUserId', '==', req.user.id)
    .where('isRead', '==', false)
    .get();
  const batch = db.batch();
  snap.docs.forEach((d) => batch.update(d.ref, { isRead: true }));
  await batch.commit();
  res.json({ ok: true });
});

// ---------- Rooms, Join, Invites, Requests ----------
app.post('/api/rooms', requireAuth, async (req, res) => {
  const r = req.body || {};
  const roomType = r.roomType || 'publicRoom';
  const effectivePost = roomType === 'inviteOnly' ? false : Boolean(r.postToAnnouncements);
  const room = {
    id: `r_${crypto.randomBytes(6).toString('hex')}`,
    name: String(r.name || '').trim(),
    shiftKind: r.shiftKind === 'night' ? 'night' : 'day',
    cityDistrict: String(r.cityDistrict || 'Bakı').trim(),
    hospitalName: String(r.hospitalName || 'Ümumi Müəssisə').trim(),
    category: String(r.category || 'Digər').trim(),
    rolePosition: String(r.rolePosition || 'Həkim').trim(),
    note: String(r.note || '').trim(),
    roomType,
    passwordHash: roomType === 'passwordRoom' && r.password ? hashPassword(r.password) : null,
    postToAnnouncements: effectivePost,
    iconKey: r.iconKey || 'medical',
    avatarId: r.avatarId || null,
    roomImageBase64: r.roomImageBase64 || null,
    colorValue: typeof r.colorValue === 'number' ? r.colorValue : 0xFF2F80ED,
    ownerId: req.user.id,
    memberIds: [req.user.id],
    moderatorIds: [],
    blockedUserIds: [],
    createdAt: new Date().toISOString(),
  };
  await db.collection('rooms').doc(room.id).set(room);
  if (effectivePost) {
    const annId = `ann_${crypto.randomBytes(6).toString('hex')}`;
    await db.collection('announcements').doc(annId).set({
      id: annId,
      roomId: room.id,
      authorId: req.user.id,
      title: `Yeni otaq yaradıldı: ${room.name}`,
      body: `${room.hospitalName} • ${room.category} (${room.rolePosition})`,
      isPinned: false,
      isMonthlySchedule: false,
      createdAt: new Date().toISOString(),
      comments: [],
    });
  }
  broadcast({ type: 'sync', scope: 'rooms' });
  res.status(201).json({ room: sanitizeRoom(room) });
});

app.post('/api/rooms/:id/leave', requireAuth, async (req, res) => {
  const ref = db.collection('rooms').doc(req.params.id);
  const snap = await ref.get();
  if (!snap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
  const room = snap.data();
  if (room.ownerId === req.user.id) {
    return res.status(400).json({ error: 'Otaq sahibi otaqdan çıxa bilməz. Otağı silə bilərsiniz.' });
  }
  await ref.update({
    memberIds: (room.memberIds || []).filter((id) => id !== req.user.id),
    moderatorIds: (room.moderatorIds || []).filter((id) => id !== req.user.id),
  });
  broadcast({ type: 'sync', scope: 'rooms' });
  res.json({ ok: true });
});

app.post('/api/rooms/:id/join', requireAuth, async (req, res) => {
  const ref = db.collection('rooms').doc(req.params.id);
  const snap = await ref.get();
  if (!snap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
  const room = snap.data();
  if ((room.memberIds || []).includes(req.user.id)) return res.json({ ok: true });
  if ((room.blockedUserIds || []).includes(req.user.id)) {
    return res.status(403).json({ error: 'Siz bu otağa girişdən bloklanmısınız.' });
  }
  if (room.roomType === 'inviteOnly') {
    return res.status(403).json({ error: 'Bu otaq tam gizlidir. Yalnız dəvətlə qoşula bilərsiniz.' });
  }
  if (room.roomType === 'passwordRoom') {
    if (!verifyPassword(String(req.body?.password || '').trim(), room.passwordHash)) {
      return res.status(401).json({ error: 'Otaq şifrəsi yanlışdır.' });
    }
  }
  await ref.update({ memberIds: [...room.memberIds, req.user.id] });
  await pushNotif({
    type: 'newAnnouncement',
    recipientId: room.ownerId,
    title: `${req.user.firstName} ${req.user.lastName} otağa qoşuldu`,
    body: `${room.name} otağında yeni iştirakçı.`,
    roomId: room.id,
  });
  broadcast({ type: 'sync', scope: 'rooms' });
  res.json({ ok: true });
});

app.post('/api/sync/batch', requireAuth, async (req, res) => {
  // Generic validated action endpoint for rich room/schedule/admin mutations
  try {
    const { action, payload = {} } = req.body || {};
    const me = req.user;

    switch (action) {
      case 'update_room': {
        const ref = db.collection('rooms').doc(payload.roomId);
        const snap = await ref.get();
        if (!snap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
        const room = snap.data();
        if (room.ownerId !== me.id && !hasSubPerm(me, 'manageRooms')) {
          return res.status(403).json({ error: 'İcazəniz yoxdur.' });
        }
        const patch = {};
        for (const k of ['name', 'hospitalName', 'cityDistrict', 'category', 'rolePosition', 'note', 'shiftKind', 'avatarId', 'roomImageBase64', 'colorValue', 'iconKey', 'roomType', 'memberIds', 'moderatorIds', 'blockedUserIds', 'postToAnnouncements']) {
          if (payload[k] !== undefined) patch[k] = payload[k];
        }
        if (payload.newPassword && payload.newPassword.trim()) {
          patch.passwordHash = hashPassword(payload.newPassword.trim());
        }
        if (payload.roomType && payload.roomType !== 'passwordRoom') {
          patch.passwordHash = null;
        }
        await ref.set(patch, { merge: true });
        break;
      }
      case 'delete_room': {
        const roomId = payload.roomId;
        const snap = await db.collection('rooms').doc(roomId).get();
        if (!snap.exists) break;
        const room = snap.data();
        if (room.ownerId !== me.id && !hasSubPerm(me, 'manageRooms')) {
          return res.status(403).json({ error: 'İcazəniz yoxdur.' });
        }
        await db.collection('rooms').doc(roomId).delete();
        break;
      }
      case 'accept_invite': {
        const { inviteId } = payload;
        const invRef = db.collection('invites').doc(String(inviteId));
        const invSnap = await invRef.get();
        if (!invSnap.exists) return res.status(404).json({ error: 'Dəvət tapılmadı.' });
        const inv = invSnap.data();
        if (inv.toUserId !== me.id) return res.status(403).json({ error: 'İcazəniz yoxdur.' });
        await invRef.set({ status: 'accepted' }, { merge: true });
        const rRef = db.collection('rooms').doc(inv.roomId);
        const rSnap = await rRef.get();
        if (rSnap.exists) {
          const room = rSnap.data();
          const members = new Set(room.memberIds || []);
          members.add(me.id);
          const blocked = (room.blockedUserIds || []).filter((id) => id !== me.id);
          await rRef.update({ memberIds: Array.from(members), blockedUserIds: blocked });
        }
        break;
      }
      case 'set_doc': {
        const { collection, id, data } = payload;
        const allowed = ['announcements', 'availabilities', 'configs', 'assignments', 'absenceAlerts', 'invites', 'joinRequests', 'swaps', 'notifications'];
        if (!allowed.includes(collection) || !id) {
          return res.status(400).json({ error: 'Yanlış əməliyyat.' });
        }
        await db.collection(collection).doc(String(id)).set(data, { merge: true });
        break;
      }
      case 'delete_doc': {
        const { collection, id } = payload;
        const allowed = ['announcements', 'assignments', 'configs'];
        if (!allowed.includes(collection) || !id) {
          return res.status(400).json({ error: 'Yanlış əməliyyat.' });
        }
        await db.collection(collection).doc(String(id)).delete();
        break;
      }
      case 'replace_room_month_assignments': {
        const { roomId, year, month, assignments } = payload;
        const existing = await db.collection('assignments')
          .where('roomId', '==', roomId)
          .where('year', '==', Number(year))
          .where('month', '==', Number(month))
          .get();
        const batch = db.batch();
        existing.docs.forEach((d) => batch.delete(d.ref));
        for (const a of (assignments || [])) {
          batch.set(db.collection('assignments').doc(a.id), a);
        }
        await batch.commit();
        break;
      }
      case 'mark_all_notifs_read': {
        const snap = await db.collection('notifications').where('recipientId', '==', me.id).get();
        const batch = db.batch();
        snap.docs.forEach((d) => batch.update(d.ref, { isRead: true }));
        await batch.commit();
        break;
      }
      case 'admin_update_meta': {
        if (!me.isAdmin && !hasSubPerm(me, 'manageDepartments') && !hasSubPerm(me, 'manageAvatars')) {
          return res.status(403).json({ error: 'İcazəniz yoxdur.' });
        }
        const patch = {};
        if (me.isAdmin && payload.platformRules !== undefined) patch.platformRules = payload.platformRules;
        if ((me.isAdmin || hasSubPerm(me, 'manageDepartments')) && payload.departments) patch.departments = payload.departments;
        if ((me.isAdmin || hasSubPerm(me, 'manageAvatars')) && payload.avatarLibrary) patch.avatarLibrary = payload.avatarLibrary;
        await db.collection('meta').doc('platform').set(patch, { merge: true });
        break;
      }
      case 'admin_update_user': {
        const { userId, isBlocked, isSubAdmin, subAdminPermissions } = payload;
        const targetRef = db.collection('users').doc(String(userId));
        const targetSnap = await targetRef.get();
        if (!targetSnap.exists || targetSnap.data().isAdmin) {
          return res.status(403).json({ error: 'Bu hesabı dəyişmək olmaz.' });
        }
        const patch = {};
        if (isBlocked !== undefined && hasSubPerm(me, 'blockUsers')) patch.isBlocked = Boolean(isBlocked);
        if (isSubAdmin !== undefined && me.isAdmin) patch.isSubAdmin = Boolean(isSubAdmin);
        if (subAdminPermissions !== undefined && me.isAdmin) patch.subAdminPermissions = subAdminPermissions;
        await targetRef.set(patch, { merge: true });
        break;
      }
      default:
        return res.status(400).json({ error: `Naməlum əməliyyat: ${action}` });
    }

    broadcast({ type: 'sync', scope: action });
    res.json({ ok: true });
  } catch (e) {
    console.error('sync action error', e);
    res.status(500).json({ error: 'Server sinxronizasiya xətası.' });
  }
});

// Start server after verifying Firestore seed
server.listen(PORT, '0.0.0.0', async () => {
  console.log(`Növbə central server listening on port ${PORT} (db: ${DATABASE_ID})`);
  try {
    await ensureSeeded(db);
  } catch (e) {
    console.error('Seed check error (will continue):', e.message);
  }
});
