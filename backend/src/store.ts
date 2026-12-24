// Penyimpanan data THRIDS PARTY.
//
// Mode awal (biaya nol): in-memory store. Data hilang saat server restart.
// Ini SENGAJA dibuat sebagai adapter: skema Prisma/PostgreSQL di
// prisma/schema.prisma adalah target produksi. Saat DATABASE_URL asli
// tersedia dan migrasi dijalankan, implementasi store ini diganti adapter
// Prisma tanpa mengubah kontrak API/socket di atasnya.
import { randomUUID } from 'node:crypto';

export type Role = 'host' | 'moderator' | 'member';

export interface User {
  id: string;
  username: string;
  email: string;
  passwordHash: string | null;
  googleId: string | null;
  displayName: string;
  avatarEmoji: string;
  coins: number;
  referralCode: string;
  referredBy: string | null;
  referralRewarded: boolean;
  deviceHash: string | null;
  createdAt: string;
}

export interface Member {
  userId: string;
  role: Role;
  joinedAt: string;
  online: boolean;
  muted: boolean;
  cameraOn: boolean;
  micOn: boolean;
  kicked: boolean;
}

export interface QueueItem {
  id: string;
  kind: 'video' | 'music';
  title: string;
  url: string;
  addedBy: string;
  createdAt: string;
}

export interface Playback {
  kind: 'video' | 'music' | 'none';
  title: string;
  url: string;
  isPlaying: boolean;
  positionMs: number;
  updatedAt: string;
  updatedBy: string;
}

export interface Room {
  id: string;
  code: string;
  title: string;
  description: string;
  category: string;
  hostId: string;
  isPrivate: boolean;
  hostOnlyControl: boolean;
  status: 'active' | 'ended';
  members: Map<string, Member>;
  playback: Playback;
  queue: QueueItem[];
  createdAt: string;
}

export interface ChatMessage {
  id: string;
  roomCode: string;
  userId: string;
  username: string;
  content: string;
  createdAt: string;
}

export interface CoinEntry {
  id: string;
  userId: string;
  amount: number;
  reason: string;
  createdAt: string;
}

export interface Report {
  id: string;
  roomCode: string;
  reporterId: string;
  targetUserId: string;
  reason: string;
  createdAt: string;
}

const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

export function makeCode(length = 6): string {
  let out = '';
  for (let i = 0; i < length; i++) {
    out += CODE_ALPHABET[Math.floor(Math.random() * CODE_ALPHABET.length)];
  }
  return out;
}

export class Store {
  users = new Map<string, User>();
  usersByEmail = new Map<string, string>();
  usersByUsername = new Map<string, string>();
  usersByReferral = new Map<string, string>();
  rooms = new Map<string, Room>(); // key: code
  messages: ChatMessage[] = [];
  coinLedger: CoinEntry[] = [];
  reports: Report[] = [];

  constructor(seedDemo = true) {
    if (seedDemo) this.seed();
  }

  private seed() {
    const official: User = {
      id: 'official',
      username: 'thrids_official',
      email: 'official@thrids.party',
      passwordHash: null,
      googleId: null,
      displayName: 'THRIDS Official',
      avatarEmoji: '🎉',
      coins: 0,
      referralCode: 'THRIDS',
      referredBy: null,
      referralRewarded: true,
      deviceHash: null,
      createdAt: new Date().toISOString(),
    };
    this.addUser(official);
    const demos: Array<[string, string, string, Playback]> = [
      [
        'Nobar Film Pendek 🎬',
        'Nonton bareng video legal, ngobrol santai, kamera boleh nyala.',
        'Film',
        {
          kind: 'video',
          title: 'Big Buck Bunny (film terbuka)',
          url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
          isPlaying: false,
          positionMs: 0,
          updatedAt: new Date().toISOString(),
          updatedBy: 'official',
        },
      ],
      [
        'Ruang Musik Santai 🎵',
        'Dengar musik bareng dan antrekan lagu favoritmu.',
        'Musik',
        {
          kind: 'music',
          title: 'SoundHelix Song 1 (contoh legal)',
          url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3',
          isPlaying: false,
          positionMs: 0,
          updatedAt: new Date().toISOString(),
          updatedBy: 'official',
        },
      ],
      [
        'Ngobrol Video Seru 📹',
        'Voice room + video room: nyalakan kamera atau cukup suara.',
        'Ngobrol',
        {
          kind: 'none',
          title: '',
          url: '',
          isPlaying: false,
          positionMs: 0,
          updatedAt: new Date().toISOString(),
          updatedBy: 'official',
        },
      ],
    ];
    for (const [title, description, category, playback] of demos) {
      const room = this.createRoom(official, { title, description, category, isPrivate: false });
      room.playback = playback;
    }
  }

  addUser(user: User) {
    this.users.set(user.id, user);
    this.usersByEmail.set(user.email.toLowerCase(), user.id);
    this.usersByUsername.set(user.username.toLowerCase(), user.id);
    this.usersByReferral.set(user.referralCode.toUpperCase(), user.id);
  }

  createUser(input: Partial<User> & { username: string; email: string }): User {
    let referralCode = makeCode(8);
    while (this.usersByReferral.has(referralCode)) referralCode = makeCode(8);
    const user: User = {
      id: randomUUID(),
      passwordHash: null,
      googleId: null,
      displayName: input.username,
      avatarEmoji: '😀',
      coins: 100, // koin selamat datang
      referralCode,
      referredBy: null,
      referralRewarded: false,
      deviceHash: null,
      createdAt: new Date().toISOString(),
      ...input,
    };
    this.addUser(user);
    this.addCoins(user.id, 100, 'Koin selamat datang', false);
    return user;
  }

  addCoins(userId: string, amount: number, reason: string, apply = true) {
    const user = this.users.get(userId);
    if (!user) return;
    if (apply) user.coins += amount;
    this.coinLedger.push({
      id: randomUUID(),
      userId,
      amount,
      reason,
      createdAt: new Date().toISOString(),
    });
  }

  createRoom(
    host: User,
    input: { title: string; description?: string; category?: string; isPrivate?: boolean },
  ): Room {
    let code = makeCode(6);
    while (this.rooms.has(code)) code = makeCode(6);
    const room: Room = {
      id: randomUUID(),
      code,
      title: input.title,
      description: input.description ?? '',
      category: input.category ?? 'Ngobrol',
      hostId: host.id,
      isPrivate: input.isPrivate ?? false,
      hostOnlyControl: true,
      status: 'active',
      members: new Map(),
      playback: {
        kind: 'none',
        title: '',
        url: '',
        isPlaying: false,
        positionMs: 0,
        updatedAt: new Date().toISOString(),
        updatedBy: host.id,
      },
      queue: [],
      createdAt: new Date().toISOString(),
    };
    room.members.set(host.id, {
      userId: host.id,
      role: 'host',
      joinedAt: new Date().toISOString(),
      online: false,
      muted: false,
      cameraOn: false,
      micOn: false,
      kicked: false,
    });
    this.rooms.set(code, room);
    return room;
  }
}

export const store = new Store(process.env.SEED_DEMO_ROOMS !== 'false');

export function publicUser(u: User) {
  return {
    id: u.id,
    username: u.username,
    displayName: u.displayName,
    avatarEmoji: u.avatarEmoji,
    coins: u.coins,
    referralCode: u.referralCode,
    createdAt: u.createdAt,
  };
}

export function roomSummary(room: Room, s: Store) {
  const host = s.users.get(room.hostId);
  return {
    code: room.code,
    title: room.title,
    description: room.description,
    category: room.category,
    isPrivate: room.isPrivate,
    hostOnlyControl: room.hostOnlyControl,
    status: room.status,
    host: host ? publicUser(host) : null,
    memberCount: [...room.members.values()].filter((m) => !m.kicked).length,
    onlineCount: [...room.members.values()].filter((m) => m.online && !m.kicked).length,
    playback: room.playback,
    queueLength: room.queue.length,
    createdAt: room.createdAt,
  };
}

export function roomDetail(room: Room, s: Store) {
  return {
    ...roomSummary(room, s),
    members: [...room.members.values()]
      .filter((m) => !m.kicked)
      .map((m) => ({
        ...m,
        user: s.users.get(m.userId) ? publicUser(s.users.get(m.userId)!) : null,
      })),
    queue: room.queue,
  };
}
