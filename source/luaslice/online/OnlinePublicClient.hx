package luaslice.online;

import haxe.Json;
import haxe.Timer;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Input;
import sys.net.Socket;
import sys.thread.Mutex;
import sys.thread.Thread;

class OnlinePublicClient extends OnlineClient
{
  public static inline final TOPIC_ROOT:String = 'luaslice/online/1';
  static inline final CODE_CHARS:String = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static inline final KEEP_ALIVE:Int = 30;
  static inline final PING_EVERY:Float = 4;
  static inline final ALIVE_EVERY:Float = 2;
  static inline final PEER_TIMEOUT:Float = 12;
  static inline final JOIN_TIMEOUT:Float = 6;

  final myId:String = randomText(12, 'abcdefghijklmnopqrstuvwxyz0123456789');
  var writeLock:Mutex = new Mutex();
  var roomLock:Mutex = new Mutex();
  var packetId:Int = 0;

  var role:String = '';
  var code:String = '';
  var myName:String = 'Player';
  var peerId:String = '';
  var joinSent:Bool = false;
  var joinDeadline:Float = 0;
  var peerAlive:Float = 0;

  public function new()
  {
    super();
  }

  public static function randomText(length:Int, chars:String):String
  {
    var text = '';
    for (i in 0...length)
      text += chars.charAt(Std.random(chars.length));
    return text;
  }

  override function run(host:String, port:Int):Void
  {
    final client = open(host, port);
    if (client == null) return;
    try
    {
      final connect = new BytesBuffer();
      writeString(connect, 'MQTT');
      connect.addByte(4);
      connect.addByte(2);
      connect.addByte(KEEP_ALIVE >> 8);
      connect.addByte(KEEP_ALIVE & 0xFF);
      writeString(connect, 'luaslice-' + myId);
      writePacket(0x10, connect.getBytes());

      final first = readPacket(client.input);
      if (first.type != 0x20 || first.body.length < 2 || first.body.get(1) != 0)
      {
        fail('The public server refused the connection');
        return;
      }
      lastHeard = Timer.stamp();
      Thread.create(heartbeat);
      inbox.add({t: '_connected'});

      while (true)
      {
        final packet = readPacket(client.input);
        lastHeard = Timer.stamp();
        if ((packet.type & 0xF0) == 0x30) receivePublish(packet.type, packet.body);
      }
    }
    catch (e) {}
    fail('Connection lost');
  }

  function heartbeat():Void
  {
    var lastPing = Timer.stamp();
    var lastAlive = 0.0;
    while (!closed)
    {
      Sys.sleep(0.5);
      if (closed) break;
      final now = Timer.stamp();
      if (now - lastPing >= PING_EVERY)
      {
        lastPing = now;
        safeWrite(0xC0, Bytes.alloc(0));
      }

      roomLock.acquire();
      final hasPeer = peerId != '';
      final joinExpired = role == 'joining' && now > joinDeadline;
      final peerExpired = hasPeer && now - peerAlive > PEER_TIMEOUT;
      if (joinExpired) role = '';
      roomLock.release();

      if (joinExpired) inbox.add({t: 'error', reason: 'Room not found.'});
      if (peerExpired) peerLeft('disconnected');
      else if (hasPeer && now - lastAlive >= ALIVE_EVERY)
      {
        lastAlive = now;
        sendToPeer({t: '_alive'});
      }
    }
  }

  override public function send(message:Dynamic):Bool
  {
    if (closed || !connected || message == null) return false;
    final type = OnlineProtocol.readString(message, 't');
    switch (type)
    {
      case 'create':
        leaveCurrentRoom();
        final newCode = randomText(6, CODE_CHARS);
        roomLock.acquire();
        role = 'host';
        code = newCode;
        myName = OnlineProtocol.cleanName(OnlineProtocol.readString(message, 'name'));
        peerId = '';
        roomLock.release();
        subscribe(topic(newCode, 'h'));
        publish(topic(newCode, 'r'), Json.stringify({name: myName, id: myId}), true);
        inbox.add({t: 'created', code: newCode});
      case 'join':
        final target = OnlineProtocol.normalizeRoomCode(OnlineProtocol.readString(message, 'code'));
        if (!OnlineProtocol.isValidRoomCode(target))
        {
          inbox.add({t: 'error', reason: 'Room codes are 6 letters or numbers.'});
          return true;
        }
        leaveCurrentRoom();
        roomLock.acquire();
        role = 'joining';
        code = target;
        myName = OnlineProtocol.cleanName(OnlineProtocol.readString(message, 'name'));
        peerId = '';
        joinSent = false;
        joinDeadline = Timer.stamp() + JOIN_TIMEOUT;
        roomLock.release();
        subscribe(topic(target, myId));
        subscribe(topic(target, 'r'));
      case 'leave_room':
        leaveCurrentRoom();
      case 'ping' | 'pong':
      default:
        return sendToPeer({t: '_m', m: message});
    }
    return !closed;
  }

  override public function close(reason:String = 'left'):Void
  {
    if (!closed)
    {
      leaveCurrentRoom();
      safeWrite(0xE0, Bytes.alloc(0));
    }
    super.close(reason);
  }

  function topic(roomCode:String, box:String):String
  {
    return '${TOPIC_ROOT}/${roomCode}/${box}';
  }

  function leaveCurrentRoom():Void
  {
    roomLock.acquire();
    final oldRole = role;
    final oldCode = code;
    final hadPeer = peerId != '';
    roomLock.release();
    if (hadPeer) sendToPeer({t: '_bye'});
    if (oldRole == 'host' && oldCode != '') publish(topic(oldCode, 'r'), '', true);
    roomLock.acquire();
    role = '';
    code = '';
    peerId = '';
    roomLock.release();
  }

  function sendToPeer(message:Dynamic):Bool
  {
    roomLock.acquire();
    final target = peerId == '' ? '' : (role == 'host' ? topic(code, peerId) : topic(code, 'h'));
    roomLock.release();
    if (target == '') return false;
    message.f = myId;
    return publish(target, Json.stringify(message), false);
  }

  function peerLeft(reason:String):Void
  {
    roomLock.acquire();
    final had = peerId != '';
    peerId = '';
    roomLock.release();
    if (had) inbox.add({t: 'peer_left', reason: reason});
  }

  function receivePublish(header:Int, body:Bytes):Void
  {
    if (body.length < 2) return;
    final topicLength = (body.get(0) << 8) | body.get(1);
    if (2 + topicLength > body.length) return;
    final name = body.getString(2, topicLength);
    var offset = 2 + topicLength;
    if (((header >> 1) & 3) > 0) offset += 2;
    if (offset > body.length) return;
    final payload = body.getString(offset, body.length - offset);

    roomLock.acquire();
    final currentCode = code;
    roomLock.release();
    if (currentCode == '' || !StringTools.startsWith(name, topic(currentCode, ''))) return;
    final box = name.substr(topic(currentCode, '').length);
    if (StringTools.trim(payload) == '') return;

    var message:Dynamic = null;
    try
      message = Json.parse(payload)
    catch (e)
      return;
    if (message == null || !Reflect.isObject(message)) return;

    if (box == 'r')
    {
      roomLock.acquire();
      final shouldJoin = role == 'joining' && !joinSent;
      if (shouldJoin) joinSent = true;
      final joinName = myName;
      roomLock.release();
      if (shouldJoin) publish(topic(currentCode, 'h'), Json.stringify({t: '_join', f: myId, name: joinName}), false);
      return;
    }

    final from = OnlineProtocol.readString(message, 'f');
    final type = OnlineProtocol.readString(message, 't');
    if (from == '' || from == myId) return;

    roomLock.acquire();
    final currentRole = role;
    final currentPeer = peerId;
    roomLock.release();

    switch (type)
    {
      case '_join':
        if (currentRole != 'host' || box != 'h') return;
        final guestName = OnlineProtocol.cleanName(OnlineProtocol.readString(message, 'name'));
        if (currentPeer != '' && currentPeer != from)
        {
          publish(topic(currentCode, from), Json.stringify({t: '_full', f: myId}), false);
          return;
        }
        roomLock.acquire();
        peerId = from;
        peerAlive = Timer.stamp();
        final hostName = myName;
        roomLock.release();
        publish(topic(currentCode, from), Json.stringify({t: '_accept', f: myId, name: hostName}), false);
        if (currentPeer != from) inbox.add({t: 'peer_joined', name: guestName});
      case '_accept':
        if (currentRole != 'joining' || box != myId) return;
        roomLock.acquire();
        role = 'guest';
        peerId = from;
        peerAlive = Timer.stamp();
        roomLock.release();
        inbox.add({t: 'joined', code: currentCode, peer: OnlineProtocol.cleanName(OnlineProtocol.readString(message, 'name'))});
      case '_full':
        if (currentRole != 'joining' || box != myId) return;
        roomLock.acquire();
        role = '';
        code = '';
        roomLock.release();
        inbox.add({t: 'error', reason: 'Room is full.'});
      default:
        if (from != currentPeer) return;
        roomLock.acquire();
        peerAlive = Timer.stamp();
        roomLock.release();
        if (type == '_bye') peerLeft('left');
        else if (type == '_m')
        {
          final inner:Dynamic = Reflect.field(message, 'm');
          if (inner != null && Reflect.isObject(inner) && Std.isOfType(Reflect.field(inner, 't'), String)) inbox.add(inner);
        }
    }
  }

  function subscribe(name:String):Bool
  {
    final body = new BytesBuffer();
    packetId = packetId % 65535 + 1;
    body.addByte(packetId >> 8);
    body.addByte(packetId & 0xFF);
    writeString(body, name);
    body.addByte(0);
    return safeWrite(0x82, body.getBytes());
  }

  function publish(name:String, payload:String, retain:Bool):Bool
  {
    final body = new BytesBuffer();
    writeString(body, name);
    body.add(Bytes.ofString(payload));
    return safeWrite(retain ? 0x31 : 0x30, body.getBytes());
  }

  function safeWrite(header:Int, body:Bytes):Bool
  {
    try
    {
      writePacket(header, body);
      return true;
    }
    catch (e)
    {
      fail('Connection lost');
      return false;
    }
  }

  function writePacket(header:Int, body:Bytes):Void
  {
    final target:Null<Socket> = socket;
    if (target == null) throw 'closed';
    final packet = new BytesBuffer();
    packet.addByte(header);
    var length = body.length;
    do
    {
      var digit = length % 128;
      length = Std.int(length / 128);
      if (length > 0) digit |= 0x80;
      packet.addByte(digit);
    }
    while (length > 0);
    packet.add(body);
    final bytes = packet.getBytes();
    writeLock.acquire();
    try
    {
      target.output.writeFullBytes(bytes, 0, bytes.length);
      target.output.flush();
    }
    catch (e)
    {
      writeLock.release();
      throw e;
    }
    writeLock.release();
  }

  static function writeString(buffer:BytesBuffer, text:String):Void
  {
    final bytes = Bytes.ofString(text);
    buffer.addByte(bytes.length >> 8);
    buffer.addByte(bytes.length & 0xFF);
    buffer.add(bytes);
  }

  static function readPacket(input:Input):{type:Int, body:Bytes}
  {
    final type = input.readByte();
    var length = 0;
    var multiplier = 1;
    var digit = 0;
    do
    {
      digit = input.readByte();
      length += (digit & 0x7F) * multiplier;
      multiplier *= 128;
      if (multiplier > 128 * 128 * 128 * 128) throw 'bad packet';
    }
    while ((digit & 0x80) != 0);
    if (length > 1024 * 1024) throw 'packet too big';
    return {type: type, body: length == 0 ? Bytes.alloc(0) : input.read(length)};
  }
}
