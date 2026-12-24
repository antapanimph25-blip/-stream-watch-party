import { randomUUID } from 'node:crypto';
import type http from 'node:http';
import { Server, type Socket } from 'socket.io';
import { verifyToken } from './auth.js';
import { env } from './config/env.js';
import { publicUser, roomDetail, store, type Room, type User } from './store.js';

interface SocketData {
  user: User;
  roomCode?: string;
}

export function attachRealtime(server: http.Server) {
  const io = new Server(server, {
    cors: { origin: env.corsOrigins },
    maxHttpBufferSize: 1e6,
  });

  io.use((socket, next) => {
    const token = (socket.handshake.auth as { token?: string }).token ?? '';
    const user = token ? verifyToken(token) : null;
    if (!user) return next(new Error('unauthorized'));
    (socket.data as SocketData).user = user;
    next();
  });

  function broadcastRoom(room: Room) {
    io.to(room.code).emit('room:state', roomDetail(room, store));
  }

  io.on('connection', (socket: Socket) => {
    const data = socket.data as SocketData;
    const user = data.user;

    socket.on('room:join', (payload: { code?: string }, ack?: (r: unknown) => void) => {
      const room = store.rooms.get(String(payload?.code ?? '').toUpperCase());
      if (!room || room.status !== 'active') return ack?.({ ok: false, error: 'Room tidak ditemukan.' });
      const member = room.members.get(user.id);
      if (!member) return ack?.({ ok: false, error: 'Gabung room lewat API dulu.' });
      if (member.kicked) return ack?.({ ok: false, error: 'Kamu dikeluarkan dari room ini.' });
      data.roomCode = room.code;
      member.online = true;
      void socket.join(room.code);
      ack?.({ ok: true, room: roomDetail(room, store) });
      socket.to(room.code).emit('presence', {
        user: publicUser(user),
        online: true,
        socketId: socket.id,
      });
      broadcastRoom(room);
    });

    socket.on('chat:send', (payload: { content?: string }) => {
      const room = data.roomCode ? store.rooms.get(data.roomCode) : undefined;
      if (!room) return;
      const member = room.members.get(user.id);
      if (!member || member.kicked || member.muted) return;
      const content = String(payload?.content ?? '').trim().slice(0, 500);
      if (!content) return;
      const message = {
        id: randomUUID(),
        roomCode: room.code,
        userId: user.id,
        username: user.displayName,
        content,
        createdAt: new Date().toISOString(),
      };
      store.messages.push(message);
      if (store.messages.length > 5000) store.messages.splice(0, store.messages.length - 5000);
      io.to(room.code).emit('chat:new', message);
    });

    socket.on('reaction:send', (payload: { emoji?: string }) => {
      if (!data.roomCode) return;
      const emoji = String(payload?.emoji ?? '❤️').slice(0, 8);
      io.to(data.roomCode).emit('reaction:new', {
        emoji,
        userId: user.id,
        username: user.displayName,
        at: Date.now(),
      });
    });

    // Sinkronisasi pemutaran: host/moderator (atau semua bila tidak dikunci)
    // mengirim state; server menyimpan dan menyiarkan ke peserta lain.
    socket.on(
      'playback:update',
      (payload: { kind?: string; title?: string; url?: string; isPlaying?: boolean; positionMs?: number }) => {
        const room = data.roomCode ? store.rooms.get(data.roomCode) : undefined;
        if (!room) return;
        const member = room.members.get(user.id);
        if (!member || member.kicked) return;
        if (room.hostOnlyControl && member.role === 'member') return;
        const kind = ['video', 'music', 'none'].includes(String(payload.kind))
          ? (payload.kind as 'video' | 'music' | 'none')
          : room.playback.kind;
        room.playback = {
          kind,
          title: String(payload.title ?? room.playback.title).slice(0, 160),
          url: String(payload.url ?? room.playback.url).slice(0, 2048),
          isPlaying: Boolean(payload.isPlaying),
          positionMs: Math.max(0, Math.min(Number(payload.positionMs ?? 0), 24 * 3600 * 1000)),
          updatedAt: new Date().toISOString(),
          updatedBy: user.id,
        };
        socket.to(room.code).emit('playback:state', room.playback);
      },
    );

    socket.on('media:state', (payload: { cameraOn?: boolean; micOn?: boolean }) => {
      const room = data.roomCode ? store.rooms.get(data.roomCode) : undefined;
      if (!room) return;
      const member = room.members.get(user.id);
      if (!member) return;
      member.cameraOn = Boolean(payload?.cameraOn);
      member.micOn = Boolean(payload?.micOn);
      broadcastRoom(room);
    });

    // Signaling WebRTC mesh: server hanya meneruskan offer/answer/ICE
    // antar peserta room yang sama. Media mengalir peer-to-peer.
    socket.on('webrtc:signal', (payload: { toSocketId?: string; signal?: unknown }) => {
      if (!data.roomCode || !payload?.toSocketId) return;
      const target = io.sockets.sockets.get(payload.toSocketId);
      if (!target || !(target.data as SocketData).roomCode) return;
      if ((target.data as SocketData).roomCode !== data.roomCode) return;
      target.emit('webrtc:signal', {
        fromSocketId: socket.id,
        fromUser: publicUser(user),
        signal: payload.signal,
      });
    });

    socket.on('webrtc:peers', (ack?: (r: unknown) => void) => {
      if (!data.roomCode) return ack?.({ peers: [] });
      const peers: Array<{ socketId: string; user: ReturnType<typeof publicUser> }> = [];
      for (const s of io.sockets.sockets.values()) {
        const d = s.data as SocketData;
        if (s.id !== socket.id && d.roomCode === data.roomCode) {
          peers.push({ socketId: s.id, user: publicUser(d.user) });
        }
      }
      ack?.({ peers });
    });

    socket.on('disconnect', () => {
      const room = data.roomCode ? store.rooms.get(data.roomCode) : undefined;
      if (!room) return;
      const member = room.members.get(user.id);
      if (member) {
        member.online = false;
        member.cameraOn = false;
        member.micOn = false;
      }
      socket.to(room.code).emit('presence', {
        user: publicUser(user),
        online: false,
        socketId: socket.id,
      });
      broadcastRoom(room);
    });
  });

  return io;
}
