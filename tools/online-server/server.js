'use strict';

const net = require('net');
const crypto = require('crypto');

const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 6;
const MAX_LINE = 65536;
const PING_MS = 3000;

function makeCode(rooms) {
  for (;;) {
    let code = '';
    for (let i = 0; i < CODE_LENGTH; i++) code += CODE_CHARS[crypto.randomInt(CODE_CHARS.length)];
    if (!rooms.has(code)) return code;
  }
}

function isValidCode(code) {
  return typeof code === 'string' && /^[A-Z0-9]{6}$/.test(code);
}

function cleanName(name) {
  const text = typeof name === 'string' ? name.replace(/[\r\n\t]/g, '').trim().slice(0, 20) : '';
  return text === '' ? 'Player' : text;
}

function createServer() {
  const rooms = new Map();

  function send(client, message) {
    if (!client.socket.destroyed) client.socket.write(JSON.stringify(message) + '\n');
  }

  function peerOf(client) {
    const room = client.room ? rooms.get(client.room) : null;
    if (!room) return null;
    return room.find((other) => other !== client) || null;
  }

  function leaveRoom(client, reason) {
    if (!client.room) return;
    const room = rooms.get(client.room);
    client.room = null;
    if (!room) return;
    const index = room.indexOf(client);
    if (index >= 0) room.splice(index, 1);
    if (room.length === 0) {
      rooms.delete(room.code);
      return;
    }
    for (const other of room) send(other, { t: 'peer_left', reason });
  }

  function handle(client, message) {
    if (!message || typeof message !== 'object' || typeof message.t !== 'string') return;
    switch (message.t) {
      case 'create': {
        leaveRoom(client, 'left');
        client.name = cleanName(message.name);
        const code = makeCode(rooms);
        const room = [client];
        room.code = code;
        rooms.set(code, room);
        client.room = code;
        send(client, { t: 'created', code });
        return;
      }
      case 'join': {
        const code = typeof message.code === 'string' ? message.code.trim().toUpperCase() : '';
        if (!isValidCode(code)) return send(client, { t: 'error', reason: 'Room codes are 6 letters or numbers.' });
        const room = rooms.get(code);
        if (!room) return send(client, { t: 'error', reason: 'Room not found.' });
        if (room.includes(client)) return send(client, { t: 'error', reason: 'You are already in this room.' });
        if (room.length >= 2) return send(client, { t: 'error', reason: 'Room is full.' });
        leaveRoom(client, 'left');
        client.name = cleanName(message.name);
        room.push(client);
        client.room = code;
        send(client, { t: 'joined', code, peer: room[0].name });
        send(room[0], { t: 'peer_joined', name: client.name });
        return;
      }
      case 'leave_room':
        leaveRoom(client, 'left');
        return;
      case 'ping':
      case 'pong':
        return;
      default: {
        const peer = peerOf(client);
        if (peer) send(peer, message);
      }
    }
  }

  const server = net.createServer((socket) => {
    const client = { socket, room: null, name: 'Player', buffer: '' };
    socket.setNoDelay(true);
    socket.setEncoding('utf8');
    const ping = setInterval(() => send(client, { t: 'ping' }), PING_MS);

    socket.on('data', (chunk) => {
      client.buffer += chunk;
      let index;
      while ((index = client.buffer.indexOf('\n')) >= 0) {
        const line = client.buffer.slice(0, index).trim();
        client.buffer = client.buffer.slice(index + 1);
        if (line === '') continue;
        let message = null;
        try {
          message = JSON.parse(line);
        } catch (e) {
          continue;
        }
        handle(client, message);
      }
      if (client.buffer.length > MAX_LINE) socket.destroy();
    });

    socket.on('close', () => {
      clearInterval(ping);
      leaveRoom(client, 'disconnected');
    });
    socket.on('error', () => {});
  });

  server.rooms = rooms;
  return server;
}

module.exports = { createServer, isValidCode, makeCode };

if (require.main === module) {
  const port = Number(process.env.LUASLICE_PORT || process.env.PORT || 7777);
  const host = process.env.LUASLICE_HOST || '0.0.0.0';
  createServer().listen(port, host, () => {
    console.log(`LuaSlice online relay running on ${host}:${port}`);
  });
}
