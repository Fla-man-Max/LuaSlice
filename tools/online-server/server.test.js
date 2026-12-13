'use strict';

const test = require('node:test');
const assert = require('node:assert');
const net = require('net');
const { createServer, isValidCode } = require('./server.js');

function startServer() {
  return new Promise((resolve) => {
    const server = createServer();
    server.listen(0, '127.0.0.1', () => resolve(server));
  });
}

function connect(server) {
  return new Promise((resolve) => {
    const socket = net.connect(server.address().port, '127.0.0.1', () => resolve(wrap(socket)));
  });
}

function wrap(socket) {
  const queue = [];
  const waiters = [];
  let buffer = '';
  socket.setEncoding('utf8');
  socket.on('data', (chunk) => {
    buffer += chunk;
    let index;
    while ((index = buffer.indexOf('\n')) >= 0) {
      const message = JSON.parse(buffer.slice(0, index));
      buffer = buffer.slice(index + 1);
      if (message.t === 'ping') continue;
      const waiter = waiters.shift();
      if (waiter) waiter(message);
      else queue.push(message);
    }
  });
  return {
    socket,
    send: (message) => socket.write(JSON.stringify(message) + '\n'),
    next: () =>
      new Promise((resolve, reject) => {
        if (queue.length > 0) return resolve(queue.shift());
        const timer = setTimeout(() => reject(new Error('timed out')), 2000);
        waiters.push((message) => {
          clearTimeout(timer);
          resolve(message);
        });
      }),
    close: () => socket.destroy(),
  };
}

async function withServer(run) {
  const server = await startServer();
  const clients = [];
  try {
    await run(async () => {
      const client = await connect(server);
      clients.push(client);
      return client;
    });
  } finally {
    for (const client of clients) client.close();
    await new Promise((resolve) => server.close(resolve));
  }
}

async function makeRoom(open) {
  const host = await open();
  host.send({ t: 'create', name: 'Host' });
  const created = await host.next();
  return { host, code: created.code, created };
}

test('room codes are checked', () => {
  assert.ok(isValidCode('ABC123'));
  assert.ok(!isValidCode('abc123'));
  assert.ok(!isValidCode('ABC12'));
  assert.ok(!isValidCode(null));
});

test('create and join a room', () =>
  withServer(async (open) => {
    const { host, code, created } = await makeRoom(open);
    assert.strictEqual(created.t, 'created');
    assert.ok(isValidCode(code));
    const guest = await open();
    guest.send({ t: 'join', code: code.toLowerCase(), name: 'Guest' });
    assert.deepStrictEqual(await guest.next(), { t: 'joined', code, peer: 'Host' });
    assert.deepStrictEqual(await host.next(), { t: 'peer_joined', name: 'Guest' });
  }));

test('a full room is rejected', () =>
  withServer(async (open) => {
    const { code } = await makeRoom(open);
    const guest = await open();
    guest.send({ t: 'join', code, name: 'Guest' });
    await guest.next();
    const third = await open();
    third.send({ t: 'join', code, name: 'Third' });
    assert.deepStrictEqual(await third.next(), { t: 'error', reason: 'Room is full.' });
  }));

test('a wrong code is rejected', () =>
  withServer(async (open) => {
    await makeRoom(open);
    const guest = await open();
    guest.send({ t: 'join', code: 'ZZZZZZ', name: 'Guest' });
    assert.deepStrictEqual(await guest.next(), { t: 'error', reason: 'Room not found.' });
    guest.send({ t: 'join', code: 'bad', name: 'Guest' });
    assert.strictEqual((await guest.next()).t, 'error');
  }));

test('messages are forwarded both ways', () =>
  withServer(async (open) => {
    const { host, code } = await makeRoom(open);
    const guest = await open();
    guest.send({ t: 'join', code, name: 'Guest' });
    await guest.next();
    await host.next();
    host.send({ t: 'stats', score: 1200, accuracy: 98.5, combo: 12, misses: 1, health: 1.5 });
    assert.deepStrictEqual(await guest.next(), { t: 'stats', score: 1200, accuracy: 98.5, combo: 12, misses: 1, health: 1.5 });
    guest.send({ t: 'ready', ready: true });
    assert.deepStrictEqual(await host.next(), { t: 'ready', ready: true });
  }));

test('a disconnect is reported to the other player', () =>
  withServer(async (open) => {
    const { host, code } = await makeRoom(open);
    const guest = await open();
    guest.send({ t: 'join', code, name: 'Guest' });
    await guest.next();
    await host.next();
    guest.close();
    assert.deepStrictEqual(await host.next(), { t: 'peer_left', reason: 'disconnected' });
  }));

test('bad lines are ignored', () =>
  withServer(async (open) => {
    const host = await open();
    host.socket.write('not json\n\n');
    host.send({ t: 'create', name: 'Host' });
    assert.strictEqual((await host.next()).t, 'created');
  }));
