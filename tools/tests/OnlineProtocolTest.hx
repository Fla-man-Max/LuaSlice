import haxe.Timer;
import haxe.io.Bytes;
import luaslice.online.OnlineClient;
import luaslice.online.OnlinePublicClient;
import luaslice.online.OnlineProtocol;

class OnlineProtocolTest
{
  static var checks:Int = 0;

  static function expect(value:Bool, label:String):Void
  {
    if (!value) throw 'FAILED: ' + label;
    checks++;
  }

  static function main():Void
  {
    protocol();
    servers();
    final port = Sys.getEnv('LUASLICE_TEST_PORT');
    if (port != null && port != '') sockets(Std.parseInt(port));
    else Sys.println('Skipped socket test: set LUASLICE_TEST_PORT to a running relay port.');
    if (Sys.getEnv('LUASLICE_TEST_PUBLIC') == '1') publicServer();
    else Sys.println('Skipped public server test: set LUASLICE_TEST_PUBLIC=1.');
    Sys.println('OnlineProtocolTest passed: ${checks} checks');
  }

  static function servers():Void
  {
    final pub = OnlineProtocol.parseServer('');
    expect(pub != null && pub.publicServer && pub.host == OnlineProtocol.PUBLIC_HOST && pub.port == 1883, 'empty server is public');
    final named = OnlineProtocol.parseServer(' Public ');
    expect(named != null && named.publicServer, 'public keyword');
    final custom = OnlineProtocol.parseServer('mqtt://broker.emqx.io');
    expect(custom != null && custom.publicServer && custom.host == 'broker.emqx.io' && custom.port == 1883, 'custom public broker');
    final customPort = OnlineProtocol.parseServer('mqtt://example.org:8883');
    expect(customPort != null && customPort.port == 8883, 'custom public broker port');
    final relay = OnlineProtocol.parseServer('192.168.1.20:25565');
    expect(relay != null && !relay.publicServer && relay.port == 25565, 'own relay');
    expect(OnlineProtocol.parseServer('host:abc') == null, 'bad server');
  }

  static function publicServer():Void
  {
    final host = new OnlinePublicClient();
    host.connect(OnlineProtocol.PUBLIC_HOST, OnlineProtocol.PUBLIC_PORT);
    waitFor(host, '_connected', 15);
    host.send({t: 'create', name: 'Host'});
    final code:String = waitFor(host, 'created').code;
    expect(OnlineProtocol.isValidRoomCode(code), 'public room code');

    final guest = new OnlinePublicClient();
    guest.connect(OnlineProtocol.PUBLIC_HOST, OnlineProtocol.PUBLIC_PORT);
    waitFor(guest, '_connected', 15);
    guest.send({t: 'join', code: 'ZZZZZ9', name: 'Guest'});
    expect(waitFor(guest, 'error', 15).reason == 'Room not found.', 'public wrong code');
    guest.send({t: 'join', code: code, name: 'Guest'});
    expect(waitFor(guest, 'joined', 15).peer == 'Host', 'public guest joined');
    expect(waitFor(host, 'peer_joined', 15).name == 'Guest', 'public host told');

    final third = new OnlinePublicClient();
    third.connect(OnlineProtocol.PUBLIC_HOST, OnlineProtocol.PUBLIC_PORT);
    waitFor(third, '_connected', 15);
    third.send({t: 'join', code: code, name: 'Third'});
    expect(waitFor(third, 'error', 15).reason == 'Room is full.', 'public full room');
    third.close();

    host.send({t: 'stats', score: 777, accuracy: 88.5, combo: 3, misses: 4, health: 1});
    final stats = waitFor(guest, 'stats', 15);
    expect(stats.score == 777 && stats.accuracy == 88.5 && stats.misses == 4, 'public stats forwarded');
    guest.send({t: 'ready', ready: true});
    expect(waitFor(host, 'ready', 15).ready == true, 'public ready forwarded');

    guest.close();
    expect(waitFor(host, 'peer_left', 15).reason == 'left', 'public leave reported');
    host.close();
  }

  static function protocol():Void
  {
    final line = OnlineProtocol.encode({t: 'stats', score: 1500, accuracy: 97.5});
    expect(StringTools.endsWith(line, '\n'), 'encode ends with newline');
    expect(line.indexOf('\n') == line.length - 1, 'encode is one line');
    final back = OnlineProtocol.decode(line);
    expect(back != null && back.t == 'stats' && back.score == 1500 && back.accuracy == 97.5, 'decode round trip');
    expect(OnlineProtocol.decode('not json') == null, 'bad json');
    expect(OnlineProtocol.decode('{"score":1}') == null, 'missing type');
    expect(OnlineProtocol.decode('[1,2]') == null, 'array rejected');
    expect(OnlineProtocol.decode('') == null, 'empty line');
    expect(OnlineProtocol.decode(null) == null, 'null line');

    expect(OnlineProtocol.isValidRoomCode('ABC123'), 'valid code');
    expect(!OnlineProtocol.isValidRoomCode('abc123'), 'lower case needs normalizing');
    expect(OnlineProtocol.isValidRoomCode(OnlineProtocol.normalizeRoomCode(' abc123 ')), 'normalized code');
    expect(!OnlineProtocol.isValidRoomCode('ABC12'), 'short code');
    expect(!OnlineProtocol.isValidRoomCode('ABC1234'), 'long code');
    expect(!OnlineProtocol.isValidRoomCode('ABC-12'), 'symbol code');
    expect(!OnlineProtocol.isValidRoomCode(null), 'null code');

    expect(OnlineProtocol.cleanName('  ') == 'Player', 'empty name');
    expect(OnlineProtocol.cleanName('A very very long player name').length == 20, 'name cut');
    expect(OnlineProtocol.cleanName('Bo\nb') == 'Bob', 'name newline removed');

    final a = OnlineProtocol.parseAddress('example.com:1234');
    expect(a != null && a.host == 'example.com' && a.port == 1234, 'address with port');
    final b = OnlineProtocol.parseAddress('192.168.1.20');
    expect(b != null && b.host == '192.168.1.20' && b.port == 7777, 'address default port');
    final c = OnlineProtocol.parseAddress('');
    expect(c != null && c.host == '127.0.0.1' && c.port == 7777, 'empty address');
    expect(OnlineProtocol.parseAddress('host:99999') == null, 'port too big');
    expect(OnlineProtocol.parseAddress('host:abc') == null, 'port not number');
    expect(OnlineProtocol.parseAddress(':80') == null, 'no host');

    expect(OnlineProtocol.hashText('abc') == '900150983cd24fb0d6963f7d28e17f72', 'md5 text');
    expect(OnlineProtocol.hashBytes(Bytes.ofString('abc')) == '900150983cd24fb0d6963f7d28e17f72', 'md5 bytes');
    expect(OnlineProtocol.hashBytes(null) == 'missing', 'missing bytes');
    expect(OnlineProtocol.hashList([]) == 'none', 'no scripts');
    expect(OnlineProtocol.hashList(['a', 'b']) != OnlineProtocol.hashList(['b', 'a']), 'script order matters');

    final mine = {version: 'v1', chart: 'c', audio: 'a', scripts: 's'};
    expect(OnlineProtocol.compareFiles(mine, {version: 'v1', chart: 'c', audio: 'a', scripts: 's'}).length == 0, 'same files');
    final diff = OnlineProtocol.compareFiles(mine, {version: 'v2', chart: 'x', audio: 'missing', scripts: 'y'});
    expect(diff.length == 4, 'all files differ');
    expect(diff[2].indexOf('missing') >= 0, 'missing audio named');
    expect(OnlineProtocol.compareFiles(mine, null).length == 1, 'no peer files');
    final read = OnlineProtocol.readFiles(haxe.Json.parse(haxe.Json.stringify(mine)));
    expect(OnlineProtocol.compareFiles(mine, read).length == 0, 'files survive json');

    expect(OnlineProtocol.decideWinner(100, false, 200, false, false) == -1, 'lower score loses');
    expect(OnlineProtocol.decideWinner(300, false, 200, false, false) == 1, 'higher score wins');
    expect(OnlineProtocol.decideWinner(200, false, 200, false, false) == 0, 'draw');
    expect(OnlineProtocol.decideWinner(900, true, 100, false, false) == -1, 'dying loses');
    expect(OnlineProtocol.decideWinner(100, false, 900, true, false) == 1, 'opponent died');
    expect(OnlineProtocol.decideWinner(0, true, 900, false, true) == 1, 'opponent quit');

    expect(OnlineProtocol.accuracy(0, 0) == 100, 'no notes accuracy');
    expect(OnlineProtocol.accuracy(3, 1) == 75, 'accuracy');
    expect(OnlineProtocol.readInt({score: 12.0}, 'score') == 12, 'read float as int');
    expect(OnlineProtocol.readInt({}, 'score') == 0, 'read missing int');
  }

  static function waitFor(client:OnlineClient, type:String, seconds:Float = 5):Dynamic
  {
    final started = Timer.stamp();
    while (Timer.stamp() - started < seconds)
    {
      for (message in client.poll())
      {
        if (message.t == type) return message;
        if (message.t == '_closed' && type != '_closed') throw 'FAILED: closed while waiting for ${type}: ${message.reason}';
      }
      Sys.sleep(0.01);
    }
    throw 'FAILED: timed out waiting for ${type}';
  }

  static function sockets(port:Int):Void
  {
    final host = new OnlineClient();
    host.connect('127.0.0.1', port);
    waitFor(host, '_connected');
    expect(host.connected, 'host connected');
    host.send({t: 'create', name: 'Host'});
    final created = waitFor(host, 'created');
    final code:String = created.code;
    expect(OnlineProtocol.isValidRoomCode(code), 'server code valid');

    final guest = new OnlineClient();
    guest.connect('127.0.0.1', port);
    waitFor(guest, '_connected');
    guest.send({t: 'join', code: 'ZZZZZ9', name: 'Guest'});
    expect(waitFor(guest, 'error').reason == 'Room not found.', 'wrong code rejected');
    guest.send({t: 'join', code: code.toLowerCase(), name: 'Guest'});
    expect(waitFor(guest, 'joined').peer == 'Host', 'guest joined');
    expect(waitFor(host, 'peer_joined').name == 'Guest', 'host told about guest');

    final third = new OnlineClient();
    third.connect('127.0.0.1', port);
    waitFor(third, '_connected');
    third.send({t: 'join', code: code, name: 'Third'});
    expect(waitFor(third, 'error').reason == 'Room is full.', 'full room rejected');
    third.close();

    host.send({t: 'stats', score: 4321, accuracy: 99.5, combo: 7, misses: 2, health: 1.25});
    final stats = waitFor(guest, 'stats');
    expect(stats.score == 4321 && stats.accuracy == 99.5 && stats.combo == 7 && stats.misses == 2, 'stats forwarded');
    guest.send({t: 'final', score: 5000, died: false});
    expect(waitFor(host, 'final').score == 5000, 'final forwarded');

    guest.close();
    expect(!guest.send({t: 'stats'}), 'closed client cannot send');
    expect(waitFor(host, 'peer_left').reason == 'disconnected', 'disconnect reported');
    host.close();

    final dead = new OnlineClient();
    dead.connect('127.0.0.1', 1);
    final closed = waitFor(dead, '_closed');
    expect(StringTools.startsWith(closed.reason, 'Could not connect'), 'refused connection reported');
  }
}
