package funkin.util.plugins;

import funkin.assets.FunkinBitmapFrontend;
import funkin.play.PlayState;
import funkin.util.DateUtil;
import funkin.util.MemoryUtil;

/**
 * Records how the game performs into `perf-logs/`, one JSON object per line, for
 * `tools/optimizer/optimize.py perf`.
 *
 * It only runs when the game is started with `--perf-log`. Otherwise nothing is created, and the
 * calls the asset loader makes into this class return immediately.
 *
 * Recorded: one summary a second, every slow frame with what was loaded during it, and which textures
 * are in memory.
 *
 * Loading is seen in two places. `loaded` times the files that `funkin.assets.Assets` makes the game
 * wait for. Code can also load through OpenFL or Flixel directly, as the `funkin.Assets` layer for
 * mods does; images that arrive that way are still seen by `textureAdded`, without a time.
 */
@:nullSafety
class PerfRecorderPlugin
{
  static final ARGUMENT:String = '--perf-log';
  static final FOLDER:String = 'perf-logs';
  static final TEXTURE_SECONDS:Float = 5;
  static final BYTES_PER_MB:Float = 1048576;

  /**
   * A frame is slow when it takes this many times longer than one at the target frame rate.
   */
  static final SPIKE_FACTOR:Float = 2.5;

  static final MINIMUM_SPIKE_MS:Float = 33.4;

  /**
   * Targets above this, as with an unlocked frame rate, do not make the slow frame limit stricter.
   */
  static final HIGHEST_TARGET:Int = 144;

  public static var isRecording(get, never):Bool;

  static function get_isRecording():Bool
  {
    return instance != null;
  }

  static var instance:Null<PerfRecorderPlugin> = null;

  /**
   * Starts recording if the game was asked to.
   */
  public static function initialize():Void
  {
    #if sys
    if (instance != null || Sys.args().indexOf(ARGUMENT) < 0) return;
    try
    {
      instance = new PerfRecorderPlugin();
    }
    catch (error:Dynamic)
    {
      trace('[PERF] Could not start recording: $error');
    }
    #end
  }

  /**
   * @return A starting point to hand to `loaded`, or 0 when not recording.
   */
  public static function startLoad():Float
  {
    return instance == null ? 0 : haxe.Timer.stamp();
  }

  /**
   * Notes that the game stopped to load a file.
   *
   * @param kind `image`, `sound` or `bytes`.
   */
  public static function loaded(kind:String, path:String, started:Float):Void
  {
    #if sys
    instance?.addLoad(kind, path, (haxe.Timer.stamp() - started) * 1000);
    #end
  }

  /**
   * Notes that a new texture entered memory. Generated ones, such as text and solid colors, are left
   * out: only images from files are recorded.
   */
  public static function textureAdded(key:String):Void
  {
    #if sys
    if (instance == null || key.indexOf('/') < 0) return;
    var lower:String = key.toLowerCase();
    if (lower.indexOf('.png') < 0 && lower.indexOf('.jpg') < 0 && lower.indexOf('.astc') < 0) return;
    instance?.addTexture(key);
    #end
  }

  #if sys
  var output:sys.io.FileOutput;
  var startTime:Float;
  var lastFrame:Float;
  var secondStart:Float;
  var lastTextures:Float;
  var frameTimes:Array<Float> = [];
  var frameLoads:Array<Dynamic> = [];
  var screen:String = '';
  var targetFps:Int;
  var spikeMs:Float;
  var focused:Bool = true;
  var closed:Bool = false;

  function new()
  {
    funkin.util.FileUtil.createDirIfNotExists(FOLDER);
    output = sys.io.File.write('$FOLDER/perf-${DateUtil.generateTimestamp()}.jsonl', false);
    startTime = secondStart = lastFrame = haxe.Timer.stamp();
    lastTextures = 0;

    targetFps = Std.int(Math.max(30, Math.min(HIGHEST_TARGET, FlxG.drawFramerate)));
    spikeMs = Math.max(MINIMUM_SPIKE_MS, SPIKE_FACTOR * 1000 / targetFps);

    write({
      type: 'start',
      version: 1,
      game: Constants.GENERATED_BY,
      renderer: Std.string(FlxG.stage.context3D?.driverInfo ?? ''),
      width: FlxG.stage.window.width,
      height: FlxG.stage.window.height,
      targetFps: targetFps,
      spikeMs: spikeMs
    });

    FlxG.signals.postDraw.add(onFrame);
    // A window in the background is slowed down on purpose, which says nothing about the game.
    FlxG.stage.window.onFocusOut.add(() -> focused = false);
    FlxG.stage.window.onFocusIn.add(() ->
    {
      focused = true;
      restartClock();
    });
    lime.app.Application.current.onExit.add(_ -> close());
    trace('[PERF] Recording into $FOLDER/');
  }

  function restartClock():Void
  {
    lastFrame = secondStart = haxe.Timer.stamp();
    frameTimes.resize(0);
    frameLoads.resize(0);
  }

  function onFrame():Void
  {
    if (closed) return;

    var now:Float = haxe.Timer.stamp();
    var frame:Float = (now - lastFrame) * 1000;
    lastFrame = now;
    if (!focused) return;

    var current:String = screenName();
    if (current != screen)
    {
      screen = current;
      write(describe({type: 'state'}, now));
      // Taken a moment later, once the new screen has loaded what it needs.
      lastTextures = now - TEXTURE_SECONDS + 2;
    }

    frameTimes.push(frame);
    if (frame >= spikeMs) write(describe({type: 'spike', ms: round(frame), loads: frameLoads.copy()}, now));
    frameLoads.resize(0);

    if (now - secondStart >= 1)
    {
      writeSecond(now);
      secondStart = now;
      flush();
    }

    if (now - lastTextures >= TEXTURE_SECONDS)
    {
      lastTextures = now;
      writeTextures(now);
      // Measuring takes a moment of its own, which must not count as a slow frame.
      lastFrame = haxe.Timer.stamp();
    }
  }

  function writeSecond(now:Float):Void
  {
    if (frameTimes.length == 0) return;

    var sorted:Array<Float> = frameTimes.copy();
    sorted.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    var total:Float = 0;
    for (time in sorted)
      total += time;

    write(describe({
      type: 'second',
      frames: sorted.length,
      fps: round(sorted.length / (now - secondStart)),
      avgMs: round(total / sorted.length),
      p95Ms: round(sorted[Std.int((sorted.length - 1) * 0.95)]),
      maxMs: round(sorted[sorted.length - 1]),
      taskMB: MemoryUtil.supportsTaskMem() ? round(MemoryUtil.getTaskMemory() / BYTES_PER_MB) : 0,
      gcMB: MemoryUtil.supportsGCMem() ? round(MemoryUtil.getGCMemory() / BYTES_PER_MB) : 0
    }, now));
    frameTimes.resize(0);
  }

  function writeTextures(now:Float):Void
  {
    var textures:Array<Dynamic> = [];
    var total:Float = 0;
    var cache = FunkinBitmapFrontend.instance.stagedFlxGraphic;
    for (key in cache.keys())
    {
      // Without `reuse`, so that looking does not keep an unused texture alive.
      var graphic = cache.get(key, false);
      if (graphic == null || graphic.bitmap == null) continue;

      var megabytes:Float = graphic.width * graphic.height * 4 / BYTES_PER_MB;
      total += megabytes;
      textures.push({
        key: key,
        width: graphic.width,
        height: graphic.height,
        mb: round(megabytes)
      });
    }
    textures.sort((a, b) -> a.mb > b.mb ? -1 : (a.mb < b.mb ? 1 : 0));

    write(describe({
      type: 'textures',
      count: textures.length,
      totalMB: round(total),
      largest: textures.slice(0, 15)
    }, now));
  }

  function addLoad(kind:String, path:String, milliseconds:Float):Void
  {
    if (closed) return;
    var entry:Dynamic = {kind: kind, path: path, ms: round(milliseconds)};
    frameLoads.push(entry);
    write(describe({
      type: 'load',
      kind: kind,
      path: path,
      ms: round(milliseconds)
    }, haxe.Timer.stamp()));
  }

  function addTexture(path:String):Void
  {
    if (closed) return;
    frameLoads.push({kind: 'texture', path: path});
    write(describe({type: 'texture', path: path}, haxe.Timer.stamp()));
  }

  /**
   * Adds when and where something happened.
   */
  function describe(entry:Dynamic, now:Float):Dynamic
  {
    var song:Null<String> = PlayState.instance?.currentSong?.id;
    var playing:Bool = PlayState.instance != null && song != null && screenName() == 'PlayState' && (FlxG.sound.music?.playing ?? false)
      && Conductor.instance.songPosition > 0;

    Reflect.setField(entry, 't', round(now - startTime));
    Reflect.setField(entry, 'state', screenName());
    Reflect.setField(entry, 'song', song);
    Reflect.setField(entry, 'songMs', song == null ? null : round(Conductor.instance.songPosition));
    Reflect.setField(entry, 'playing', playing);
    return entry;
  }

  /**
   * The screen on top, which is the last of the open substates.
   */
  static function screenName():String
  {
    var top:Null<flixel.FlxState> = FlxG.state;
    if (top == null) return '';
    while (top.subState != null)
      top = top.subState;

    var name:String = Type.getClassName(Type.getClass(top)) ?? '';
    return name.substr(name.lastIndexOf('.') + 1);
  }

  static function round(value:Float):Float
  {
    return Math.fround(value * 100) / 100;
  }

  function write(entry:Dynamic):Void
  {
    try
    {
      output.writeString(haxe.Json.stringify(entry) + '\n');
    }
    catch (error:Dynamic)
    {
      closed = true;
      trace('[PERF] Stopped recording: $error');
    }
  }

  function flush():Void
  {
    if (!closed) output.flush();
  }

  function close():Void
  {
    if (closed) return;
    write({type: 'end', t: round(haxe.Timer.stamp() - startTime)});
    closed = true;
    output.close();
  }
  #end
}
