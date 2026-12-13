package funkin.modding.psychlua;

#if FEATURE_PSYCH_LUA
import flixel.FlxG;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import funkin.Conductor;
import funkin.Preferences;
import funkin.modding.PolymodHandler;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.SustainTrail;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
using StringTools;

@:access(funkin.modding.PolymodHandler)
@:access(funkin.play.PlayState)
class PsychLuaHost
{
  public final game:PlayState;
  public final noteOptions:PsychLuaNotes;
  public var scripts(default, null):Array<PsychLuaScript> = [];
  public var hscripts(default, null):Array<PsychLuaHScript> = [];
  public var ratingPercent:Float = 0;
  public var ratingName:String = '?';
  public var ratingFC:String = '';
  public final objects:Map<String, Dynamic> = [];
  public final variables:Map<String, Dynamic> = [];
  public final owners:Map<String, PsychLuaScript> = [];
  public final containers:Map<String, Dynamic> = [];
  public final tweens:Map<String, FlxTween> = [];
  public final timers:Map<String, FlxTimer> = [];
  public final sounds:Map<String, FlxSound> = [];
  public final tweenOwners:Map<String, PsychLuaScript> = [];
  public final timerOwners:Map<String, PsychLuaScript> = [];
  public final soundOwners:Map<String, PsychLuaScript> = [];
  final globalCallbacks:Map<String, {callback:Dynamic, owner:PsychLuaScript, source:Null<PsychLuaHScript>}> = [];
  var healthBarLeft:Null<flixel.util.FlxColor> = null;
  var healthBarRight:Null<flixel.util.FlxColor> = null;
  public var autoReload:Bool = false;
  public var reloadRequested:Bool = false;
  public var cameraTarget:String = 'dad';
  public var cameraForced:Bool = false;
  final characterCache:Map<String, funkin.play.character.BaseCharacter> = [];
  final characterColors:Map<funkin.play.character.BaseCharacter, Array<Int>> = [];
  var signatures:Map<String, String> = [];
  var lastReloadAttempt:String = '';
  var scanTimer:Float = 0;
  var disposed:Bool = false;
  var unloading:Bool = false;
  var lastSection:Int = -1;
  var holdSteps:Map<SustainTrail, Int> = [];
  var errorText:FlxText;
  var ratingTallies:Array<Int> = [-1, -1, -1, -1, -1];

  public function new(game:PlayState) { this.game = game; noteOptions = new PsychLuaNotes(this); }

  public function start():Void
  {
    refreshRating();
    var entries = discover();
    var session = game.diagnosticSession;
    if (session != null)
    {
      for (entry in diagnosticCandidates())
      {
        session.scripts.discover('Psych Lua', entry.root, entry.path, true);
        if (session.scripts.isForced('Psych Lua', entry.root, entry.path) && !entries.exists(item -> item.path == entry.path))
          entries.push(entry);
      }
    }
    lastReloadAttempt = [for (entry in entries) entry.path + ':' + signature(entry.path)].join('|');
    for (entry in entries) load(entry.path, entry.root);
  }

  public static function diagnosticCandidates():Array<{path:String, root:String}>
  {
    var result:Array<{path:String, root:String}> = [];
    for (mod in PolymodHandler.loadedModDirs)
    {
      try
      {
        var root = FileSystem.fullPath(Path.join([PolymodHandler.getModRoot(), mod])).replace('\\', '/');
        for (category in ['custom_events', 'custom_notetypes'])
        {
          var dir = Path.join([root, category]);
          if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) continue;
          for (file in FileSystem.readDirectory(dir))
          {
            if (!file.toLowerCase().endsWith('.luap') || file.contains('..')) continue;
            var path = Path.normalize(dir + '/' + file);
            if (!FileSystem.isDirectory(path)) result.push({path: path, root: root});
          }
        }
      }
      catch (error:Dynamic) trace('[Mod Debug] Could not inspect active mod $mod: $error');
    }
    return result;
  }

  function addDirectory(result:Array<{path:String, root:String}>, root:String, relative:String):Void
  {
    var dir = root + '/' + relative;
    if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return;
    var files = FileSystem.readDirectory(dir);
    files.sort(Reflect.compare);
    for (file in files)
      if (file.toLowerCase().endsWith('.luap') || file.toLowerCase().endsWith('.luapg')) addFile(result, root, relative + '/' + file);
  }

  function addSongDirectory(result:Array<{path:String, root:String}>, root:String, parent:String):Void
  {
    var songId = game.currentSong.id;
    var relative = parent + '/' + songId;
    if (FileSystem.exists(root + '/' + relative))
    {
      addDirectory(result, root, relative);
      return;
    }
    var directory = root + '/' + parent;
    if (!FileSystem.exists(directory) || !FileSystem.isDirectory(directory)) return;
    var matches = [for (entry in FileSystem.readDirectory(directory))
      if (entry.toLowerCase() == songId.toLowerCase() && FileSystem.isDirectory(directory + '/' + entry)) entry];
    if (matches.length == 1) addDirectory(result, root, parent + '/' + matches[0]);
    else if (matches.length > 1) report('Ambiguous song script folders for "' + songId + '" in ' + directory);
  }

  function addFile(result:Array<{path:String, root:String}>, root:String, relative:String):Void
  {
    if (relative.contains('..') || Path.isAbsolute(relative)) return;
    var path = Path.normalize(root + '/' + relative);
    if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) return;
    for (entry in result) if (entry.path == path) return;
    result.push({path: path, root: root});
  }

  public function discover():Array<{path:String, root:String}>
  {
    final roots:Array<String> = [];
    for (dir in PolymodHandler.loadedModDirs)
    {
      var root = Path.normalize(PolymodHandler.MOD_FOLDER + '/' + dir);
      if (!FileSystem.exists(root) || !FileSystem.isDirectory(root)) continue;
      root = FileSystem.fullPath(root).replace('\\', '/');
      roots.push(root);
    }
    final stage = game.currentStage;
    final characters = stage == null ? [] : [for (character in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
      if (character != null) character.characterId];
    final chart = game.currentChart;
    return luaslice.script.ScriptDiscovery.psychGameplayScripts(roots, game.currentSong.id, game.currentStageId, characters,
      chart == null ? [] : [for (note in chart.notes) if (note.kind != null && note.kind != '') note.kind],
      chart == null ? [] : [for (event in chart.events) event.eventKind], report);
  }

  public function precacheCharacter(id:String, role:String):Bool
  {
    var current:funkin.play.character.BaseCharacter = cast rootObject(role);
    if (current?.characterId == id || characterCache.exists(role + ':' + id)) return true;
    var character = funkin.data.character.CharacterRegistry.instance.fetchEntry(id);
    if (character == null) throw 'Character not found: $id';
    characterCache.set(role + ':' + id, character);
    return true;
  }

  public function changeCharacter(id:String, role:String):Bool
  {
    var stage = game.currentStage;
    if (stage == null) return false;
    var current:funkin.play.character.BaseCharacter = cast rootObject(role);
    if (current?.characterId == id) { refreshHealthColors(); return true; }
    precacheCharacter(id, role);
    var key = role + ':' + id;
    var next = characterCache.get(key);
    characterCache.remove(key);
    var old = switch (role)
    {
      case 'boyfriend': stage.getBoyfriend(true);
      case 'gf': stage.getGirlfriend(true);
      default: stage.getDad(true);
    };
    if (old != null) characterCache.set(role + ':' + old.characterId, old);
    stage.addCharacter(next, switch (role) { case 'boyfriend': BF; case 'gf': GF; default: DAD; });
    stage.refresh();
    refreshHealthColors();
    return true;
  }

  public function healthColor(character:funkin.play.character.BaseCharacter):Array<Int>
  {
    if (characterColors.exists(character)) return characterColors.get(character).copy();
    var isPlayer:Bool = character == game.currentStage?.getBoyfriend();
    var color:flixel.util.FlxColor = isPlayer
      ? funkin.data.notestyle.HudStyleData.HudStyleLoader.toColor(game.hudStyle?.healthBar?.playerColor, funkin.util.Constants.COLOR_HEALTH_BAR_GREEN)
      : funkin.data.notestyle.HudStyleData.HudStyleLoader.toColor(game.hudStyle?.healthBar?.opponentColor, funkin.util.Constants.COLOR_HEALTH_BAR_RED);
    return [color.red, color.green, color.blue];
  }

  public function setHealthColor(character:funkin.play.character.BaseCharacter, value:Dynamic):Void
  {
    if (!Std.isOfType(value, Array) || cast(value, Array<Dynamic>).length < 3) throw 'healthColorArray needs three RGB values';
    var colors = [for (i in 0...3) Std.int(Math.max(0, Math.min(255, value[i])))];
    characterColors.set(character, colors);
    refreshHealthColors();
  }

  function refreshHealthColors():Void
  {
    if (game.healthBar == null || game.currentStage == null) return;
    var player = healthColor(game.currentStage.getBoyfriend());
    var opponent = healthColor(game.currentStage.getDad());
    game.healthBar.createFilledBar(healthBarLeft ?? flixel.util.FlxColor.fromRGB(opponent[0], opponent[1], opponent[2]),
      healthBarRight ?? flixel.util.FlxColor.fromRGB(player[0], player[1], player[2]));
  }

  public function setHealthBarColors(left:Null<flixel.util.FlxColor>, right:Null<flixel.util.FlxColor>):Void
  {
    if (left != null) healthBarLeft = left;
    if (right != null) healthBarRight = right;
    refreshHealthColors();
  }

  public function load(path:String, root:String, allowDuplicate:Bool = false):Bool
  {
    if (disposed || unloading) return false;
    var policy = game.diagnosticSession?.scripts;
    if (policy != null && !policy.isEnabled('Psych Lua', root, path))
    {
      policy.note('Psych Lua', root, path, 'Disabled');
      return false;
    }
    if (!allowDuplicate) for (script in scripts) if (script.path == path && !script.closed) return false;
    var script:PsychLuaScript = null;
    try
    {
      var source = File.getContent(path);
      script = new PsychLuaScript(this, path, root);
      if (!script.compile(source)) { policy?.note('Psych Lua', root, path, 'Compile failed'); script.destroy(); return false; }
      scripts.push(script);
      if (!script.execute(source, 'load'))
      {
        policy?.note('Psych Lua', root, path, 'Initialization failed');
        scripts.remove(script);
        script.destroy();
        return false;
      }
      signatures.set(path, signature(path));
      policy?.note('Psych Lua', root, path, 'Loaded');
      script.call('onCreate', []);
      return true;
    }
    catch (error:haxe.Exception)
    {
      policy?.note('Psych Lua', root, path, 'Load failed');
      if (script != null) { scripts.remove(script); script.destroy(); }
      report('[$path] ' + error.message);
      return false;
    }
  }

  function signature(path:String):String
  {
    if (!FileSystem.exists(path)) return '';
    var stat = FileSystem.stat(path);
    return stat.mtime.getTime() + ':' + stat.size;
  }

  public function reload():Bool
  {
    if (disposed || unloading) return false;
    for (script in scripts)
    {
      if (script.depth == 0) continue;
      reloadRequested = true;
      return false;
    }
    var entries = discover();
    lastReloadAttempt = [for (entry in entries) entry.path + ':' + signature(entry.path)].join('|');
    for (entry in entries)
    {
      var probe = new PsychLuaScript(this, entry.path, entry.root);
      var valid = false;
      try { valid = probe.compile(File.getContent(entry.path)); }
      catch (error:Dynamic)
      {
        probe.destroy();
        report('[' + entry.path + '] Reload validation failed: ' + Std.string(error));
        return false;
      }
      probe.destroy();
      if (!valid) return false;
    }
    unloading = true;
    for (script in scripts.copy()) script.destroy();
    scripts.resize(0);
    unloadHScripts();
    unloading = false;
    noteOptions.clear(true);
    holdSteps.clear();
    signatures.clear();
    start();
    call('onCreatePost', []);
    call('onReload', []);
    return true;
  }

  public function update(elapsed:Float):Void
  {
    if (disposed) return;
    for (script in scripts.copy()) if (script.closed && script.depth == 0) { script.destroy(); scripts.remove(script); }
    scanTimer += elapsed;
    if (autoReload && scanTimer >= 1)
    {
      scanTimer = 0;
      try
      {
        var entries = discover();
        var fingerprint = [for (entry in entries) entry.path + ':' + signature(entry.path)].join('|');
        if (fingerprint != lastReloadAttempt) reloadRequested = true;
      }
      catch (error:haxe.Exception) report('Auto reload: ' + error.message);
    }
    if (reloadRequested)
    {
      reloadRequested = false;
      try reload() catch (error:haxe.Exception) report('Reload: ' + error.message);
    }
    refreshRating();
    for (script in scripts) updateGlobals(script);
    call('onUpdate', [elapsed]);
  }

  public function call(name:String, args:Array<Dynamic>, ignoreStops:Bool = false, ?exclude:PsychLuaScript, ?hscriptArgs:Array<Dynamic>):Dynamic
  {
    var result:Dynamic = PsychLuaScript.CONTINUE;
    for (script in scripts.copy())
    {
      if (script == exclude || script.closed) continue;
      var value:Dynamic = script.call(name, args);
      if (value != PsychLuaScript.CONTINUE) result = value;
      if (!ignoreStops && value == PsychLuaScript.STOP_ALL) return result;
      if (!ignoreStops && value == PsychLuaScript.STOP_LUA) break;
    }
    if (!ignoreStops && (result == PsychLuaScript.STOP || result == PsychLuaScript.STOP_HSCRIPT || result == PsychLuaScript.STOP_ALL)) return result;
    var value:Dynamic = callHScripts(name, hscriptArgs ?? args, ignoreStops);
    if (value != PsychLuaScript.CONTINUE) result = value;
    return result;
  }

  public function callHScripts(name:String, args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>):Dynamic
  {
    var result:Dynamic = PsychLuaScript.CONTINUE;
    for (hscript in hscripts.copy())
    {
      if (!hscripts.contains(hscript) || (exclusions != null && exclusions.contains(hscript.origin)) || !hscript.exists(name)) continue;
      var value:Dynamic = hscript.call(name, args ?? [])?.returnValue;
      if (value == null || (excludeValues != null && excludeValues.contains(value))) continue;
      if (value != PsychLuaScript.CONTINUE) result = value;
      if (!ignoreStops && (value == PsychLuaScript.STOP_HSCRIPT || value == PsychLuaScript.STOP_ALL)) break;
    }
    return result;
  }

  public function setOnHScripts(field:String, value:Dynamic, ?exclusions:Array<String>):Void
  {
    for (hscript in hscripts) if (exclusions == null || !exclusions.contains(hscript.origin)) hscript.set(field, value);
  }

  public function findHScript(path:String):PsychLuaHScript
  {
    for (hscript in hscripts) if (hscript.origin == path) return hscript;
    return null;
  }

  public function loadHScript(path:String, owner:PsychLuaScript):Bool
  {
    if (disposed || unloading || owner.closed || !FileSystem.exists(path) || FileSystem.isDirectory(path)) return false;
    var hscript:PsychLuaHScript = null;
    try
    {
      hscript = new PsychLuaHScript(owner, path);
      hscripts.push(hscript);
      hscript.run(File.getContent(path), null);
      if (!hscript.lastRunSucceeded || !hscripts.contains(hscript))
      {
        hscripts.remove(hscript);
        hscript.destroy();
        return false;
      }
      if (hscript.exists('onCreate') && hscript.call('onCreate', []) == null)
      {
        hscripts.remove(hscript);
        hscript.destroy();
        return false;
      }
      return hscripts.contains(hscript);
    }
    catch (error:Dynamic)
    {
      if (hscript != null) { hscripts.remove(hscript); hscript.destroy(); }
      report('[$path] ' + Std.string(error));
      return false;
    }
  }

  public function unloadHScript(path:String):Bool
  {
    var hscript = findHScript(path);
    if (hscript == null) return false;
    hscripts.remove(hscript);
    if (hscript.exists('onDestroy')) hscript.call('onDestroy', []);
    hscript.destroy();
    return true;
  }

  function unloadHScripts():Void
  {
    for (hscript in hscripts.copy()) unloadHScript(hscript.origin);
  }

  public function setRating(percent:Null<Float>, name:Null<String>, fc:Null<String>):Void
  {
    if (percent != null)
    {
      if (!Math.isFinite(percent)) throw 'Rating percent must be finite';
      ratingPercent = Math.min(1, Math.max(0, percent));
    }
    if (name != null) ratingName = name;
    if (fc != null) ratingFC = fc;
    for (script in scripts) applyRating(script);
  }

  public function refreshRating():Void
  {
    var tallies = funkin.Highscore.tallies;
    if (ratingTallies[0] == tallies.sick && ratingTallies[1] == tallies.good && ratingTallies[2] == tallies.bad
      && ratingTallies[3] == tallies.shit && ratingTallies[4] == tallies.missed) return;
    ratingTallies[0] = tallies.sick;
    ratingTallies[1] = tallies.good;
    ratingTallies[2] = tallies.bad;
    ratingTallies[3] = tallies.shit;
    ratingTallies[4] = tallies.missed;
    for (script in scripts) updateGlobals(script);
    var result:Dynamic = call('onRecalculateRating', []);
    if (result == PsychLuaScript.STOP || result == PsychLuaScript.STOP_ALL) return;
    var played = tallies.sick + tallies.good + tallies.bad + tallies.shit + tallies.missed;
    if (played <= 0)
    {
      setRating(0, '?', '');
      return;
    }
    ratingPercent = Math.min(1, Math.max(0, (tallies.sick + tallies.good * 0.67 + tallies.bad * 0.34) / played));
    ratingName = RATING_NAMES[RATING_NAMES.length - 1].name;
    if (ratingPercent < 1) for (entry in RATING_NAMES) if (ratingPercent < entry.limit) { ratingName = entry.name; break; }
    ratingFC = tallies.missed == 0
      ? (tallies.bad > 0 || tallies.shit > 0 ? 'FC' : tallies.good > 0 ? 'GFC' : tallies.sick > 0 ? 'SFC' : '')
      : (tallies.missed < 10 ? 'SDCB' : 'Clear');
    for (script in scripts) applyRating(script);
  }

  public function scoreUpdated(miss:Bool):Void
  {
    if (disposed || (scripts.length == 0 && hscripts.length == 0)) return;
    game.updateScoreText();
    refreshRating();
    for (script in scripts) updateGlobals(script);
    call('onUpdateScore', [miss]);
  }

  function applyRating(script:PsychLuaScript):Void
  {
    script.set('rating', ratingPercent);
    script.set('ratingName', ratingName);
    script.set('ratingFC', ratingFC);
  }

  static final RATING_NAMES:Array<{name:String, limit:Float}> = [
    {name: 'You Suck!', limit: 0.2}, {name: 'Shit', limit: 0.4}, {name: 'Bad', limit: 0.5}, {name: 'Bruh', limit: 0.6},
    {name: 'Meh', limit: 0.69}, {name: 'Nice', limit: 0.7}, {name: 'Good', limit: 0.8}, {name: 'Great', limit: 0.9},
    {name: 'Sick!', limit: 1}, {name: 'Perfect!!', limit: 1}];

  public function event(event:ScriptEvent):Void
  {
    if (disposed) return;
    var args:Array<Dynamic> = [];
    var hscriptArgs:Null<Array<Dynamic>> = null;
    var name:String = null;
    switch (event.type)
    {
      case SONG_START: name = 'onSongStart';
      case CUSTOM:
        var custom:CustomScriptEvent = cast event;
        name = 'onCustom';
        args = [custom.id, custom.data];
      case SONG_END: name = 'onEndSong';
      case PAUSE: name = 'onPause';
      case RESUME: name = 'onResume';
      case COUNTDOWN_START: name = 'onStartCountdown';
      case COUNTDOWN_STEP:
        name = 'onCountdownTick';
        var countdown:CountdownScriptEvent = cast event;
        args = [switch (countdown.step) { case BEFORE: -1; case THREE: 0; case TWO: 1; case ONE: 2; case GO: 3; case AFTER: 4; }];
        hscriptArgs = [countdown.step, args[0]];
      case SONG_STEP_HIT: name = 'onStepHit';
      case SONG_BEAT_HIT: name = 'onBeatHit';
      case GAME_OVER: name = 'onGameOver';
      case SONG_RETRY: name = 'onSongRetry'; reloadRequested = true;
      case NOTE_INCOMING, NOTE_MISS:
        var noteEvent:NoteScriptEvent = cast event;
        var note = noteEvent.note;
        if (note == null) return;
        var player = game.playerStrumline.notes.members.contains(note);
        name = event.type == NOTE_INCOMING ? 'onSpawnNote' : event.type == NOTE_MISS ? 'noteMiss' : (player ? 'goodNoteHit' : 'opponentNoteHit');
        args = [liveNoteIndex(note), cast(note.direction, Int), note.kind, false];
        if (event.type == NOTE_INCOMING) args.push(note.noteData.time);
        hscriptArgs = [note];
      case NOTE_HOLD_DROP:
        var drop:HoldNoteScriptEvent = cast event;
        var hold = drop.holdNote;
        if (hold == null) return;
        name = 'noteMiss';
        args = [liveNoteIndex(hold), cast(hold.noteDirection, Int), hold.noteData?.kind ?? '', true];
        hscriptArgs = [hold];
      case NOTE_GHOST_MISS:
        name = 'noteMissPress';
        var ghost:GhostMissNoteScriptEvent = cast event;
        args = [cast(ghost.dir, Int)];
      case SONG_EVENT:
        var songEvent:SongEventScriptEvent = cast event;
        var values:Dynamic = songEvent.eventData.value;
        if (cameraForced && songEvent.eventData.eventKind == 'FocusCamera') event.cancelEvent();
        if (!event.eventCanceled && songEvent.eventData.eventKind == 'FocusCamera')
        {
          var char = songEvent.eventData.getInt('char');
          if (char == null && Std.isOfType(values, Int)) char = cast values;
          cameraTarget = switch (char ?? 0) { case 0: 'boyfriend'; case 1: 'dad'; case 2: 'gf'; default: ''; };
          call('onMoveCamera', [cameraTarget]);
        }
        name = 'onEvent';
        args = [songEvent.eventData.eventKind, values == null ? '' : Reflect.field(values, 'value1'),
          values == null ? '' : Reflect.field(values, 'value2'), songEvent.eventData.time];
      default:
    }
    if (name == null) return;
    for (script in scripts) updateGlobals(script);
    var result:Dynamic = call(name, args, false, null, hscriptArgs);
    if (result == PsychLuaScript.STOP || result == PsychLuaScript.STOP_ALL) event.cancelEvent();
  }

  public function beforeNoteHit(note:funkin.play.notes.NoteSprite):Bool
  {
    final player = note.noteData.getMustHitNote();
    final result = call(player ? 'goodNoteHitPre' : 'opponentNoteHitPre',
      [liveNoteIndex(note), cast(note.direction, Int), note.kind, false], false, null, [note]);
    return result != PsychLuaScript.STOP && result != PsychLuaScript.STOP_ALL;
  }

  public function afterNoteHit(note:funkin.play.notes.NoteSprite, index:Int):Void
  {
    if (disposed) return;
    for (script in scripts) updateGlobals(script);
    call(note.noteData.getMustHitNote() ? 'goodNoteHit' : 'opponentNoteHit',
      [index, cast(note.direction, Int), note.kind, false], false, null, [note]);
  }

  public function updateGlobals(script:PsychLuaScript):Void
  {
    var conductor = Conductor.instance;
    script.set('curBeat', conductor.currentBeat);
    script.set('curStep', conductor.currentStep);
    script.set('curDecBeat', conductor.currentBeatTime);
    script.set('curDecStep', conductor.currentStepTime);
    script.set('curSection', Std.int(conductor.currentStep / 16));
    script.set('curBpm', conductor.bpm);
    script.set('bpm', conductor.bpm);
    script.set('crochet', conductor.beatLengthMs);
    script.set('stepCrochet', conductor.stepLengthMs);
    script.set('songPosition', conductor.songPosition);
    script.set('songName', game.currentChart?.songName ?? game.currentSong.id);
    script.set('songPath', game.currentSong.id);
    script.set('songLength', FlxG.sound.music?.length ?? 0);
    script.set('curStage', game.currentStageId);
    script.set('screenWidth', FlxG.width);
    script.set('screenHeight', FlxG.height);
    script.set('downscroll', Preferences.downscroll);
    script.set('scrollSpeed', game.currentChart?.scrollSpeed ?? 1);
    script.set('score', game.songScore);
    script.set('health', game.health);
    script.set('difficultyName', game.currentDifficulty);
    script.set('inGameOver', game.isPlayerDying);
    script.set('mustHitSection', cameraTarget == 'boyfriend');
    var tallies = funkin.Highscore.tallies;
    script.set('misses', tallies.missed);
    script.set('songMisses', tallies.missed);
    script.set('hits', tallies.totalNotesHit);
    script.set('combo', tallies.combo);
    script.set('botPlay', game.isBotPlayMode);
    script.set('practice', game.isPracticeMode);
    applyRating(script);
  }

  public function receptors():Array<Dynamic>
  {
    var result:Array<Dynamic> = [];
    if (game.opponentStrumline != null) for (note in game.opponentStrumline.strumlineNotes.members) result.push(note);
    if (game.playerStrumline != null) for (note in game.playerStrumline.strumlineNotes.members) result.push(note);
    return result;
  }

  public function postUpdate(elapsed:Float):Void
  {
    if (disposed) return;
    var section = Std.int(Conductor.instance.currentStep / 16);
    if (section >= 0 && section != lastSection)
    {
      lastSection = section;
      for (script in scripts) updateGlobals(script);
      call('onSectionHit', []);
    }
    for (hold in holdSteps.keys()) if (!hold.alive || hold.missedNote || hold.sustainLength <= 0) holdSteps.remove(hold);
    if (!game.isPlayerDying && !game.isInCutscene)
    {
      for (strumline in [game.opponentStrumline, game.playerStrumline])
      {
        if (strumline == null) continue;
        for (hold in strumline.holdNotes.members)
        {
          if (hold == null || !hold.alive || !hold.hitNote || hold.missedNote || hold.sustainLength <= 0) continue;
          var step = Conductor.instance.currentStep;
          if (holdSteps.get(hold) == step) continue;
          holdSteps.set(hold, step);
          call(strumline == game.playerStrumline ? 'goodNoteHit' : 'opponentNoteHit',
            [liveNoteIndex(hold), cast(hold.noteDirection, Int), hold.noteData?.kind ?? '', true], false, null, [hold]);
        }
      }
    }
    call('onUpdatePost', [elapsed]);
  }

  public function liveNoteIndex(target:FlxSprite):Int
  {
    final opponent = game.opponentStrumline;
    final player = game.playerStrumline;
    var index = 0;
    if (opponent != null) for (note in opponent.notes.members) if (note != null && note.alive)
    {
      if (note == target) return index;
      index++;
    }
    if (player != null) for (note in player.notes.members) if (note != null && note.alive)
    {
      if (note == target) return index;
      index++;
    }
    if (opponent != null) for (note in opponent.holdNotes.members) if (note != null && note.alive)
    {
      if (note == target) return index;
      index++;
    }
    if (player != null) for (note in player.holdNotes.members) if (note != null && note.alive)
    {
      if (note == target) return index;
      index++;
    }
    return -1;
  }

  public function notes():Array<FlxSprite>
  {
    var result:Array<FlxSprite> = [];
    if (game.opponentStrumline != null) for (note in game.opponentStrumline.notes.members) if (note != null && note.alive) result.push(note);
    if (game.playerStrumline != null) for (note in game.playerStrumline.notes.members) if (note != null && note.alive) result.push(note);
    if (game.opponentStrumline != null) for (note in game.opponentStrumline.holdNotes.members) if (note != null && note.alive) result.push(note);
    if (game.playerStrumline != null) for (note in game.playerStrumline.holdNotes.members) if (note != null && note.alive) result.push(note);
    return result;
  }

  public function camera(name:String):FlxCamera
  {
    return switch ((name ?? 'game').toLowerCase())
    {
      case 'hud', 'camhud': game.camHUD;
      case 'other', 'camother': game.camCutscene;
      default: game.camGame;
    };
  }

  public function rootObject(name:String):Dynamic
  {
    if (objects.exists(name)) return objects.get(name);
    if (variables.exists(name)) return variables.get(name);
    return switch (name)
    {
      case 'boyfriend': game.currentStage?.getBoyfriend();
      case 'dad': game.currentStage?.getDad();
      case 'gf': game.currentStage?.getGirlfriend();
      case 'camGame', 'camHUD', 'camOther': camera(name);
      case 'strumLineNotes': {members: receptors(), length: receptors().length};
      case 'playerStrums': game.playerStrumline?.strumlineNotes;
      case 'opponentStrums': game.opponentStrumline?.strumlineNotes;
      case 'notes': {members: notes(), length: notes().length};
      case 'unspawnNotes': game.currentChart?.notes;
      case 'camFollow': game.cameraFollowPoint;
      case 'isCameraOnForcedPos': cameraForced;
      default: Reflect.getProperty(game, name);
    };
  }

  public function own(tag:String, object:Dynamic, script:PsychLuaScript):Void
  {
    removeObject(tag, true);
    objects.set(tag, object);
    owners.set(tag, script);
  }

  public function removeObject(tag:String, destroy:Bool):Void
  {
    var object = objects.get(tag);
    if (object == null) return;
    detachObject(tag);
    if (Std.isOfType(object, FlxBasic)) game.remove(cast object, true);
    if (destroy)
    {
      objects.remove(tag);
      owners.remove(tag);
      var children = [for (child => container in containers) if (container == object) child];
      for (child in children) removeObject(child, true);
      if (Std.isOfType(object, FlxBasic)) cast(object, FlxBasic).destroy();
    }
  }

  public function releaseOwned(script:PsychLuaScript):Void
  {
    for (name in [for (name => entry in globalCallbacks) if (entry.owner == script) name])
    {
      final binding = globalCallbacks.get(name);
      for (target in scripts) if (target != script) target.removeGlobalCallback(name, binding.callback);
      globalCallbacks.remove(name);
    }
    for (hscript in hscripts.copy()) if (hscript.owner == script) unloadHScript(hscript.origin);
    for (tag in [for (tag => owner in tweenOwners) if (owner == script) tag])
    { tweens.get(tag)?.cancel(); tweens.remove(tag); tweenOwners.remove(tag); }
    for (tag in [for (tag => owner in timerOwners) if (owner == script) tag])
    { timers.get(tag)?.cancel(); timers.remove(tag); timerOwners.remove(tag); }
    for (tag in [for (tag => owner in soundOwners) if (owner == script) tag])
    { var sound = sounds.get(tag); FlxG.sound.list.remove(sound, true); sound?.destroy(); sounds.remove(tag); soundOwners.remove(tag); }
    for (tag in [for (tag => owner in owners) if (owner == script) tag]) removeObject(tag, true);
  }

  public function detachObject(tag:String):Void
  {
    var object = objects.get(tag);
    var container = containers.get(tag);
    if (container != null)
    {
      if (Std.isOfType(container, Array)) cast(container, Array<Dynamic>).remove(object);
      else if (Reflect.getProperty(container, 'members') != null) container.remove(object, true);
    }
    containers.remove(tag);
  }

  public function registerGlobalCallback(name:String, callback:Dynamic, owner:PsychLuaScript, ?source:PsychLuaHScript):Void
  {
    if (disposed || unloading || owner == null || owner.closed || owner.isDisposed || owner.host != this)
      throw 'Cannot register a global callback for an inactive script: $name';
    if (source != null && (source.owner != owner || source.isDisposed))
      throw 'Cannot register a global callback for an inactive HScript: $name';
    if (name == '' || !Reflect.isFunction(callback)) throw 'Invalid global callback: $name';
    globalCallbacks.set(name, {callback: callback, owner: owner, source: source});
    for (target in scripts) target.registerGlobalCallback(name, callback);
  }

  public function releaseHScriptCallbacks(source:PsychLuaHScript):Void
  {
    for (name in [for (name => entry in globalCallbacks) if (entry.source == source) name])
    {
      final binding = globalCallbacks.get(name);
      for (target in scripts) target.removeGlobalCallback(name, binding.callback);
      globalCallbacks.remove(name);
    }
  }

  public function installGlobalCallbacks(script:PsychLuaScript):Void
  {
    for (name => binding in globalCallbacks) script.registerGlobalCallback(name, binding.callback);
  }

  public function report(message:String):Void
  {
    trace('[Psych Lua] ' + message);
    if (disposed) return;
    if (errorText == null)
    {
      errorText = new FlxText(12, 12, FlxG.width - 24, '', 16);
      errorText.cameras = [game.camHUD];
      errorText.scrollFactor.set();
      errorText.color = 0xFFFF6666;
      errorText.borderStyle = OUTLINE;
      errorText.borderColor = 0xFF000000;
      game.add(errorText);
    }
    errorText.text = message;
  }

  public function destroy():Void
  {
    if (disposed) return;
    disposed = true;
    for (script in scripts.copy()) script.destroy();
    scripts.resize(0);
    unloadHScripts();
    noteOptions.clear();
    for (character in characterCache)
    {
      funkin.modding.events.ScriptEventDispatcher.callEvent(character, new ScriptEvent(DESTROY, false));
      character.destroy();
    }
    characterCache.clear();
    characterColors.clear();
    variables.clear();
    globalCallbacks.clear();
    holdSteps.clear();
    if (errorText != null) { game.remove(errorText, true); errorText.destroy(); errorText = null; }
  }
}
#end
