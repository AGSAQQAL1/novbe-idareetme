const crypto = require('crypto');

const ADMIN_EMAIL = 'rufetmensimli196@gmail.com';

function hashPassword(plain, salt = crypto.randomBytes(16).toString('base64url')) {
  const derived = crypto.scryptSync(String(plain), salt, 32).toString('base64url');
  return `${salt}$scrypt$${derived}`;
}

function verifyPassword(plain, stored) {
  if (!stored || typeof stored !== 'string') return false;
  const parts = stored.split('$');
  if (parts.length !== 3 || parts[1] !== 'scrypt') return false;
  const salt = parts[0];
  const expected = parts[2];
  const actual = crypto.scryptSync(String(plain), salt, 32).toString('base64url');
  const a = Buffer.from(actual);
  const b = Buffer.from(expected);
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

const DEFAULT_DEPARTMENTS = [
  'Reanimasiya',
  'Cərrahiyyə',
  'Terapiya',
  'Təcili Yardım',
  'Kardiologiya',
  'Pediatriya',
  'Dermatologiya',
  'Digər',
];

const DEFAULT_AVATARS = [
  { id: 'av_emergency', label: 'Təcili Yardım', iconKey: 'emergency', colorValue: 0xFFE53935, bgValue: 0xFFFDECEC, forRooms: true, forProfiles: true },
  { id: 'av_therapy', label: 'Kardiomonitor', iconKey: 'therapy', colorValue: 0xFF2B6CB0, bgValue: 0xFFEBF4FF, forRooms: true, forProfiles: true },
  { id: 'av_cardio', label: 'Kardiologiya', iconKey: 'cardiology', colorValue: 0xFFD93850, bgValue: 0xFFFCE8EC, forRooms: true, forProfiles: true },
  { id: 'av_pediatrics', label: 'Pediatriya', iconKey: 'pediatrics', colorValue: 0xFF0D9488, bgValue: 0xFFE6F7F5, forRooms: true, forProfiles: true },
  { id: 'av_derma', label: 'Dermatologiya', iconKey: 'dermatology', colorValue: 0xFF2F855A, bgValue: 0xFFEAF7EF, forRooms: true, forProfiles: true },
  { id: 'av_hospital', label: 'Klinika', iconKey: 'medical', colorValue: 0xFF3F97A2, bgValue: 0xFFE7F2F3, forRooms: true, forProfiles: true },
  { id: 'av_doctor', label: 'Həkim', iconKey: 'doctor', colorValue: 0xFF1E3A70, bgValue: 0xFFE4ECF9, forRooms: true, forProfiles: true },
  { id: 'av_nurse', label: 'Tibb bacısı', iconKey: 'nurse', colorValue: 0xFF0891B2, bgValue: 0xFFE0F2FE, forRooms: true, forProfiles: true },
  { id: 'av_lab', label: 'Laboratoriya', iconKey: 'lab', colorValue: 0xFF7C3AED, bgValue: 0xFFF3E8FF, forRooms: true, forProfiles: true },
  { id: 'av_pharmacy', label: 'Əczaçılıq', iconKey: 'pharmacy', colorValue: 0xFFD97706, bgValue: 0xFFFEF3C7, forRooms: true, forProfiles: true },
  { id: 'av_shield', label: 'VIP / Qorunan', iconKey: 'shield', colorValue: 0xFF6C3E9B, bgValue: 0xFFEEE6F7, forRooms: true, forProfiles: true },
  { id: 'av_pulse', label: 'Reanimasiya', iconKey: 'pulse', colorValue: 0xFFBE123C, bgValue: 0xFFFFE4E6, forRooms: true, forProfiles: true },
];

async function ensureSeeded(db) {
  const metaRef = db.collection('meta').doc('platform');
  const metaSnap = await metaRef.get();
  if (metaSnap.exists) return;

  const now = new Date();
  const nextMonthDate = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  const curY = nextMonthDate.getFullYear();
  const curM = nextMonthDate.getMonth() + 1;

  const demoHash = hashPassword('123456');
  const roomPassHash = hashPassword('1234');
  const iso = (d) => d.toISOString();

  const users = [
    { id: 'u_resad', firstName: 'Rəşad', lastName: 'Əliyev', username: 'resad', email: '', emailVerified: false, phone: '+994 50 412 33 44', specialty: 'Həkim', facility: 'Mərkəzi Klinika', department: 'Təcili Yardım', avatarId: 'av_doctor', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 10 * 60000)), createdAt: iso(now) },
    { id: 'u_aynur', firstName: 'Aynur', lastName: 'Həsənova', username: 'aynur', email: 'aynur.h@example.com', emailVerified: false, phone: '+994 50 321 11 22', specialty: 'Həkim', facility: 'Mərkəzi Klinika', department: 'Təcili Yardım', avatarId: 'av_cardio', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 35 * 60000)), createdAt: iso(now) },
    { id: 'u_leyla', firstName: 'Leyla', lastName: 'Həsənova', username: 'leyla', email: 'leyla.h@example.com', emailVerified: false, phone: '+994 55 234 56 78', specialty: 'Tibb bacısı', facility: 'Mərkəzi Klinika', department: 'Terapiya', avatarId: 'av_nurse', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 2 * 60000)), createdAt: iso(now) },
    { id: 'u_elvin', firstName: 'Elvin', lastName: 'Quliyev', username: 'elvin', email: 'elvin.q@example.com', emailVerified: false, phone: '+994 51 678 90 12', specialty: 'Həkim', facility: 'Referans Poliklinik', department: 'Pediatriya', avatarId: 'av_pediatrics', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 90 * 60000)), createdAt: iso(now) },
    { id: 'u_anar', firstName: 'Anar', lastName: 'Məmmədov', username: 'anar', email: 'anar.m@example.com', emailVerified: false, phone: '+994 50 888 12 34', specialty: 'Baş həkim', facility: 'Mərkəzi Klinika', department: 'Kardiologiya', avatarId: 'av_pulse', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 120 * 60000)), createdAt: iso(now) },
    { id: 'u_nigar', firstName: 'Nigar', lastName: 'Əliyeva', username: 'nigar', email: 'nigar.a@example.com', emailVerified: false, phone: '+994 55 777 45 66', specialty: 'Həkim', facility: 'Respublika Diaqnostika Mərkəzi', department: 'Reanimasiya', avatarId: 'av_therapy', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 50 * 60000)), createdAt: iso(now) },
    { id: 'u_murad', firstName: 'Murad', lastName: 'Kərimov', username: 'murad', email: 'murad.k@example.com', emailVerified: false, phone: '+994 70 555 22 11', specialty: 'Laborant', facility: 'MediStyle Hospital', department: 'Digər', avatarId: 'av_lab', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 240 * 60000)), createdAt: iso(now) },
    { id: 'u_kamran', firstName: 'Kamran', lastName: 'Həsənov', username: 'kamran', email: 'kamran.h@example.com', emailVerified: false, phone: '+994 70 345 67 89', specialty: 'Sanitar', facility: 'Avrasiya Hospital', department: 'Terapiya', avatarId: 'av_pharmacy', passwordHash: demoHash, isBlocked: false, isAdmin: false, isSubAdmin: false, subAdminPermissions: {}, messagePrivacy: 'everyone', blockedUserIds: [], isOnline: false, lastSeen: iso(new Date(now - 180 * 60000)), createdAt: iso(now) },
  ];

  const rooms = [
    { id: 'r_emergency', name: 'Təcili Yardım', shiftKind: 'day', cityDistrict: 'Bakı, Nəsimi rayonu', hospitalName: 'Mərkəzi Klinika', category: 'Təcili Yardım', rolePosition: 'Həkim', note: 'Təcili Tibbi Yardım şöbəsi — gündüz növbə heyəti', roomType: 'publicRoom', passwordHash: null, postToAnnouncements: true, iconKey: 'emergency', avatarId: 'av_emergency', ownerId: 'u_resad', memberIds: ['u_resad', 'u_aynur', 'u_leyla', 'u_elvin', 'u_anar', 'u_nigar', 'u_murad'], moderatorIds: ['u_aynur'], blockedUserIds: [], createdAt: iso(now) },
    { id: 'r_therapy', name: 'Terapiya', shiftKind: 'night', cityDistrict: 'Bakı, Səbail rayonu', hospitalName: 'Avrasiya Hospital', category: 'Terapiya', rolePosition: 'Həkim', note: 'Gecə növbə qrafiki', roomType: 'publicRoom', passwordHash: null, postToAnnouncements: true, iconKey: 'therapy', avatarId: 'av_therapy', ownerId: 'u_resad', memberIds: ['u_resad', 'u_leyla', 'u_kamran'], moderatorIds: [], blockedUserIds: [], createdAt: iso(now) },
    { id: 'r_cardiology', name: 'Kardiologiya', shiftKind: 'night', cityDistrict: 'Bakı, Nərimanov rayonu', hospitalName: 'Referans Poliklinik', category: 'Reanimasiya', rolePosition: 'Həkim', note: 'Parollu şöbə (demo şifrə: 1234)', roomType: 'passwordRoom', passwordHash: roomPassHash, postToAnnouncements: true, iconKey: 'cardiology', avatarId: 'av_cardio', ownerId: 'u_anar', memberIds: ['u_anar', 'u_resad', 'u_aynur', 'u_elvin', 'u_nigar', 'u_kamran'], moderatorIds: [], blockedUserIds: [], createdAt: iso(now) },
    { id: 'r_pediatrics', name: 'Pediatriya', shiftKind: 'day', cityDistrict: 'Bakı, Yasamal rayonu', hospitalName: 'Referans Poliklinik', category: 'Pediatriya', rolePosition: 'Həkim', note: 'Parollu şöbə (demo şifrə: 1234)', roomType: 'passwordRoom', passwordHash: roomPassHash, postToAnnouncements: true, iconKey: 'pediatrics', avatarId: 'av_pediatrics', ownerId: 'u_elvin', memberIds: ['u_elvin', 'u_nigar', 'u_leyla', 'u_aynur', 'u_murad'], moderatorIds: [], blockedUserIds: [], createdAt: iso(now) },
    { id: 'r_vip', name: 'VIP Qrup', shiftKind: 'night', cityDistrict: 'Bakı, Səbail rayonu', hospitalName: 'Mərkəzi Klinika', category: 'Cərrahiyyə', rolePosition: 'Həkim', note: 'Tam gizli, yalnız dəvətlə', roomType: 'inviteOnly', passwordHash: null, postToAnnouncements: false, iconKey: 'shield', avatarId: 'av_shield', ownerId: 'u_anar', memberIds: ['u_anar', 'u_aynur'], moderatorIds: [], blockedUserIds: [], createdAt: iso(now) },
  ];

  const batch = db.batch();
  batch.set(metaRef, {
    departments: DEFAULT_DEPARTMENTS,
    avatarLibrary: DEFAULT_AVATARS,
    platformRules: '',
    seededAt: iso(now),
  });
  for (const u of users) batch.set(db.collection('users').doc(u.id), u);
  for (const r of rooms) batch.set(db.collection('rooms').doc(r.id), r);

  batch.set(db.collection('announcements').doc('ann_1'), {
    id: 'ann_1',
    roomId: 'r_emergency',
    authorId: 'u_resad',
    title: `${curM}/${curY} növbə cədvəli elanı`,
    body: 'Uyğun olduğunuz günləri və ümumi növbə sayınızı qeyd edin. Şənbə-bazar avtomatik doldurulur.',
    isPinned: true,
    isMonthlySchedule: true,
    targetYear: curY,
    targetMonth: curM,
    createdAt: iso(now),
    comments: [],
  });

  await batch.commit();
  console.log('Seeded initial central Firestore database (novbe-db).');
}

module.exports = {
  ADMIN_EMAIL,
  hashPassword,
  verifyPassword,
  DEFAULT_DEPARTMENTS,
  DEFAULT_AVATARS,
  ensureSeeded,
};
