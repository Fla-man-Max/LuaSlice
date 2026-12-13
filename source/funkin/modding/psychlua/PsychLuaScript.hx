package funkin.modding.psychlua;

#if FEATURE_PSYCH_LUA
import hxluajit.Lua;
import hxluajit.LuaL;
import hxluajit.Types.Lua_State;
import haxe.io.Bytes;
import funkin.modding.psychlua.PsychLuaConvert as Convert;

typedef PsychLuaScript = PsychLuaScriptImpl;

@:native('funkin.modding.psychlua.PsychLuaScript')
private final class PsychLuaScriptImpl
{
  public static inline var CONTINUE = '##PSYCHLUA_FUNCTIONCONTINUE';
  public static inline var STOP = '##PSYCHLUA_FUNCTIONSTOP';
  public static inline var STOP_LUA = '##PSYCHLUA_FUNCTIONSTOPLUA';
  public static inline var STOP_ALL = '##PSYCHLUA_FUNCTIONSTOPALL';
  public static inline var STOP_HSCRIPT = '##PSYCHLUA_FUNCTIONSTOPHSCRIPT';
  static var nextId:Int = 0;
  static final instances:Map<Int, PsychLuaScript> = [];
  final callbacks:Map<String, Dynamic> = [];
  final callbackBindings:Map<String, Array<{callback:Dynamic, previous:Dynamic, previousRef:Int, installedRef:Int, source:Null<PsychLuaHScript>, global:Bool}>> = [];
  public final id:Int;
  public final path:String;
  public final root:String;
  public final host:PsychLuaHost;
  @:unreflective
  public var lua(default, null):cpp.RawPointer<Lua_State>;
  public var closed:Bool = false;
  public var depth(default, null):Int = 0;
  public var api:PsychLuaAPI;
  var destroying:Bool = false;
  var destroyRequested:Bool = false;
  public var isDisposed(get, never):Bool;
  final reported:Map<String, Bool> = [];

  public function new(host:PsychLuaHost, path:String, root:String)
  {
    this.host = host;
    this.path = path;
    this.root = root;
    id = ++nextId;
    lua = LuaL.newstate();
    if (lua == null) throw 'Could not create Lua state for $path';
    try initialize()
    catch (error:Dynamic)
    {
      closed = true;
      destroy();
      throw error;
    }
  }

  function get_isDisposed():Bool { return lua == null; }

  function initialize():Void
  {
    luaslice.lua.LuaRuntime.openLibraries(lua);
    instances.set(id, this);
    if (!execute("function __psychWrap(fn) return function(...) local ok, value = fn(...) if not ok then error(value, 2) end return value end end; function __psychTraceback(message) return debug.traceback(tostring(message), 2) end; unpack = unpack or table.unpack; math.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end", '@bridge'))
      throw 'Could not initialize Psych Lua bridge';
    PsychLuaAPI.register(this);
    host.installGlobalCallbacks(this);
    set('Function_Continue', CONTINUE);
    set('Function_Stop', STOP);
    set('Function_StopLua', STOP_LUA);
    set('Function_StopAll', STOP_ALL);
    set('Function_StopHScript', STOP_HSCRIPT);
    set('version', '1.0.4');
    set('vSliceVersion', lime.app.Application.current.meta.get('version'));
    set('luaSliceVersion', funkin.util.Constants.LUASLICE_VERSION);
    set('scriptName', path);
    set('modFolder', root);
    set('luaDebugMode', false);
    set('luaDeprecatedWarnings', true);
    set('__psychModulePath', root + '/?.luap;' + root + '/?/init.luap;' + root + '/?.lua;' + root + '/?/init.lua');
    execute("package.path = __psychModulePath .. ';' .. package.path", '@module-path');
    host.updateGlobals(this);
  }

  public function register(name:String, callback:Dynamic):Void
  {
    if (closed || lua == null) throw 'Cannot register a callback on a closed script: $path';
    final top = Lua.gettop(lua);
    callbacks.set(name, callback);
    try
    {
      Lua.getglobal(lua, '__psychWrap');
      Lua.pushnumber(lua, id);
      Lua.pushstring(lua, name);
      Lua.pushcclosure(lua, cpp.Callable.fromStaticFunction(dispatchCallback), 2);
      if (Lua.pcall(lua, 1, 1, 0) != Lua.OK) throw 'Could not register Lua callback: $name';
      Lua.setglobal(lua, name);
    }
    catch (error:Dynamic)
    {
      Lua.settop(lua, top);
      callbacks.remove(name);
      throw error;
    }
    Lua.settop(lua, top);
  }

  public function hasCallback(name:String):Bool return callbacks.exists(name);

  public function registerGlobalCallback(name:String, callback:Dynamic):Void
  {
    registerOwnedCallback(name, callback, null, true);
  }

  public function removeGlobalCallback(name:String, expected:Dynamic):Void
  {
    if (closed || lua == null) return;
    final bindings = callbackBindings.get(name);
    if (bindings == null) return;
    for (binding in bindings.copy()) if (binding.global && binding.callback == expected) removeBinding(name, binding);
  }

  public function registerOwnedCallback(name:String, callback:Dynamic, source:Null<PsychLuaHScript>, global:Bool = false):Void
  {
    if (closed || lua == null || source?.isDisposed == true) return;
    var bindings = callbackBindings.get(name);
    if (bindings == null) { bindings = []; callbackBindings.set(name, bindings); }
    if (global) for (binding in bindings.copy()) if (binding.global) removeBinding(name, binding);
    final previous = callbacks.get(name);
    Lua.getglobal(lua, name);
    final previousRef = LuaL.ref(lua, Lua.REGISTRYINDEX);
    try register(name, callback)
    catch (error:Dynamic) { LuaL.unref(lua, Lua.REGISTRYINDEX, previousRef); throw error; }
    Lua.getglobal(lua, name);
    bindings.push({callback: callback, previous: previous, previousRef: previousRef,
      installedRef: LuaL.ref(lua, Lua.REGISTRYINDEX), source: source, global: global});
    callbackBindings.set(name, bindings);
  }

  public function releaseHScriptCallbacks(source:PsychLuaHScript):Void
  {
    if (closed || lua == null) return;
    for (name => bindings in callbackBindings)
      for (binding in bindings.copy()) if (binding.source == source) removeBinding(name, binding);
  }

  function sameBinding(left:Int, right:Int):Bool
  {
    Lua.rawgeti(lua, Lua.REGISTRYINDEX, left);
    Lua.rawgeti(lua, Lua.REGISTRYINDEX, right);
    final same = Lua.rawequal(lua, -1, -2) != 0;
    Lua.pop(lua, 2);
    return same;
  }

  function removeBinding(name:String, binding:{callback:Dynamic, previous:Dynamic, previousRef:Int, installedRef:Int, source:Null<PsychLuaHScript>, global:Bool}):Void
  {
    final bindings = callbackBindings.get(name);
    if (bindings == null) return;
    final index = bindings.indexOf(binding);
    if (index == -1) return;
    if (index + 1 < bindings.length)
    {
      final next = bindings[index + 1];
      if (sameBinding(next.previousRef, binding.installedRef))
      {
        LuaL.unref(lua, Lua.REGISTRYINDEX, next.previousRef);
        Lua.rawgeti(lua, Lua.REGISTRYINDEX, binding.previousRef);
        next.previousRef = LuaL.ref(lua, Lua.REGISTRYINDEX);
      }
      if (next.previous == binding.callback) next.previous = binding.previous;
    }
    Lua.getglobal(lua, name);
    Lua.rawgeti(lua, Lua.REGISTRYINDEX, binding.installedRef);
    final current = Lua.rawequal(lua, -1, -2) != 0;
    Lua.pop(lua, 2);
    if (current)
    {
      Lua.rawgeti(lua, Lua.REGISTRYINDEX, binding.previousRef);
      Lua.setglobal(lua, name);
    }
    if (callbacks.get(name) == binding.callback)
    {
      if (binding.previous == null) callbacks.remove(name);
      else callbacks.set(name, binding.previous);
    }
    bindings.splice(index, 1);
    LuaL.unref(lua, Lua.REGISTRYINDEX, binding.previousRef);
    LuaL.unref(lua, Lua.REGISTRYINDEX, binding.installedRef);
  }

  @:unreflective
  static function dispatchCallback(state:cpp.RawPointer<Lua_State>):Int
  {
    var top = Lua.gettop(state);
    try
    {
      var owner = instances.get(Std.int(Lua.tonumber(state, Lua.upvalueindex(1))));
      var name = Std.string(Lua.tostring(state, Lua.upvalueindex(2)));
      if (owner == null || owner.closed) throw 'Script is closed';
      var callback = owner.callbacks.get(name);
      if (callback == null) throw 'Callback not found: $name';
      var args:Array<Dynamic> = [];
      for (index in 1...(top + 1)) args.push(Convert.fromLua(state, index));
      var result = Reflect.callMethod(null, callback, args);
      Lua.pushboolean(state, 1);
      Convert.toLua(state, result);
      return 2;
    }
    catch (error:Dynamic)
    {
      Lua.settop(state, top);
      Lua.pushboolean(state, 0);
      Lua.pushstring(state, Std.string(error));
      return 2;
    }
  }

  public function compile(source:String):Bool
  {
    if (closed || lua == null || source == null) return false;
    if (source.length > 0 && source.charCodeAt(0) == 0xFEFF) source = source.substr(1);
    var top = Lua.gettop(lua);
    var result = LuaL.loadbuffer(lua, source, Bytes.ofString(source).length, '@' + path);
    if (result != Lua.OK) report('parse', Std.string(Lua.tostring(lua, -1)));
    Lua.settop(lua, top);
    return result == Lua.OK;
  }

  public function execute(source:String, label:String):Bool
  {
    if (closed || lua == null || source == null) return false;
    if (source.length > 0 && source.charCodeAt(0) == 0xFEFF) source = source.substr(1);
    var top = Lua.gettop(lua);
    depth++;
    var succeeded = false;
    try
    {
      var result = LuaL.loadbuffer(lua, source, Bytes.ofString(source).length, '@' + path + ':' + label);
      if (result == Lua.OK) result = protectedCall(0, 0);
      succeeded = result == Lua.OK;
      if (!succeeded) report(label, Std.string(Lua.tostring(lua, -1)));
    }
    catch (error:Dynamic) report(label, Std.string(error));
    finishInvocation(top);
    return succeeded;
  }

  function protectedCall(arguments:Int, results:Int):Int
  {
    final handler = Lua.gettop(lua) - arguments;
    Lua.getglobal(lua, '__psychTraceback');
    if (Lua.type(lua, -1) != Lua.TFUNCTION)
    {
      Lua.pop(lua, 1);
      return Lua.pcall(lua, arguments, results, 0);
    }
    Lua.insert(lua, handler);
    final status = Lua.pcall(lua, arguments, results, handler);
    Lua.remove(lua, handler);
    return status;
  }

  function finishInvocation(top:Int):Void
  {
    Lua.settop(lua, top);
    depth--;
    if (depth == 0 && !destroying && (destroyRequested || closed)) destroy();
  }

  public function call(name:String, args:Array<Dynamic>):Dynamic
  {
    if (closed || lua == null) return CONTINUE;
    var top = Lua.gettop(lua);
    Lua.getglobal(lua, name);
    if (Lua.type(lua, -1) != Lua.TFUNCTION)
    {
      Lua.settop(lua, top);
      return CONTINUE;
    }
    depth++;
    var started = luaslice.script.ScriptProfiler.enabled ? haxe.Timer.stamp() : 0.0;
    var failed = false;
    var result:Dynamic = CONTINUE;
    try
    {
      for (arg in args) if (!Convert.toLua(lua, arg)) Lua.pushnil(lua);
      var status = protectedCall(args.length, 1);
      if (status == Lua.OK) result = Convert.fromLua(lua, -1);
      else
      {
        failed = true;
        report(name, Std.string(Lua.tostring(lua, -1)));
      }
    }
    catch (error:Dynamic)
    {
      failed = true;
      report(name, Std.string(error));
    }
    if (started != 0) luaslice.script.ScriptProfiler.record(path, name, started, failed);
    finishInvocation(top);
    return result == null ? CONTINUE : result;
  }

  public function set(name:String, value:Dynamic):Void
  {
    if (closed || lua == null) return;
    var top = Lua.gettop(lua);
    try
    {
      if (!Convert.toLua(lua, value)) Lua.pushnil(lua);
      Lua.setglobal(lua, name);
    }
    catch (error:Dynamic)
    {
      Lua.settop(lua, top);
      throw error;
    }
    Lua.settop(lua, top);
  }

  public function get(name:String):Dynamic
  {
    if (closed || lua == null) return null;
    var top = Lua.gettop(lua);
    Lua.getglobal(lua, name);
    try
    {
      var value = Convert.fromLua(lua, -1);
      Lua.settop(lua, top);
      return value;
    }
    catch (error:Dynamic)
    {
      Lua.settop(lua, top);
      throw error;
    }
  }

  public function report(hook:String, message:String):Void
  {
    var session = host.game.diagnosticSession;
    session?.diagnostics.record('error', path, hook + ': ' + message, haxe.Timer.stamp());
    session?.scripts.note('Psych Lua', root, path, 'Error in ' + hook);
    var key = hook + ':' + message;
    if (reported.exists(key)) return;
    reported.set(key, true);
    if (session?.suppressScriptPopups == true)
    {
      trace('[Psych Lua] $path $hook: $message');
      return;
    }
    try host.report('[Psych Lua/LuaJIT][$root][$path][$hook] $message')
    catch (error:Dynamic) trace('[Psych Lua] $path $hook: $message (error display failed: $error)');
  }

  public function destroy():Void
  {
    if (lua == null || destroying) return;
    if (depth != 0) { closed = true; destroyRequested = true; return; }
    destroying = true;
    if (!closed) call('onDestroy', []);
    closed = true;
    try host.releaseOwned(this)
    catch (error:Dynamic) report('cleanup', 'Owned resource cleanup failed: ' + Std.string(error));
    try api?.destroy()
    catch (error:Dynamic) report('cleanup', 'API cleanup failed: ' + Std.string(error));
    api = null;
    callbacks.clear();
    callbackBindings.clear();
    instances.remove(id);
    Lua.close(lua);
    lua = null;
  }
}
#end
