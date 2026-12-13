package luaslice.online;

import haxe.Json;
import haxe.io.Bytes;
import haxe.crypto.Md5;

typedef OnlineFiles =
{
  version:String,
  chart:String,
  audio:String,
  scripts:String
}

typedef OnlineAddress =
{
  host:String,
  port:Int
}

class OnlineProtocol
{
  public static inline final DEFAULT_PORT:Int = 7777;
  public static inline final DEFAULT_ADDRESS:String = '127.0.0.1:7777';
  public static inline final MAX_NAME_LENGTH:Int = 20;
  public static inline final PUBLIC_SERVER:String = 'public';
  public static inline final PUBLIC_HOST:String = 'broker.hivemq.com';
  public static inline final PUBLIC_PORT:Int = 1883;

  public static function encode(message:Dynamic):String
  {
    return Json.stringify(message) + '\n';
  }

  public static function decode(line:Null<String>):Null<Dynamic>
  {
    if (line == null) return null;
    final text = StringTools.trim(line);
    if (text == '') return null;
    try
    {
      final message:Dynamic = Json.parse(text);
      if (message == null || !Reflect.isObject(message) || !Std.isOfType(Reflect.field(message, 't'), String)) return null;
      return message;
    }
    catch (e)
    {
      return null;
    }
  }

  public static function normalizeRoomCode(code:Null<String>):String
  {
    return code == null ? '' : StringTools.trim(code).toUpperCase();
  }

  public static function isValidRoomCode(code:Null<String>):Bool
  {
    return code != null && ~/^[A-Z0-9]{6}$/.match(code);
  }

  public static function cleanName(name:Null<String>):String
  {
    final text = name == null ? '' : StringTools.trim(~/[\r\n\t]/g.replace(name, ''));
    return text == '' ? 'Player' : text.substr(0, MAX_NAME_LENGTH);
  }

  public static function parseAddress(text:Null<String>):Null<OnlineAddress>
  {
    var value = text == null ? '' : StringTools.trim(text);
    if (value == '') value = DEFAULT_ADDRESS;
    if (StringTools.startsWith(value.toLowerCase(), 'tcp://')) value = value.substr(6);
    final colon = value.lastIndexOf(':');
    if (colon < 0) return {host: value, port: DEFAULT_PORT};
    final host = value.substr(0, colon);
    final portText = value.substr(colon + 1);
    if (host == '' || !~/^[0-9]{1,5}$/.match(portText)) return null;
    final port = Std.parseInt(portText);
    if (port == null || port < 1 || port > 65535) return null;
    return {host: host, port: port};
  }

  public static function parseServer(text:Null<String>):Null<{host:String, port:Int, publicServer:Bool}>
  {
    final value = text == null ? '' : StringTools.trim(text);
    final lower = value.toLowerCase();
    if (lower == '' || lower == PUBLIC_SERVER) return {host: PUBLIC_HOST, port: PUBLIC_PORT, publicServer: true};
    if (StringTools.startsWith(lower, 'mqtt://'))
    {
      final rest = value.substr(7);
      final parsed = parseAddress(rest);
      if (parsed == null || rest == '') return null;
      return {host: parsed.host, port: rest.indexOf(':') < 0 ? PUBLIC_PORT : parsed.port, publicServer: true};
    }
    final parsed = parseAddress(value);
    return parsed == null ? null : {host: parsed.host, port: parsed.port, publicServer: false};
  }

  public static function hashBytes(bytes:Null<Bytes>):String
  {
    return bytes == null ? 'missing' : Md5.make(bytes).toHex();
  }

  public static function hashText(text:Null<String>):String
  {
    return text == null ? 'missing' : Md5.encode(text);
  }

  public static function hashList(hashes:Array<String>):String
  {
    return hashes.length == 0 ? 'none' : Md5.encode(hashes.join('|'));
  }

  public static function compareFiles(mine:Null<OnlineFiles>, theirs:Null<OnlineFiles>):Array<String>
  {
    if (mine == null || theirs == null) return ['song files'];
    final differences:Array<String> = [];
    if (mine.version != theirs.version) differences.push('LuaSlice version (you: ${mine.version}, them: ${theirs.version})');
    if (mine.chart != theirs.chart) differences.push(mine.chart == 'missing' || theirs.chart == 'missing' ? 'chart (missing on one side)' : 'chart');
    if (mine.audio != theirs.audio) differences.push(mine.audio == 'missing' || theirs.audio == 'missing' ? 'song audio (missing on one side)' : 'song audio');
    if (mine.scripts != theirs.scripts) differences.push('song Lua scripts');
    return differences;
  }

  public static function readFiles(value:Dynamic):Null<OnlineFiles>
  {
    if (value == null || !Reflect.isObject(value)) return null;
    return {
      version: Std.string(Reflect.field(value, 'version')),
      chart: Std.string(Reflect.field(value, 'chart')),
      audio: Std.string(Reflect.field(value, 'audio')),
      scripts: Std.string(Reflect.field(value, 'scripts'))
    };
  }

  public static function decideWinner(myScore:Int, myDied:Bool, peerScore:Int, peerDied:Bool, peerQuit:Bool):Int
  {
    if (peerQuit) return 1;
    if (myDied != peerDied) return myDied ? -1 : 1;
    if (myScore == peerScore) return 0;
    return myScore > peerScore ? 1 : -1;
  }

  public static function accuracy(hit:Int, missed:Int):Float
  {
    final total = hit + missed;
    return total <= 0 ? 100 : Math.round(hit / total * 10000) / 100;
  }

  public static function readInt(message:Dynamic, field:String):Int
  {
    final value:Dynamic = Reflect.field(message, field);
    return Std.isOfType(value, Int) ? value : (Std.isOfType(value, Float) ? Std.int(value) : 0);
  }

  public static function readFloat(message:Dynamic, field:String):Float
  {
    final value:Dynamic = Reflect.field(message, field);
    return Std.isOfType(value, Float) || Std.isOfType(value, Int) ? value : 0;
  }

  public static function readString(message:Dynamic, field:String):String
  {
    final value:Dynamic = Reflect.field(message, field);
    return value == null ? '' : Std.string(value);
  }

  public static function readBool(message:Dynamic, field:String):Bool
  {
    return Reflect.field(message, field) == true;
  }
}
