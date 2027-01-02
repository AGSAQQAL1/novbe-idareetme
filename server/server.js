const http = require('http');
const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const nodemailer = require('nodemailer');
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
const DEFAULT_ROLES = ['Həkim', 'Tibb bacısı', 'Porter', 'Sanitar', 'Digər'];
const DEFAULT_ROOM_TABS = [
  { key: 'announcements', title: 'Otaq Elanları', order: 0 },
  { key: 'schedule', title: 'Cədvəl', order: 1 },
  { key: 'info_shifts', title: 'Məlumat və Növbələr', order: 2 },
  { key: 'members', title: 'İştirakçılar', order: 3 },
  { key: 'special', title: 'Xüsusi bölmə', order: 4 },
];

const db = new Firestore({ databaseId: DATABASE_ID });
const app = express();
app.use(cors());
app.use(express.json({ limit: '4mb' }));

async function logAudit(actor, action, targetType, targetId, details = '') {
  try {
    const id = `aud_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`;
    await db.collection('auditLogs').doc(id).set({
      id,
      actorId: actor?.id || 'system',
      actorName: actor ? `${actor.firstName || ''} ${actor.lastName || ''}`.trim() || actor.username || 'İstifadəçi' : 'Sistem',
      action,
      targetType,
      targetId: String(targetId || ''),
      details: String(details || ''),
      createdAt: new Date().toISOString(),
    });
  } catch (e) {
    console.error('auditLog write failed', e?.message);
  }
}

function getMailTransport() {
  const user = process.env.SMTP_USER;
  const pass = process.env.SMTP_PASS;
  if (!user || !pass) return null;
  if (process.env.SMTP_HOST) {
    return nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port: Number(process.env.SMTP_PORT || 587),
      secure: process.env.SMTP_SECURE === 'true',
      auth: { user, pass },
    });
  }
  return nodemailer.createTransport({
    service: 'gmail',
    auth: { user, pass },
  });
}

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
      specialty = '',
      facility = '',
      department = '',
      phone = '',
      avatarId = 'av_doctor',
    } = req.body || {};

    const fn = String(firstName).trim();
    const ln = String(lastName).trim();
    const em = String(email).trim().toLowerCase();
    const sp = String(specialty).trim();
    if (!fn || !ln) return res.status(400).json({ error: 'Ad və soyad daxil edin.' });
    if (!sp) return res.status(400).json({ error: 'Vəzifə (ixtisas) seçilməsi məcburidir.' });
    if (!em || !em.includes('@') || !em.includes('.')) {
      return res.status(400).json({ error: 'Qeydiyyat üçün düzgün Gmail ünvanı daxil edilməsi məcburidir.' });
    }
    if (String(password).length < 4) return res.status(400).json({ error: 'Parol ən azı 4 simvol olmalıdır.' });

    const usersSnap = await db.collection('users').get();
    const allUsers = usersSnap.docs.map((d) => d.data());
    if (allUsers.some((u) => (u.email || '').toLowerCase() === em)) {
      return res.status(409).json({ error: 'Bu Gmail ünvanı artıq qeydiyyatdan keçib.' });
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
      hideEmail: false,
      phone: String(phone).trim(),
      specialty: String(specialty).trim(),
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
      shiftReminders,
      auditLogs,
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
      fetchCollection('shiftReminders'),
      req.user.isAdmin ? fetchCollection('auditLogs') : Promise.resolve([]),
    ]);

    const meta = metaSnap.exists
      ? metaSnap.data()
      : { departments: DEFAULT_DEPARTMENTS, avatarLibrary: DEFAULT_AVATARS, platformRules: '' };
    const me = req.user;
    const isAdminViewer = Boolean(me.isAdmin || me.isSubAdmin);
    const maskedUsers = users.map((u) => {
      const safe = sanitizeUser(u);
      if (!isAdminViewer && safe.hideEmail && safe.id !== me.id) {
        safe.email = '';
      }
      return safe;
    });
    const myDMs = directMessages.filter(
      (m) => m.fromUserId === me.id || m.toUserId === me.id
    );
    const myNotifs = notifications.filter(
      (n) => n.recipientId === me.id && n.type !== 'directMessage'
    );
    const sortedAudit = [...auditLogs]
      .sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')))
      .slice(0, 200);

    res.json({
      serverTime: new Date().toISOString(),
      departments: meta.departments || DEFAULT_DEPARTMENTS,
      roles: meta.roles || DEFAULT_ROLES,
      avatarLibrary: meta.avatarLibrary || DEFAULT_AVATARS,
      platformRules: meta.platformRules || '',
      roomTabsConfig: meta.roomTabsConfig || DEFAULT_ROOM_TABS,
      uiTextOverrides: meta.uiTextOverrides || {},
      users: maskedUsers,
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
      shiftReminders,
      auditLogs: req.user.isAdmin ? sortedAudit : [],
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
  const allowed = [
    'firstName', 'lastName', 'phone', 'specialty', 'facility', 'department',
    'avatarId', 'profileImageBase64', 'messagePrivacy', 'blockedUserIds',
    'roomColorOverrides', 'personalShiftAlarms', 'personalAlarms',
    'personalAlarmsEnabled', 'hideEmail',
  ];
  const patch = {};
  for (const k of allowed) {
    if (req.body[k] !== undefined) patch[k] = req.body[k];
  }
  if (patch.specialty !== undefined && !String(patch.specialty).trim()) {
    return res.status(400).json({ error: 'Vəzifə sahəsi boş ola bilməz.' });
  }
  await db.collection('users').doc(req.user.id).set(patch, { merge: true });
  broadcast({ type: 'sync', scope: 'users' });
  const updated = (await db.collection('users').doc(req.user.id).get()).data();
  res.json({ user: sanitizeUser(updated) });
});

app.delete('/api/notifications', requireAuth, async (req, res) => {
  try {
    const snap = await db.collection('notifications')
      .where('recipientId', '==', req.user.id)
      .get();
    const batch = db.batch();
    snap.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
    broadcast({ type: 'sync', scope: 'notifications' });
    res.json({ ok: true, deleted: snap.size });
  } catch (e) {
    console.error('delete all notifications error', e);
    res.status(500).json({ error: 'Bildirişlər silinmədi.' });
  }
});

app.delete('/api/notifications/:id', requireAuth, async (req, res) => {
  try {
    const ref = db.collection('notifications').doc(req.params.id);
    const snap = await ref.get();
    if (!snap.exists) return res.json({ ok: true });
    if (snap.data().recipientId !== req.user.id && !req.user.isAdmin) {
      return res.status(403).json({ error: 'İcazəniz yoxdur.' });
    }
    await ref.delete();
    broadcast({ type: 'sync', scope: 'notifications' });
    res.json({ ok: true });
  } catch (e) {
    console.error('delete notification error', e);
    res.status(500).json({ error: 'Bildiriş silinmədi.' });
  }
});

app.delete('/api/admin/users/:id', requireAuth, async (req, res) => {
  try {
    if (!req.user.isAdmin) {
      return res.status(403).json({ error: 'Yalnız Baş Admin istifadəçini silə bilər.' });
    }
    const targetId = req.params.id;
    const ref = db.collection('users').doc(targetId);
    const snap = await ref.get();
    if (!snap.exists) return res.status(404).json({ error: 'İstifadəçi tapılmadı.' });
    if (snap.data().isAdmin) {
      return res.status(403).json({ error: 'Baş Admin hesabı silinə bilməz.' });
    }
    await ref.delete();
    // Clean user out of all rooms
    const roomsSnap = await db.collection('rooms').get();
    const batch = db.batch();
    for (const d of roomsSnap.docs) {
      const r = d.data();
      const hasAny = (r.memberIds || []).includes(targetId) ||
        (r.moderatorIds || []).includes(targetId) ||
        (r.blockedUserIds || []).includes(targetId);
      if (hasAny) {
        batch.update(d.ref, {
          memberIds: (r.memberIds || []).filter((id) => id !== targetId),
          moderatorIds: (r.moderatorIds || []).filter((id) => id !== targetId),
          blockedUserIds: (r.blockedUserIds || []).filter((id) => id !== targetId),
        });
      }
    }
    await batch.commit();
    broadcast({ type: 'sync', scope: 'users' });
    res.json({ ok: true });
  } catch (e) {
    console.error('admin delete user error', e);
    res.status(500).json({ error: 'İstifadəçi silinmədi.' });
  }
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

// Real hashed 6-digit Gmail OTP Verification (10-min expiry, 5-attempt cap)
app.post('/api/me/email-otp/send', requireAuth, async (req, res) => {
  try {
    const email = String(req.body?.email || req.user.email || '').trim().toLowerCase();
    if (!email || !email.includes('@') || !email.includes('.')) {
      return res.status(400).json({ error: 'Düzgün Gmail ünvanı daxil edin.' });
    }
    const otp = String(crypto.randomInt(100000, 999999));
    const otpHash = crypto.createHash('sha256').update(`${req.user.id}:${email}:${otp}`).digest('hex');
    const expiresAt = Date.now() + 10 * 60 * 1000;
    await db.collection('emailOtps').doc(req.user.id).set({
      userId: req.user.id,
      email,
      otpHash,
      attempts: 0,
      expiresAt,
      createdAt: new Date().toISOString(),
    });

    const transporter = getMailTransport();
    if (transporter) {
      await transporter.sendMail({
        from: process.env.SMTP_FROM || process.env.SMTP_USER,
        to: email,
        subject: 'Növbə İdarəetmə — Gmail Təsdiq Kodu',
        text: `Salam! Gmail ünvanınızı doğrulamaq üçün təsdiq kodunuz: ${otp}\nBu kod 10 dəqiqə ərzində etibarlıdır.`,
        html: `<div style="font-family:Arial,sans-serif;padding:20px;max-width:440px;margin:auto;border:1px solid #e5e7eb;border-radius:12px;">
          <h2 style="color:#0284c7;margin-top:0;">Növbə İdarəetmə</h2>
          <p>Gmail ünvanınızı doğrulamaq üçün aşağıdakı 6 rəqəmli kodu tətbiqə daxil edin:</p>
          <div style="font-size:30px;font-weight:800;letter-spacing:6px;text-align:center;padding:14px;background:#f0f9ff;border-radius:10px;color:#0369a1;">${otp}</div>
          <p style="font-size:12px;color:#6b7280;margin-top:16px;">Bu kod 10 dəqiqə ərzində etibarlıdır.</p>
        </div>`,
      });
      return res.json({ ok: true, sent: true, email });
    }
    return res.json({
      ok: true,
      sent: false,
      smtpMissing: true,
      email,
      message: 'Real e-poçt göndərişi üçün serverdə SMTP_USER və SMTP_PASS ayarlanmalıdır.',
    });
  } catch (e) {
    console.error('email-otp send error', e);
    res.status(500).json({ error: 'Təsdiq kodu göndərilmədi.' });
  }
});

app.post('/api/me/email-otp/verify', requireAuth, async (req, res) => {
  try {
    const code = String(req.body?.code || '').trim();
    const email = String(req.body?.email || '').trim().toLowerCase();
    const ref = db.collection('emailOtps').doc(req.user.id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(400).json({ error: 'Aktiv təsdiq kodu tapılmadı. Yenidən kod istəyin.' });
    }
    const rec = snap.data();
    if (Date.now() > Number(rec.expiresAt || 0)) {
      await ref.delete();
      return res.status(400).json({ error: 'Kodun vaxtı bitib. Yenidən kod istəyin.' });
    }
    if ((rec.attempts || 0) >= 5) {
      await ref.delete();
      return res.status(429).json({ error: 'Çox sayda səhv cəhd edildi. Yenidən kod istəyin.' });
    }
    const checkEmail = email || rec.email;
    const expectedHash = crypto.createHash('sha256').update(`${req.user.id}:${checkEmail}:${code}`).digest('hex');
    if (expectedHash !== rec.otpHash) {
      await ref.update({ attempts: (rec.attempts || 0) + 1 });
      return res.status(400).json({ error: 'Təsdiq kodu yanlışdır.' });
    }
    await ref.delete();
    await db.collection('users').doc(req.user.id).set({ email: checkEmail, emailVerified: true }, { merge: true });
    await logAudit(req.user, 'verify_email', 'user', req.user.id, `Gmail doğrulandı: ${checkEmail}`);
    broadcast({ type: 'sync', scope: 'users' });
    res.json({ ok: true, email: checkEmail });
  } catch (e) {
    console.error('email-otp verify error', e);
    res.status(500).json({ error: 'Doğrulama alınmadı.' });
  }
});

app.post('/api/me/verify-email', requireAuth, async (req, res) => {
  return res.status(400).json({ error: 'Zəhmət olmasa 6 rəqəmli OTP doğrulama axınından istifadə edin.' });
});

// ---------- Direct Messaging (Server-enforced 3-tier privacy, blocks, quotes & WhatsApp status ticks) ----------
// NOTE: Direct messages do NOT push into the bell notification panel;
// they aggregate directly on the Home screen message icon badge.
app.post('/api/messages', requireAuth, async (req, res) => {
  try {
    const { toUserId, body, replyToId, replyToAuthorName, replyToPreview } = req.body || {};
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

    const nowIso = new Date().toISOString();
    const targetSockets = socketsByUser.get(target.id);
    const isTargetConnected = Boolean(targetSockets && targetSockets.size > 0);
    const msg = {
      id: `dm_${crypto.randomBytes(6).toString('hex')}`,
      fromUserId: me.id,
      toUserId: target.id,
      body: text,
      isRead: false,
      deliveredAt: isTargetConnected ? nowIso : null,
      readAt: null,
      replyToId: replyToId ? String(replyToId) : null,
      replyToAuthorName: replyToAuthorName ? String(replyToAuthorName) : null,
      replyToPreview: replyToPreview ? String(replyToPreview).slice(0, 120) : null,
      createdAt: nowIso,
    };
    await db.collection('directMessages').doc(msg.id).set(msg);
    broadcast({ type: 'sync', scope: 'messages', users: [me.id, target.id] });
    res.status(201).json({ message: msg });
  } catch (e) {
    console.error('messages error', e);
    res.status(500).json({ error: 'Mesaj göndərilmədi.' });
  }
});

app.post('/api/messages/delivered', requireAuth, async (req, res) => {
  try {
    const snap = await db.collection('directMessages')
      .where('toUserId', '==', req.user.id)
      .get();
    const nowIso = new Date().toISOString();
    const batch = db.batch();
    let count = 0;
    const senders = new Set();
    for (const d of snap.docs) {
      const data = d.data();
      if (!data.deliveredAt) {
        batch.update(d.ref, { deliveredAt: nowIso });
        senders.add(data.fromUserId);
        count++;
      }
    }
    if (count > 0) {
      await batch.commit();
      broadcast({ type: 'sync', scope: 'messages', users: [req.user.id, ...senders] });
    }
    res.json({ ok: true, count });
  } catch (e) {
    console.error('delivered error', e);
    res.status(500).json({ error: 'Çatdırılma statusu yenilənmədi.' });
  }
});

app.post('/api/messages/read', requireAuth, async (req, res) => {
  const otherId = String(req.body?.otherUserId || '');
  const snap = await db.collection('directMessages')
    .where('fromUserId', '==', otherId)
    .where('toUserId', '==', req.user.id)
    .where('isRead', '==', false)
    .get();
  if (!snap.empty) {
    const nowIso = new Date().toISOString();
    const batch = db.batch();
    snap.docs.forEach((d) => {
      const data = d.data();
      batch.update(d.ref, {
        isRead: true,
        readAt: nowIso,
        deliveredAt: data.deliveredAt || nowIso,
      });
    });
    await batch.commit();
    broadcast({ type: 'sync', scope: 'messages', users: [otherId, req.user.id] });
  }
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
    reminderEnabled: Boolean(r.reminderEnabled),
    reminderHoursBefore: typeof r.reminderHoursBefore === 'number' ? r.reminderHoursBefore : 2,
    reminderExactAt: r.reminderExactAt || null,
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
        for (const k of ['name', 'hospitalName', 'cityDistrict', 'category', 'rolePosition', 'note', 'shiftKind', 'avatarId', 'roomImageBase64', 'colorValue', 'iconKey', 'roomType', 'memberIds', 'moderatorIds', 'blockedUserIds', 'postToAnnouncements', 'reminderEnabled', 'reminderHoursBefore', 'reminderExactAt', 'reminderRules', 'shiftHoursConfig']) {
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
        const allowed = ['announcements', 'availabilities', 'configs', 'assignments', 'absenceAlerts', 'invites', 'joinRequests', 'swaps', 'notifications', 'shiftReminders'];
        if (!allowed.includes(collection) || !id) {
          return res.status(400).json({ error: 'Yanlış əməliyyat.' });
        }
        if (collection === 'announcements') {
          const ref = db.collection('announcements').doc(String(id));
          const existingSnap = await ref.get();
          if (existingSnap.exists) {
            const ex = existingSnap.data() || {};
            const isAuthorOrAdmin = ex.authorId === me.id || hasSubPerm(me, 'manageAnnouncements');
            const contentChanged =
              (data.title !== undefined && data.title !== ex.title) ||
              (data.body !== undefined && data.body !== ex.body) ||
              (data.durationDays !== undefined && data.durationDays !== ex.durationDays) ||
              (data.isPermanent !== undefined && data.isPermanent !== ex.isPermanent) ||
              (data.audienceMode !== undefined && data.audienceMode !== ex.audienceMode);
            if (contentChanged && !isAuthorOrAdmin) {
              return res.status(403).json({
                error: 'Elanı yalnız onu paylaşan istifadəçi və ya admin redaktə edə bilər.',
              });
            }
          }
        }
        if (collection === 'availabilities' || collection === 'configs') {
          await db.collection(collection).doc(String(id)).set(data);
        } else {
          await db.collection(collection).doc(String(id)).set(data, { merge: true });
        }
        break;
      }
      case 'delete_doc': {
        const { collection, id } = payload;
        const allowed = ['announcements', 'assignments', 'configs'];
        if (!allowed.includes(collection) || !id) {
          return res.status(400).json({ error: 'Yanlış əməliyyat.' });
        }
        if (collection === 'announcements') {
          const ref = db.collection('announcements').doc(String(id));
          const existingSnap = await ref.get();
          if (existingSnap.exists) {
            const ex = existingSnap.data() || {};
            const isAuthorOrAdmin = ex.authorId === me.id || hasSubPerm(me, 'manageAnnouncements');
            if (!isAuthorOrAdmin) {
              return res.status(403).json({
                error: 'Elanı yalnız onu paylaşan istifadəçi və ya admin silə bilər.',
              });
            }
          }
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
        const changed = [];
        if (me.isAdmin && payload.platformRules !== undefined) {
          patch.platformRules = payload.platformRules;
          changed.push('qaydalar');
        }
        if (me.isAdmin && Array.isArray(payload.roles)) {
          patch.roles = payload.roles;
          changed.push('vəzifələr');
        }
        if (me.isAdmin && Array.isArray(payload.roomTabsConfig)) {
          patch.roomTabsConfig = payload.roomTabsConfig;
          changed.push('otaq tabları');
        }
        if (me.isAdmin && payload.uiTextOverrides && typeof payload.uiTextOverrides === 'object') {
          patch.uiTextOverrides = payload.uiTextOverrides;
          changed.push('mətn və etiketlər');
        }
        if ((me.isAdmin || hasSubPerm(me, 'manageDepartments')) && payload.departments) {
          patch.departments = payload.departments;
          changed.push('şöbələr');
        }
        if ((me.isAdmin || hasSubPerm(me, 'manageAvatars')) && payload.avatarLibrary) {
          patch.avatarLibrary = payload.avatarLibrary;
          changed.push('avatar kitabxanası');
        }
        await db.collection('meta').doc('platform').set(patch, { merge: true });
        if (changed.length > 0) {
          await logAudit(me, 'update_platform_meta', 'meta', 'platform', `Yeniləndi: ${changed.join(', ')}`);
        }
        break;
      }
      case 'admin_update_user': {
        const { userId, isBlocked, isSubAdmin, subAdminPermissions } = payload;
        const targetRef = db.collection('users').doc(String(userId));
        const targetSnap = await targetRef.get();
        if (!targetSnap.exists || targetSnap.data().isAdmin) {
          return res.status(403).json({ error: 'Bu hesabı dəyişmək olmaz.' });
        }
        const tData = targetSnap.data();
        const patch = {};
        if (isBlocked !== undefined && hasSubPerm(me, 'blockUsers')) patch.isBlocked = Boolean(isBlocked);
        if (isSubAdmin !== undefined && me.isAdmin) patch.isSubAdmin = Boolean(isSubAdmin);
        if (subAdminPermissions !== undefined && me.isAdmin) patch.subAdminPermissions = subAdminPermissions;
        await targetRef.set(patch, { merge: true });
        if (Object.keys(patch).length > 0) {
          await logAudit(
            me,
            'update_user',
            'user',
            userId,
            `${tData.firstName || ''} ${tData.lastName || ''}: ${JSON.stringify(patch)}`
          );
        }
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

// ---------- Shift Reminders & Atomic Replacement Flow (v5) ----------
function formatDateAz(year, month, day) {
  return `${String(day).padStart(2, '0')}.${String(month).padStart(2, '0')}.${year}`;
}

function shiftStartDateTime(a) {
  const parts = String(a.startTime || '09:00').split(':');
  const hh = parseInt(parts[0], 10) || 9;
  const mm = parseInt(parts[1], 10) || 0;
  return new Date(a.year, a.month - 1, a.day, hh, mm, 0);
}

async function createAndSendShiftReminder(room, assignment, scheduledAtIso) {
  const recId = `sr_${assignment.id}`;
  const ref = db.collection('shiftReminders').doc(recId);
  const existing = await ref.get();
  if (existing.exists) return null; // avoid duplicate scheduled reminders for same shift

  const dateStr = formatDateAz(assignment.year, assignment.month, assignment.day);
  const shiftLabel = `${assignment.shiftKind === 'night' ? 'Gecə' : 'Gündüz'} (${assignment.startTime || '09:00'} - ${assignment.endTime || '18:00'})`;
  const rec = {
    id: recId,
    roomId: room.id,
    assignmentId: assignment.id,
    year: assignment.year,
    month: assignment.month,
    day: assignment.day,
    shiftLabel,
    originalUserId: assignment.userId,
    kind: 'reminder',
    status: 'pending',
    sharedWithOthers: false,
    acceptedByUserId: null,
    responses: {},
    responseTimes: {},
    scheduledAt: scheduledAtIso || new Date().toISOString(),
    createdAt: new Date().toISOString(),
  };
  await ref.set(rec);
  await pushNotif({
    type: 'shiftReminder',
    recipientId: assignment.userId,
    title: `Növbə xatırlatması: ${room.name}`,
    body: `${dateStr} • ${shiftLabel} növbəniz yaxınlaşır. Gələ biləcəksinizmi?`,
    roomId: room.id,
    relatedId: rec.id,
  });
  return rec;
}

app.post('/api/rooms/:id/reminder-settings', requireAuth, async (req, res) => {
  try {
    const ref = db.collection('rooms').doc(req.params.id);
    const snap = await ref.get();
    if (!snap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
    const room = snap.data();
    const isAllowed = room.ownerId === req.user.id || (room.moderatorIds || []).includes(req.user.id) || req.user.isAdmin;
    if (!isAllowed) return res.status(403).json({ error: 'Yalnız otaq sahibi xatırlatma vaxtını təyin edə bilər.' });

    const { reminderEnabled, reminderHoursBefore, reminderExactAt, sendNowAssignmentId } = req.body || {};
    const patch = {
      reminderEnabled: Boolean(reminderEnabled),
      reminderHoursBefore: Math.max(0, Number(reminderHoursBefore ?? 2)),
      reminderExactAt: reminderExactAt || null,
    };
    await ref.set(patch, { merge: true });

    let created = 0;
    if (sendNowAssignmentId) {
      const aSnap = await db.collection('assignments').doc(String(sendNowAssignmentId)).get();
      if (aSnap.exists && aSnap.data().userId) {
        await createAndSendShiftReminder({ ...room, ...patch }, aSnap.data(), new Date().toISOString());
        created++;
      }
    }
    broadcast({ type: 'sync', scope: 'reminders' });
    res.json({ ok: true, created, settings: patch });
  } catch (e) {
    console.error('reminder settings error', e);
    res.status(500).json({ error: 'Xatırlatma ayarları saxlanılmadı.' });
  }
});

app.post('/api/rooms/:id/send-reminders-now', requireAuth, async (req, res) => {
  try {
    const rSnap = await db.collection('rooms').doc(req.params.id).get();
    if (!rSnap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
    const room = rSnap.data();
    const isAllowed = room.ownerId === req.user.id || (room.moderatorIds || []).includes(req.user.id) || req.user.isAdmin;
    if (!isAllowed) return res.status(403).json({ error: 'İcazəniz yoxdur.' });

    const aSnap = await db.collection('assignments').where('roomId', '==', room.id).get();
    const now = new Date();
    let count = 0;
    for (const d of aSnap.docs) {
      const a = d.data();
      if (!a.userId || !a.isPublished) continue;
      const dt = shiftStartDateTime(a);
      if (dt >= new Date(now.getTime() - 6 * 3600 * 1000)) {
        const recId = `sr_${a.id}`;
        const dateStr = formatDateAz(a.year, a.month, a.day);
        const shiftLabel = `${a.shiftKind === 'night' ? 'Gecə' : 'Gündüz'} (${a.startTime || '09:00'} - ${a.endTime || '18:00'})`;
        const recRef = db.collection('shiftReminders').doc(recId);
        const recSnap = await recRef.get();
        if (!recSnap.exists) {
          await recRef.set({
            id: recId,
            roomId: room.id,
            assignmentId: a.id,
            year: a.year,
            month: a.month,
            day: a.day,
            shiftLabel,
            originalUserId: a.userId,
            kind: 'reminder',
            status: 'pending',
            sharedWithOthers: false,
            acceptedByUserId: null,
            responses: {},
            responseTimes: {},
            scheduledAt: now.toISOString(),
            createdAt: now.toISOString(),
          });
        }
        await pushNotif({
          type: 'shiftReminder',
          recipientId: a.userId,
          title: `Növbə xatırlatması: ${room.name}`,
          body: `${dateStr} • ${shiftLabel} növbəniz üçün cavab verin: gələ biləcəksinizmi?`,
          roomId: room.id,
          relatedId: recId,
        });
        count++;
      }
    }
    broadcast({ type: 'sync', scope: 'reminders' });
    res.json({ ok: true, count });
  } catch (e) {
    console.error('send-reminders-now error', e);
    res.status(500).json({ error: 'Xatırlatma göndərilmədi.' });
  }
});

// Member responds "coming" or "cant_come" to either a scheduled reminder OR a shared replacement offer
app.post('/api/reminders/:id/respond', requireAuth, async (req, res) => {
  try {
    const response = req.body?.response === 'coming' ? 'coming' : 'cant_come';
    const me = req.user;
    const recRef = db.collection('shiftReminders').doc(req.params.id);
    const recSnap = await recRef.get();
    if (!recSnap.exists) return res.status(404).json({ error: 'Xatırlatma tapılmadı.' });
    const rec = recSnap.data();
    const rSnap = await db.collection('rooms').doc(rec.roomId).get();
    const room = rSnap.exists ? rSnap.data() : null;
    if (!room) return res.status(404).json({ error: 'Otaq tapılmadı.' });

    const nowIso = new Date().toISOString();
    const dateStr = formatDateAz(rec.year, rec.month, rec.day);
    const responses = { ...(rec.responses || {}), [me.id]: response };
    const responseTimes = { ...(rec.responseTimes || {}), [me.id]: nowIso };
    const meName = `${me.firstName} ${me.lastName}`.trim();

    if (rec.originalUserId === me.id && !rec.sharedWithOthers) {
      // Original assigned member responding to their reminder
      const nextStatus = response === 'coming' ? 'confirmed' : 'cant_come';
      await recRef.set({ status: nextStatus, responses, responseTimes }, { merge: true });
      await pushNotif({
        type: 'shiftReminderOwnerAlert',
        recipientId: room.ownerId,
        title: response === 'coming'
          ? `Təsdiq: ${meName} növbəyə gələcək`
          : `Diqqət: ${meName} növbəyə gələ bilməyəcək`,
        body: response === 'coming'
          ? `${meName} (${room.name}, ${dateStr}) növbəsinə gələ biləcəyini təsdiqlədi.`
          : `${meName} (${room.name}, ${dateStr}) növbəsinə gələ bilməyəcək. "Digərləri ilə paylaş" seçimi aktivdir.`,
        roomId: room.id,
        relatedId: rec.id,
      });
    } else {
      // Other member responding to a shared reminder or replacement offer
      await recRef.set({ responses, responseTimes }, { merge: true });
      await pushNotif({
        type: 'shiftReminderOwnerAlert',
        recipientId: room.ownerId,
        title: response === 'coming'
          ? `Əvəzetmə cavabı: ${meName} gələ biləcək`
          : `Əvəzetmə cavabı: ${meName} gələ bilməyəcək`,
        body: `${meName} (${room.name}, ${dateStr} • ${rec.shiftLabel}): ${response === 'coming' ? 'Gələ biləcəm!' : 'Gələ bilməyəcəm.'}`,
        roomId: room.id,
        relatedId: rec.id,
      });
    }

    broadcast({ type: 'sync', scope: 'reminders' });
    res.json({ ok: true, status: response });
  } catch (e) {
    console.error('reminder respond error', e);
    res.status(500).json({ error: 'Cavab göndərilmədi.' });
  }
});

// Room owner confirms "Digərləri ilə paylaş"
app.post('/api/reminders/:id/share', requireAuth, async (req, res) => {
  try {
    const recRef = db.collection('shiftReminders').doc(req.params.id);
    const recSnap = await recRef.get();
    if (!recSnap.exists) return res.status(404).json({ error: 'Qeyd tapılmadı.' });
    const rec = recSnap.data();
    const rSnap = await db.collection('rooms').doc(rec.roomId).get();
    if (!rSnap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
    const room = rSnap.data();
    const isAllowed = room.ownerId === req.user.id || (room.moderatorIds || []).includes(req.user.id) || req.user.isAdmin;
    if (!isAllowed) return res.status(403).json({ error: 'İcazəniz yoxdur.' });

    await recRef.set({ sharedWithOthers: true, status: 'shared' }, { merge: true });
    const dateStr = formatDateAz(rec.year, rec.month, rec.day);
    const origSnap = await db.collection('users').doc(rec.originalUserId).get();
    const origName = origSnap.exists ? `${origSnap.data().firstName} ${origSnap.data().lastName}` : 'Əməkdaş';

    for (const mid of (room.memberIds || [])) {
      if (mid === rec.originalUserId) continue;
      await pushNotif({
        type: 'shiftReplacementOffer',
        recipientId: mid,
        title: `Əvəzetmə sorğusu (${room.name})`,
        body: `${origName} ${dateStr} (${rec.shiftLabel}) növbəsinə gələ bilməyəcək. Əvəz edə bilərsinizmi?`,
        roomId: room.id,
        relatedId: rec.id,
      });
    }
    broadcast({ type: 'sync', scope: 'reminders' });
    res.json({ ok: true });
  } catch (e) {
    console.error('reminder share error', e);
    res.status(500).json({ error: 'Paylaşım alınmadı.' });
  }
});

// Member-initiated "bu növbəyə çıxa bilmirəm, əvəz edən axtarıram" at ANY time
app.post('/api/shifts/:assignmentId/request-replacement', requireAuth, async (req, res) => {
  try {
    const me = req.user;
    const aSnap = await db.collection('assignments').doc(req.params.assignmentId).get();
    if (!aSnap.exists) return res.status(404).json({ error: 'Növbə tapılmadı.' });
    const a = aSnap.data();
    if (a.userId !== me.id) return res.status(403).json({ error: 'Yalnız öz təsdiqlənmiş növbəniz üçün sorğu göndərə bilərsiniz.' });
    const rSnap = await db.collection('rooms').doc(a.roomId).get();
    if (!rSnap.exists) return res.status(404).json({ error: 'Otaq tapılmadı.' });
    const room = rSnap.data();

    const nowIso = new Date().toISOString();
    const dateStr = formatDateAz(a.year, a.month, a.day);
    const shiftLabel = `${a.shiftKind === 'night' ? 'Gecə' : 'Gündüz'} (${a.startTime || '09:00'} - ${a.endTime || '18:00'})`;
    const recId = `rep_${a.id}_${Date.now()}`;
    const rec = {
      id: recId,
      roomId: room.id,
      assignmentId: a.id,
      year: a.year,
      month: a.month,
      day: a.day,
      shiftLabel,
      originalUserId: me.id,
      kind: 'replacement',
      status: 'shared',
      sharedWithOthers: true,
      acceptedByUserId: null,
      responses: { [me.id]: 'cant_come' },
      responseTimes: { [me.id]: nowIso },
      scheduledAt: nowIso,
      createdAt: nowIso,
    };
    await db.collection('shiftReminders').doc(recId).set(rec);
    await db.collection('assignments').doc(a.id).set({ markedAbsent: true, absentUserId: me.id }, { merge: true });

    const meName = `${me.firstName} ${me.lastName}`.trim();
    // Notify room owner AND all other members in the room
    const recipients = new Set([room.ownerId, ...(room.memberIds || [])]);
    recipients.delete(me.id);
    for (const rid of recipients) {
      await pushNotif({
        type: 'shiftReplacementOffer',
        recipientId: rid,
        title: `Əvəz edən axtarılır: ${room.name}`,
        body: `${meName} ${dateStr} (${shiftLabel}) növbəsinə çıxa bilmir, əvəz edən axtarır. İlk qəbul edən növbəni avtomatik alacaq.`,
        roomId: room.id,
        relatedId: recId,
      });
    }
    broadcast({ type: 'sync', scope: 'reminders' });
    res.status(201).json({ ok: true, reminder: rec });
  } catch (e) {
    console.error('request-replacement error', e);
    res.status(500).json({ error: 'Əvəzetmə sorğusu göndərilmədi.' });
  }
});

// ATOMIC First-Accept automatic shift reassignment (zero race conditions!)
app.post('/api/reminders/:id/accept-replacement', requireAuth, async (req, res) => {
  try {
    const me = req.user;
    const recRef = db.collection('shiftReminders').doc(req.params.id);
    const result = await db.runTransaction(async (tx) => {
      const recSnap = await tx.get(recRef);
      if (!recSnap.exists) throw { code: 404, msg: 'Sorğu tapılmadı.' };
      const rec = recSnap.data();
      if (rec.status === 'replaced' && rec.acceptedByUserId) {
        throw { code: 409, msg: 'Bu növbə artıq başqa əməkdaş tərəfindən qəbul edilib.' };
      }
      if (rec.originalUserId === me.id) {
        throw { code: 400, msg: 'Öz sorğunuzu əvəz edə bilməzsiniz.' };
      }
      const aRef = db.collection('assignments').doc(rec.assignmentId);
      const aSnap = await tx.get(aRef);
      if (!aSnap.exists) throw { code: 404, msg: 'Növbə tapılmadı.' };

      const nowIso = new Date().toISOString();
      const responses = { ...(rec.responses || {}), [me.id]: 'coming' };
      const responseTimes = { ...(rec.responseTimes || {}), [me.id]: nowIso };

      tx.set(recRef, {
        status: 'replaced',
        acceptedByUserId: me.id,
        responses,
        responseTimes,
      }, { merge: true });
      tx.set(aRef, {
        userId: me.id,
        markedAbsent: false,
        absentUserId: null,
      }, { merge: true });
      return rec;
    });

    const rSnap = await db.collection('rooms').doc(result.roomId).get();
    const room = rSnap.exists ? rSnap.data() : { id: result.roomId, name: 'Otaq', ownerId: '' };
    const origSnap = await db.collection('users').doc(result.originalUserId).get();
    const origName = origSnap.exists ? `${origSnap.data().firstName} ${origSnap.data().lastName}` : 'Əməkdaş';
    const meName = `${me.firstName} ${me.lastName}`.trim();
    const dateStr = formatDateAz(result.year, result.month, result.day);

    // Notify room owner immediately about automatic shift swap
    if (room.ownerId) {
      await pushNotif({
        type: 'shiftReminderOwnerAlert',
        recipientId: room.ownerId,
        title: `Növbə avtomatik dəyişdirildi (${room.name})`,
        body: `${dateStr} (${result.shiftLabel}) növbəsi avtomatik olaraq ${origName} → ${meName} adına keçirildi.`,
        roomId: room.id,
        relatedId: result.id,
      });
    }
    // Notify original user too
    await pushNotif({
      type: 'scheduleChange',
      recipientId: result.originalUserId,
      title: `Əvəz edən tapıldı (${room.name})`,
      body: `${dateStr} tarixli növbənizi ${meName} qəbul etdi və növbə avtomatik ona keçdi.`,
      roomId: room.id,
      relatedId: result.id,
    });

    broadcast({ type: 'sync', scope: 'reminders' });
    res.json({ ok: true, acceptedByUserId: me.id });
  } catch (e) {
    if (e && e.code && e.msg) return res.status(e.code).json({ error: e.msg });
    console.error('accept-replacement error', e);
    res.status(500).json({ error: 'Növbə dəyişdirilmədi.' });
  }
});

// Background scheduled reminder scanner (runs every 60s)
setInterval(async () => {
  try {
    const rooms = await fetchCollection('rooms');
    const enabledRooms = rooms.filter((r) => r.reminderEnabled || (Array.isArray(r.reminderRules) && r.reminderRules.length > 0));
    if (enabledRooms.length === 0) return;
    const assignments = await fetchCollection('assignments');
    const now = new Date();
    let sent = 0;
    for (const room of enabledRooms) {
      const rules = Array.isArray(room.reminderRules) && room.reminderRules.length > 0
        ? room.reminderRules
        : (room.reminderEnabled ? [{ id: 'legacy', daysBefore: 0, hoursBefore: Number(room.reminderHoursBefore ?? 2), exactAt: room.reminderExactAt || null }] : []);
      if (rules.length === 0) continue;

      for (const a of assignments) {
        if (a.roomId !== room.id || !a.isPublished || !a.userId) continue;
        const shiftDt = shiftStartDateTime(a);
        if (shiftDt < now) continue; // skip past shifts
        for (const rule of rules) {
          const totalHours = Number(rule.daysBefore || 0) * 24 + Number(rule.hoursBefore || 0);
          const triggerDt = rule.exactAt
            ? new Date(rule.exactAt)
            : new Date(shiftDt.getTime() - totalHours * 3600 * 1000);
          if (now >= triggerDt) {
            const keyRef = db.collection('shiftReminders').doc(`sr_${a.id}_${rule.id}`);
            const exists = await keyRef.get();
            if (!exists.exists) {
              const rec = await createAndSendShiftReminder(room, a, triggerDt.toISOString());
              await keyRef.set({ id: `sr_${a.id}_${rule.id}`, roomId: room.id, assignmentId: a.id, ruleId: rule.id, triggeredAt: now.toISOString(), status: 'meta_sent' });
              if (rec) sent++;
            }
          }
        }
      }
    }
    if (sent > 0) broadcast({ type: 'sync', scope: 'reminders' });
  } catch (e) {
    console.error('reminder scanner error', e.message);
  }
}, 60000).unref();

// Start server after verifying Firestore seed
server.listen(PORT, '0.0.0.0', async () => {
  console.log(`Növbə central server listening on port ${PORT} (db: ${DATABASE_ID})`);
  try {
    await ensureSeeded(db);
  } catch (e) {
    console.error('Seed check error (will continue):', e.message);
  }
});
