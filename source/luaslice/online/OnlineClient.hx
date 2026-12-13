package luaslice.online;

import haxe.Timer;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;

class OnlineClient
{
  public static inline final TIMEOUT_SECONDS:Float = 10;

  public var connected(default, null):Bool = false;
  public var closed(default, null):Bool = false;
  public var closeReason(default, null):String = '';

  var socket:Null<Socket> = null;
  var inbox:Deque<Dynamic> = new Deque<Dynamic>();
  var mutex:Mutex = new Mutex();
  var lastHeard:Float = 0;

  public function new() {}

  public function connect(host:String, port:Int):Void
  {
    lastHeard = Timer.stamp();
    Thread.create(() -> run(host, port));
  }

  function run(host:String, port:Int):Void
  {
    final client = open(host, port);
    if (client == null) return;

    inbox.add({t: '_connected'});
    try
    {
      while (true)
      {
        final line = client.input.readLine();
        lastHeard = Timer.stamp();
        final message = OnlineProtocol.decode(line);
        if (message != null) inbox.add(message);
      }
    }
    catch (e) {}
    fail('Connection lost');
  }

  function open(host:String, port:Int):Null<Socket>
  {
    final client = new Socket();
    try
    {
      client.connect(new Host(host), port);
      client.setFastSend(true);
    }
    catch (e)
    {
      fail('Could not connect to ${host}:${port}');
      try
        client.close()
      catch (_) {}
      return null;
    }

    mutex.acquire();
    final cancelled = closed;
    if (!cancelled)
    {
      socket = client;
      connected = true;
      lastHeard = Timer.stamp();
    }
    mutex.release();
    if (cancelled)
    {
      try
        client.close()
      catch (_) {}
      return null;
    }
    return client;
  }

  public function send(message:Dynamic):Bool
  {
    mutex.acquire();
    final target = closed ? null : socket;
    mutex.release();
    if (target == null) return false;
    try
    {
      target.output.writeString(OnlineProtocol.encode(message));
      target.output.flush();
      return true;
    }
    catch (e)
    {
      fail('Connection lost');
      return false;
    }
  }

  public function poll():Array<Dynamic>
  {
    if (connected && !closed && Timer.stamp() - lastHeard > TIMEOUT_SECONDS) fail('Connection timed out');
    final messages:Array<Dynamic> = [];
    var message:Null<Dynamic> = inbox.pop(false);
    while (message != null)
    {
      messages.push(message);
      message = inbox.pop(false);
    }
    return messages;
  }

  public function close(reason:String = 'left'):Void
  {
    shutdown(reason, false);
  }

  function fail(reason:String):Void
  {
    shutdown(reason, true);
  }

  function shutdown(reason:String, notify:Bool):Void
  {
    mutex.acquire();
    final wasClosed = closed;
    closed = true;
    final target = socket;
    socket = null;
    if (!wasClosed) closeReason = reason;
    mutex.release();
    if (wasClosed) return;
    if (notify) inbox.add({t: '_closed', reason: reason});
    if (target != null)
    {
      try
        target.shutdown(true, true)
      catch (_) {}
      try
        target.close()
      catch (_) {}
    }
  }
}
