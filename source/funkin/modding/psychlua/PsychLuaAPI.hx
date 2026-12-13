package funkin.modding.psychlua;

#if FEATURE_PSYCH_LUA
import flixel.FlxG;
import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.FlxObject;
import flixel.text.FlxText;
import flixel.sound.FlxSound;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flixel.util.FlxSave;
import flixel.math.FlxPoint;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.addons.display.FlxRuntimeShader;
import flixel.input.keyboard.FlxKey;
import funkin.Paths;
import funkin.Conductor;
import funkin.play.stage.Bopper;
import funkin.play.notes.NoteSprite;
import funkin.play.PlayState;
import funkin.data.event.SongEventRegistry;
import funkin.data.song.SongData.SongEventData;
import funkin.modding.events.ScriptEvent.SongEventScriptEvent;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import openfl.display.BitmapData;
import flixel.addons.transition.FlxTransitionableState;
import funkin.graphics.FunkinSprite;
import funkin.modding.PolymodHandler;
using StringTools;

@:access(funkin.play.PlayState)
@:access(funkin.play.character.BaseCharacter)
@:access(funkin.modding.PolymodHandler)
class PsychLuaAPI
{
  public static final names:Map<String, Bool> = [];
  final script:PsychLuaScript;
  final host:PsychLuaHost;
  final saves:Map<String, FlxSave> = [];
  final diagnosticSaves:Map<String, String> = [];
  final shaderSources:Map<String, Array<String>> = [];
  final assetPaths:Map<String, String> = [];
  final animateOffsets:Map<FunkinSprite, Map<String, Array<Float>>> = [];
  static var nextSoundId:Int = 0;
  var hscript:PsychLuaHScript;

  public static function register(script:PsychLuaScript):Void
  {
    script.api = new PsychLuaAPI(script);
    script.api.install();
  }
  public function destroy():Void
  {
    for (save in saves) { save.flush(); save.destroy(); }
    saves.clear();
    shaderSources.clear();
    animateOffsets.clear();
    hscript?.destroy();
    hscript = null;
  }
  function new(script:PsychLuaScript) { this.script = script; host = script.host; }
  function add(name:String, callback:Dynamic):Void { names.set(name, true); script.register(name, callback); }

  function install():Void
  {
    add('debugPrint', Reflect.makeVarArgs(args -> { trace('[Psych Lua][' + script.path + '] ' + args.join(' ')); }));
    add('getProperty', (path:String, maps:Bool = false) -> get(path, null, maps));
    add('setProperty', (path:String, value:Dynamic, maps:Bool = false, instances:Bool = false) -> set(path, instances ? parseInstance(value) : value, null, maps));
    add('getPropertyFromClass', (name:String, path:String, maps:Bool = false) -> get(path, classFor(name), maps));
    add('setPropertyFromClass', (name:String, path:String, value:Dynamic, maps:Bool = false, instances:Bool = false) -> set(path, instances ? parseInstance(value) : value, classFor(name), maps));
    add('getPropertyFromGroup', (group:String, index:Int, path:Dynamic, maps:Bool = false) -> get(Std.string(path), member(group, index), maps));
    add('setPropertyFromGroup', (group:String, index:Int, path:Dynamic, value:Dynamic, maps:Bool = false, instances:Bool = false) -> set(Std.string(path), instances ? parseInstance(value) : value, member(group, index), maps));
    add('getVar', (name:String) -> host.variables.get(name));
    add('setVar', (name:String, value:Dynamic) -> { host.variables.set(name, value); return value; });
    add('callMethod', (path:String, args:Array<Dynamic> = null) -> invoke(path, args));
    add('callMethodFromClass', (name:String, path:String, args:Array<Dynamic> = null) -> invoke(path, args, classFor(name)));
    add('instanceArg', (path:String, className:String = null) -> '##PSYCHLUA_STRINGTOOBJ' + (className == null ? '' : className + '::') + path);
    add('createInstance', (tag:String, name:String, args:Array<Dynamic> = null) -> {
      if (host.objects.exists(tag)) return false;
      var obj = Type.createInstance(classFor(name), [for (arg in args ?? []) parseInstance(arg)]);
      host.own(tag, obj, script);
      return true;
    });
    add('addInstance', (tag:String, inFront:Bool = false) -> addObject(tag, inFront));
    add('makeLuaSprite', (tag:String, image:String = null, x:Float = 0, y:Float = 0) -> makeSprite(tag, image, x, y, false));
    add('makeAnimatedLuaSprite', (tag:String, image:String = null, x:Float = 0, y:Float = 0, type:String = 'sparrow') -> makeSprite(tag, image, x, y, true, type));
    add('addLuaSprite', (tag:String, front:Bool = false) -> addObject(tag, front));
    add('removeLuaSprite', (tag:String, destroy:Bool = true, group:String = null) -> {
      if (group != null && group != '')
      {
        final container = host.rootObject(group);
        final object = host.objects.get(tag);
        if (container == null) throw 'Group not found: $group';
        if (object != null)
        {
          if (Std.isOfType(container, Array)) cast(container, Array<Dynamic>).remove(object);
          else if (Reflect.getProperty(container, 'members') != null) container.remove(object, true);
          else throw 'Not a sprite group: $group';
        }
      }
      host.removeObject(tag, destroy);
    });
    add('luaSpriteExists', (tag:String) -> Std.isOfType(host.objects.get(tag), FlxSprite));
    add('luaTextExists', (tag:String) -> Std.isOfType(host.objects.get(tag), FlxText));
    add('luaSoundExists', (tag:String) -> host.sounds.exists(tag));
    add('loadGraphic', (tag:String, image:String, gridX:Int = 0, gridY:Int = 0) -> {
      sprite(tag).loadGraphic(imageAsset(image), gridX > 0 || gridY > 0, gridX, gridY); return true;
    });
    add('loadFrames', (tag:String, image:String, type:String = 'auto') -> { loadFrames(sprite(tag), image, type); return true; });
    add('makeGraphic', (tag:String, width:Int = 256, height:Int = 256, color:String = 'FFFFFF') -> {
      if (width <= 0 || height <= 0) throw 'Graphic dimensions must be positive';
      sprite(tag).makeGraphic(width, height, parseColor(color)); return true;
    });
    add('setObjectCamera', (tag:String, camera:String = 'game') -> { sprite(tag).cameras = [host.camera(camera)]; return true; });
    add('setBlendMode', (tag:String, blend:String) -> { sprite(tag).blend = cast blend.toLowerCase(); return true; });
    add('setScrollFactor', (tag:String, x:Float, y:Float) -> { sprite(tag).scrollFactor.set(x, y); return true; });
    add('scaleObject', (tag:String, x:Float, y:Float, update:Bool = true) -> { var obj = sprite(tag); obj.scale.set(x, y); if (update) obj.updateHitbox(); });
    add('setGraphicSize', (tag:String, width:Int, height:Int = 0, update:Bool = true) -> { var obj = sprite(tag); obj.setGraphicSize(width, height); if (update) obj.updateHitbox(); });
    add('updateHitbox', (tag:String) -> sprite(tag).updateHitbox());
    add('updateHitboxFromGroup', (group:String, index:Int) -> cast(member(group, index), FlxSprite).updateHitbox());
    add('screenCenter', (tag:String, axes:String = 'xy') -> sprite(tag).screenCenter(axes.toLowerCase() == 'x' ? X : axes.toLowerCase() == 'y' ? Y : XY));
    add('objectsOverlap', (one:String, two:String) -> sprite(one).overlaps(sprite(two)));
    add('getPixelColor', (tag:String, x:Int, y:Int) -> sprite(tag).pixels.getPixel32(x, y));
    add('addAnimationByPrefix', (tag:String, name:String, prefix:String, fps:Float = 24, loop:Bool = true) -> {
      var object = sprite(tag);
      var existing = object.animation.getByName(prefix);
      if (existing != null) object.animation.add(name, existing.frames.copy(), fps, loop);
      else object.animation.addByPrefix(name, prefix, fps, loop);
    });
    add('addAnimation', (tag:String, name:String, frames:Array<Int>, fps:Float = 24, loop:Bool = true) -> sprite(tag).animation.add(name, frames, fps, loop));
    add('addAnimationByIndices', (tag:String, name:String, prefix:String, indices:String, fps:Float = 24, loop:Bool = false) -> addIndices(tag, name, prefix, indices, fps, loop));
    add('addAnimationByIndicesLoop', (tag:String, name:String, prefix:String, indices:String, fps:Float = 24) -> addIndices(tag, name, prefix, indices, fps, true));
    add('addOffset', (tag:String, name:String, x:Float = 0, y:Float = 0) -> {
      var obj = sprite(tag);
      if (Std.isOfType(obj, FunkinSprite) && host.owners.exists(tag)) { setAnimateOffset(cast obj, name, x, y); return; }
      if (!Std.isOfType(obj, PsychLuaSprite)) throw 'addOffset requires a Lua-created sprite; native character offsets belong to its animation data';
      cast(obj, PsychLuaSprite).addOffset(name, x, y);
    });
    add('playAnim', (tag:String, name:String, forced:Bool = false, reverse:Bool = false, frame:Int = 0) -> playAnim(tag, name, forced, reverse, frame));
    add('getObjectOrder', (tag:String, group:String = null) -> group == null ? host.game.members.indexOf(cast get(tag)) : groupMembers(get(group)).indexOf(get(tag)));
    add('setObjectOrder', (tag:String, index:Int, group:String = null) -> {
      var target:Dynamic = group == null ? host.game : get(group);
      var obj = get(tag);
      if (obj == null) throw 'Unknown object: $tag';
      target.remove(obj, true);
      target.insert(Std.int(Math.max(0, Math.min(index, target.members.length))), obj);
    });
    for (field in ['X', 'Y', 'Angle', 'Alpha', 'Zoom'])
    {
      final property = field.toLowerCase();
      add('doTween' + field, (tag:String, target:String, value:Float, duration:Float, ease:String = 'linear') -> {
        var values:Dynamic = {}; Reflect.setField(values, property, value); tween(tag, target, values, duration, {ease: ease});
      });
    }
    for (field in ['X', 'Y', 'Angle', 'Alpha'])
    {
      final property = field.toLowerCase();
      add('noteTween' + field, (tag:String, index:Int, value:Float, duration:Float, ease:String = 'linear') -> {
        var receptors = host.receptors();
        if (index < 0 || index >= receptors.length) throw 'Invalid strumline index: $index';
        var values:Dynamic = {}; Reflect.setField(values, property, value); tweenObject(tag, receptors[index], values, duration, {ease: ease}, 'strumLineNotes.members.' + index);
      });
    }
    add('startTween', (tag:String, target:String, values:Dynamic, duration:Float, options:Dynamic = null) -> tween(tag, target, values, duration, options));
    add('cancelTween', (tag:String) -> { host.tweens.get(tag)?.cancel(); host.tweens.remove(tag); host.tweenOwners.remove(tag); });
    add('doTweenColor', (tag:String, target:String, color:String, duration:Float, ease:String = 'linear') -> {
      host.tweens.get(tag)?.cancel();
      var obj = sprite(target);
      host.tweenOwners.set(tag, script);
      host.tweens.set(tag, FlxTween.color(obj, duration, obj.color, parseColor(color), {ease: easeFor(ease), onComplete: tween -> finishTween(tag, target)}));
    });
    add('runTimer', (tag:String, time:Float = 1, loops:Int = 1) -> {
      host.timers.get(tag)?.cancel();
      if (time <= 0) throw 'Timer interval must be positive';
      var timer = new FlxTimer();
      host.timers.set(tag, timer); host.timerOwners.set(tag, script);
      timer.start(time, timer -> {
        if (timer.finished) { host.timers.remove(tag); host.timerOwners.remove(tag); }
        host.call('onTimerCompleted', [tag, timer.loops, timer.loopsLeft]);
      }, loops);
    });
    add('cancelTimer', (tag:String) -> { host.timers.get(tag)?.cancel(); host.timers.remove(tag); host.timerOwners.remove(tag); });
    installText();
    installAudio();
    installInput();
    installFiles();
    installShaders();
    installScripts();
    installCompat();
    add('getHealth', () -> host.game.health);
    add('openCustomSubstate', (name:String, pauseGame:Bool = false) -> {
      if (host.game.subState != null) return false;
      var substate = new PsychLuaSubState(host, name, pauseGame);
      host.game.shouldSubstatePause = pauseGame;
      host.game.openSubState(substate);
      return true;
    });
    add('closeCustomSubstate', () -> {
      if (!Std.isOfType(host.game.subState, PsychLuaSubState)) return false;
      host.game.closeSubState();
      return true;
    });
    add('addToCustomSubstate', (tag:String, position:Int = -1) -> {
      var substate = host.game.subState;
      if (!Std.isOfType(substate, PsychLuaSubState)) return false;
      var object = get(tag);
      if (!Std.isOfType(object, FlxBasic)) throw 'Object is not a Flixel object: $tag';
      host.game.remove(cast object, true);
      host.detachObject(tag);
      if (position < 0) substate.add(cast object);
      else substate.insert(position, cast object);
      host.containers.set(tag, substate);
      return true;
    });
    add('addMisses', (value:Int = 0) -> funkin.Highscore.tallies.missed += value);
    add('setMisses', (value:Int = 0) -> funkin.Highscore.tallies.missed = value);
    add('addHits', (value:Int = 0) -> funkin.Highscore.tallies.totalNotesHit += value);
    add('setHits', (value:Int = 0) -> funkin.Highscore.tallies.totalNotesHit = value);
    add('setHealth', (value:Float) -> host.game.health = value);
    add('addHealth', (value:Float) -> host.game.health += value);
    add('setScore', (value:Int = 0) -> host.game.songScore = value);
    add('addScore', (value:Int = 0) -> host.game.songScore += value);
    add('getSongPosition', () -> Conductor.instance.songPosition);
    add('startCountdown', () -> { host.game.startCountdown(); return true; });
    add('endSong', () -> { host.game.endSong(); return true; });
    add('restartSong', (skipTransition:Bool = false) -> { host.game.needsReset = true; return true; });
    add('addCharacterToList', (id:String, character:String) -> host.precacheCharacter(id, characterName(character)));
    add('getCharacterX', (character:String) -> sprite(characterName(character)).x);
    add('getCharacterY', (character:String) -> sprite(characterName(character)).y);
    add('setCharacterX', (character:String, x:Float) -> sprite(characterName(character)).x = x);
    add('setCharacterY', (character:String, y:Float) -> sprite(characterName(character)).y = y);
    add('characterDance', (character:String) -> invoke(characterName(character) + '.dance', []));
    add('characterPlayAnim', (character:String, name:String, forced:Bool = false) -> playAnim(characterName(character), name, forced, false, 0));
    add('cameraShake', (camera:String, intensity:Float, duration:Float) -> host.camera(camera).shake(intensity, duration));
    add('cameraFlash', (camera:String, color:String, duration:Float, forced:Bool = false) -> host.camera(camera).flash(parseColor(color), duration, null, forced));
    add('cameraFade', (camera:String, color:String, duration:Float, forced:Bool = false, fadeOut:Bool = true) -> host.camera(camera).fade(parseColor(color), duration, !fadeOut, null, forced));
    add('setCameraFollowPoint', (x:Float, y:Float) -> {
      host.game.clearCameraFollowCharacter();
      host.game.cancelCameraFollowTween();
      host.game.resetCamera(false, false, false);
      host.game.cameraFollowPoint.setPosition(x, y);
    });
    add('addCameraFollowPoint', (x:Float, y:Float) -> {
      host.game.clearCameraFollowCharacter();
      host.game.cancelCameraFollowTween();
      host.game.resetCamera(false, false, false);
      host.game.cameraFollowPoint.setPosition(host.game.cameraFollowPoint.x + x, host.game.cameraFollowPoint.y + y);
    });
    add('getCameraFollowX', () -> host.game.cameraFollowPoint.x);
    add('getCameraFollowY', () -> host.game.cameraFollowPoint.y);
    add('setCameraScroll', (x:Float, y:Float) -> host.game.camGame.scroll.set(x, y));
    add('addCameraScroll', (x:Float, y:Float) -> host.game.camGame.scroll.add(x, y));
    add('getCameraScrollX', () -> host.game.camGame.scroll.x);
    add('getCameraScrollY', () -> host.game.camGame.scroll.y);
    add('cameraSetTarget', (character:String) -> {
      var obj = host.rootObject(characterName(character));
      if (obj == null) return false;
      var point:Dynamic = Reflect.getProperty(obj, 'cameraFocusPoint');
      if (point != null)
      {
        host.game.clearCameraFollowCharacter();
        host.game.cancelCameraFollowTween();
        host.game.resetCamera(false, false, false);
        host.game.cameraFollowPoint.setPosition(point.x, point.y);
      }
      host.cameraTarget = characterName(character);
      return characterName(character) == 'dad';
    });
    add('triggerEvent', (name:String, one:Dynamic = '', two:Dynamic = '') -> {
      var data = new SongEventData(Conductor.instance.songPosition, name, {value1: one, value2: two});
      var event = new SongEventScriptEvent(data);
      host.game.dispatchEvent(event);
      if (!event.eventCanceled && name == 'Change Character') return host.changeCharacter(Std.string(two), characterName(Std.string(one)));
      if (!event.eventCanceled) SongEventRegistry.handleEvent(data);
      return !event.eventCanceled;
    });
    add('triggerVSliceEvent', (name:String, values:Dynamic) -> {
      var data = new SongEventData(Conductor.instance.songPosition, name, values);
      var event = new SongEventScriptEvent(data);
      host.game.dispatchEvent(event);
      if (!event.eventCanceled) SongEventRegistry.handleEvent(data);
      return !event.eventCanceled;
    });
    add('getColorFromHex', parseColor);
    add('getColorFromString', parseColor);
    add('getColorFromName', parseColor);
    add('getRandomInt', (min:Int = 0, max:Int = 2147483647, exclude:String = '') -> FlxG.random.int(min, max, [for (part in exclude.split(',')) if (Std.parseInt(part) != null) Std.parseInt(part)]));
    add('getRandomFloat', (min:Float = 0, max:Float = 1, exclude:String = '') -> FlxG.random.float(min, max, [for (part in exclude.split(',')) if (!Math.isNaN(Std.parseFloat(part))) Std.parseFloat(part)]));
    add('getRandomBool', (chance:Float = 50) -> FlxG.random.bool(chance));
    add('stringStartsWith', (str:String, start:String) -> str.startsWith(start));
    add('stringEndsWith', (str:String, end:String) -> str.endsWith(end));
    add('stringSplit', (str:String, separator:String) -> str.split(separator));
    add('stringTrim', (str:String) -> str.trim());
    for (axis in ['X', 'Y'])
    {
      final x = axis == 'X';
      add('getMidpoint' + axis, (tag:String) -> pointComponent(sprite(tag).getMidpoint(), x));
      add('getGraphicMidpoint' + axis, (tag:String) -> pointComponent(sprite(tag).getGraphicMidpoint(), x));
      add('getScreenPosition' + axis, (tag:String, camera:String = 'game') -> pointComponent(sprite(tag).getScreenPosition(null, host.camera(camera)), x));
    }
    for (alias => target in [
      'objectPlayAnimation' => 'playAnim', 'luaSpritePlayAnimation' => 'playAnim',
      'luaSpriteMakeGraphic' => 'makeGraphic', 'setLuaSpriteCamera' => 'setObjectCamera',
      'setLuaSpriteScrollFactor' => 'setScrollFactor', 'scaleLuaSprite' => 'scaleObject',
      'luaSpriteAddAnimationByPrefix' => 'addAnimationByPrefix', 'luaSpriteAddAnimationByIndices' => 'addAnimationByIndices',
      'insertToCustomSubstate' => 'addToCustomSubstate'])
    {
      script.execute(alias + ' = ' + target, 'compatibility-alias'); names.set(alias, true);
    }
    add('getPropertyLuaSprite', (tag:String, property:String) -> get(tag + '.' + property));
    add('setPropertyLuaSprite', (tag:String, property:String, value:Dynamic) -> set(tag + '.' + property, value));
  }

  function installText():Void
  {
    add('makeLuaText', (tag:String, text:String = '', width:Float = 0, x:Float = 0, y:Float = 0) -> {
      var obj = new FlxText(x, y, width, text, 16); obj.font = Paths.font('vcr.ttf'); obj.cameras = [host.game.camHUD]; host.own(tag, obj, script);
    });
    add('addLuaText', (tag:String) -> addObject(tag, true));
    add('removeLuaText', (tag:String, destroy:Bool = true) -> host.removeObject(tag, destroy));
    for (name => field in ['String' => 'text', 'Size' => 'size', 'Width' => 'fieldWidth', 'Height' => 'fieldHeight', 'Italic' => 'italic', 'AutoSize' => 'autoSize'])
    {
      final property = field;
      add('setText' + name, (tag:String, value:Dynamic) -> { Reflect.setProperty(text(tag), property, value); return true; });
      if (['String', 'Size', 'Width'].contains(name)) add('getText' + name, (tag:String) -> Reflect.getProperty(text(tag), property));
    }
    add('getTextFont', (tag:String) -> text(tag).font);
    add('setTextFont', (tag:String, font:String) -> { var local = localPath('fonts/' + font); text(tag).font = FileSystem.exists(local) ? local : Paths.font(font); return true; });
    add('setTextColor', (tag:String, color:String) -> { text(tag).color = parseColor(color); return true; });
    add('setTextAlignment', (tag:String, alignment:String = 'left') -> { text(tag).alignment = cast alignment.toLowerCase(); return true; });
    add('setTextBorder', (tag:String, size:Float, color:String, style:String = 'outline') -> {
      var obj = text(tag); obj.borderSize = size; obj.borderColor = parseColor(color);
      obj.borderStyle = size <= 0 ? NONE : switch (style.toLowerCase()) { case 'shadow': SHADOW; case 'outline_fast': OUTLINE_FAST; default: OUTLINE; };
      return true;
    });
  }

  function installAudio():Void
  {
    add('playSound', (name:String, volume:Float = 1, tag:String = null) -> {
      var key = tag == null || tag == '' ? '__sound_' + script.id + '_' + (++nextSoundId) : tag;
      var old = host.sounds.get(key); if (old != null) { FlxG.sound.list.remove(old, true); old.destroy(); }
      var sound = new FlxSound().loadEmbedded(soundAsset(name, false));
      sound.volume = volume; host.sounds.set(key, sound); host.soundOwners.set(key, script); FlxG.sound.list.add(sound);
      sound.onComplete = () -> {
        if (host.sounds.get(key) == sound) { host.sounds.remove(key); host.soundOwners.remove(key); }
        FlxG.sound.list.remove(sound, true);
        sound.destroy();
        if (tag != null && tag != '') host.call('onSoundFinished', [tag]);
      };
      sound.play();
    });
    add('playMusic', (name:String, volume:Float = 1, loop:Bool = false) -> FlxG.sound.playMusic(soundAsset(name, true), volume, loop));
    add('stopSound', (tag:String) -> sound(tag).stop());
    add('pauseSound', (tag:String) -> sound(tag).pause());
    add('resumeSound', (tag:String) -> sound(tag).resume());
    for (name in ['Volume', 'Time', 'Pitch'])
    {
      final property = name.toLowerCase();
      add('getSound' + name, (tag:String = null) -> Reflect.getProperty(sound(tag), property));
      if (name != 'Pitch') add('setSound' + name, (tag:String, value:Float) -> Reflect.setProperty(sound(tag), property, value));
    }
    add('setSoundPitch', (tag:String, value:Float, doPause:Bool = false) -> {
      final target = sound(tag);
      final playing = target.playing;
      if (doPause && playing) target.pause();
      target.pitch = value;
      if (doPause && playing) target.resume();
    });
    add('soundFadeIn', (tag:String, duration:Float, from:Float = 0, to:Float = 1) -> sound(tag).fadeIn(duration, from, to));
    add('soundFadeOut', (tag:String, duration:Float, to:Float = 0) -> sound(tag).fadeOut(duration, to));
    add('soundFadeCancel', (tag:String) -> sound(tag).fadeTween?.cancel());
    add('musicFadeIn', (duration:Float, from:Float = 0, to:Float = 1) -> sound(null).fadeIn(duration, from, to));
    add('musicFadeOut', (duration:Float, to:Float = 0) -> sound(null).fadeOut(duration, to));
    add('precacheImage', (name:String) -> { FlxG.bitmap.add(imageAsset(name)); });
    add('precacheSound', (name:String) -> { FlxG.sound.cache(soundAsset(name, false)); });
    add('precacheMusic', (name:String) -> { FlxG.sound.cache(soundAsset(name, true)); });
  }

  function installInput():Void
  {
    for (kind in ['Pressed', 'JustPressed', 'Released'])
    {
      final field = kind == 'Pressed' ? 'pressed' : kind == 'JustPressed' ? 'justPressed' : 'justReleased';
      add('gamepad' + kind, (id:Int, button:String) -> {
        var pad = FlxG.gamepads.getByID(id);
        return pad != null && Reflect.getProperty(Reflect.getProperty(pad, field), button.toUpperCase()) == true;
      });
    }
    add('anyGamepadPressed', (button:String) -> FlxG.gamepads.anyPressed(button));
    add('anyGamepadJustPressed', (button:String) -> FlxG.gamepads.anyJustPressed(button));
    add('anyGamepadReleased', (button:String) -> FlxG.gamepads.anyJustReleased(button));
    add('gamepadAnalogX', (id:Int, leftStick:Bool = true) -> {
      var pad = FlxG.gamepads.getByID(id);
      return pad == null ? 0.0 : pad.getXAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
    });
    add('gamepadAnalogY', (id:Int, leftStick:Bool = true) -> {
      var pad = FlxG.gamepads.getByID(id);
      return pad == null ? 0.0 : pad.getYAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
    });
    for (kind in ['Pressed', 'JustPressed', 'Released'])
    {
      final state:flixel.input.FlxInput.FlxInputState = kind == 'Pressed' ? PRESSED : kind == 'JustPressed' ? JUST_PRESSED : JUST_RELEASED;
      add('keyboard' + kind, (key:String) -> FlxG.keys.checkStatus(FlxKey.fromString(key.toUpperCase()), state));
      add('key' + kind, (key:String) -> {
        var name = key.toUpperCase();
        var suffix = state == JUST_PRESSED ? '_P' : state == JUST_RELEASED ? '_R' : '';
        if (['LEFT', 'DOWN', 'UP', 'RIGHT'].contains(name)) name = 'NOTE_' + name;
        return Reflect.getProperty(host.game.controls, name + suffix) == true;
      });
    }
    add('mousePressed', (button:String = 'left') -> mouse(button, 'pressed'));
    add('mouseClicked', (button:String = 'left') -> mouse(button, 'justPressed'));
    add('mouseReleased', (button:String = 'left') -> mouse(button, 'justReleased'));
    add('getMouseX', (camera:String = 'game') -> pointComponent(FlxG.mouse.getWorldPosition(host.camera(camera)), true));
    add('getMouseY', (camera:String = 'game') -> pointComponent(FlxG.mouse.getWorldPosition(host.camera(camera)), false));
  }

  function installFiles():Void
  {
    add('checkFileExists', (name:String, absolute:Bool = false) -> FileSystem.exists(localPath(name)));
    add('getTextFromFile', (name:String, ignoreMods:Bool = false) -> ignoreMods ? funkin.Assets.getText(Paths.file(name)) : File.getContent(localPath(name)));
    add('saveFile', (name:String, content:String, absolute:Bool = false) -> { var path = localPath(name); FileSystem.createDirectory(Path.directory(path)); File.saveContent(path, content); return true; });
    add('deleteFile', (name:String, ignoreMods:Bool = false) -> { var path = localPath(name); if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) return false; FileSystem.deleteFile(path); return true; });
    add('directoryFileList', (name:String) -> FileSystem.readDirectory(localPath(name)));
    add('initSaveData', (name:String, folder:String = 'psychenginemods') -> {
      if (host.game.isDiagnosticPlaytest)
      {
        if (!diagnosticSaves.exists(name)) diagnosticSaves.set(name, haxe.Json.stringify([folder, name]));
        return;
      }
      if (saves.exists(name)) return;
      var save = new FlxSave();
      var namespace = haxe.crypto.Sha256.encode(script.root).substr(0, 16);
      if (!save.bind(name.replace('/', '_').replace('\\', '_'), 'psychlua/' + namespace + '/' + folder.replace('/', '_').replace('\\', '_'))) throw 'Could not open save $name';
      saves.set(name, save);
    });
    add('getDataFromSave', (name:String, field:String, fallback:Dynamic = null) -> {
      var session = host.game.diagnosticSession;
      if (session != null) return session.getSave('psych', script.root, diagnosticSlot(name), field, fallback) ?? fallback;
      var value = Reflect.getProperty(save(name).data, field);
      return value == null ? fallback : value;
    });
    add('setDataFromSave', (name:String, field:String, value:Dynamic) -> {
      var session = host.game.diagnosticSession;
      if (session != null)
      {
        session.setSave('psych', script.root, diagnosticSlot(name), field, value);
        return true;
      }
      Reflect.setProperty(save(name).data, field, value);
      return save(name).flush();
    });
    add('flushSaveData', (name:String) -> {
      if (!host.game.isDiagnosticPlaytest) return save(name).flush();
      diagnosticSlot(name);
      return true;
    });
    add('eraseSaveData', (name:String) -> {
      var session = host.game.diagnosticSession;
      if (session == null) return save(name).erase();
      session.eraseSave('psych', script.root, diagnosticSlot(name));
      return true;
    });
  }

  function diagnosticSlot(name:String):String
  {
    return diagnosticSaves.get(name) ?? throw 'Call initSaveData first: $name';
  }

  function installShaders():Void
  {
    add('initLuaShader', initShader);
    add('setSpriteShader', (tag:String, name:String) -> {
      if (!shaderSources.exists(name) && !initShader(name)) return false;
      var sources = shaderSources.get(name);
      var shader = new FlxRuntimeShader(sources[0], sources[1]);
      var target:Dynamic = get(tag);
      if (Std.isOfType(target, flixel.FlxCamera)) { (target : flixel.FlxCamera).filters = [new openfl.filters.ShaderFilter(shader)]; return true; }
      sprite(tag).shader = shader; return true;
    });
    add('removeSpriteShader', (tag:String) -> {
      var target:Dynamic = get(tag);
      if (Std.isOfType(target, flixel.FlxCamera)) { (target : flixel.FlxCamera).filters = []; return true; }
      sprite(tag).shader = null; return true;
    });
    for (kind in ['Float', 'Int', 'Bool', 'FloatArray', 'IntArray', 'BoolArray'])
    {
      final type = kind;
      add('setShader' + type, (tag:String, property:String, value:Dynamic) -> {
        var shader = runtimeShader(tag); var method = Reflect.field(shader, 'set' + type);
        Reflect.callMethod(shader, method, [property, value]); return true;
      });
      add('getShader' + type, (tag:String, property:String) -> {
        var shader = runtimeShader(tag); return Reflect.callMethod(shader, Reflect.field(shader, 'get' + type), [property]);
      });
    }
    add('setShaderSampler2D', (tag:String, property:String, image:String) -> runtimeShader(tag).setBitmapData(property, FlxG.bitmap.add(imageAsset(image)).bitmap));
  }

  function installScripts():Void
  {
    add('runHaxeCode', (code:String, variables:Dynamic = null, func:String = null, args:Array<Dynamic> = null) -> {
      if (hscript == null) hscript = new PsychLuaHScript(script);
      var result = hscript.run(code, variables);
      if (hscript.lastRunSucceeded && func != null && func != '') return hscript.call(func, args ?? [])?.returnValue;
      return result;
    });
    add('runHaxeFunction', (name:String, args:Array<Dynamic> = null) -> {
      if (hscript == null) throw 'Call runHaxeCode first';
      return hscript.call(name, args ?? [])?.returnValue;
    });
    add('addHaxeLibrary', (name:String, packageName:String = '') -> {
      if (hscript == null) hscript = new PsychLuaHScript(script);
      var path = packageName == '' ? name : packageName + '.' + name;
      return hscript.addLibrary(path, name);
    });
    add('getGlobalFromScript', (name:String, field:String) -> {
      var target = findScript(name);
      if (target == null) throw 'Script is not loaded: $name';
      return target.get(field);
    });
    add('setGlobalFromScript', (name:String, field:String, value:Dynamic) -> {
      var target = findScript(name);
      if (target == null) throw 'Script is not loaded: $name';
      target.set(field, value);
    });
    add('close', () -> { script.closed = true; return true; });
    add('getRunningScripts', () -> [for (entry in host.scripts) if (!entry.closed) entry.path]);
    add('isRunning', (name:String) -> findScript(name) != null);
    add('addLuaScript', (name:String, allowDuplicate:Bool = false) -> { var path = scriptPath(name); return host.load(path, script.root, allowDuplicate); });
    add('removeLuaScript', (name:String) -> { var entry = findScript(name); if (entry == null) return false; entry.closed = true; return true; });
    add('callScript', (name:String, hook:String, args:Array<Dynamic> = null) -> { var entry = findScript(name); if (entry == null) throw 'Script is not loaded: $name'; return entry.call(hook, args ?? []); });
    for (name in ['callOnLuas', 'callOnScripts'])
    {
      final includeHScripts = name == 'callOnScripts';
      add(name, (hook:String, args:Array<Dynamic> = null, ignoreStops:Bool = false, ignoreSelf:Bool = true, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null) -> {
        var result:Dynamic = PsychLuaScript.CONTINUE;
        for (entry in host.scripts.copy())
        {
          if (entry.closed || (ignoreSelf && entry == script) || (exclusions != null && exclusions.contains(entry.path))) continue;
          var value:Dynamic = entry.call(hook, args ?? []);
          if (excludeValues != null && excludeValues.contains(value)) continue;
          if (value != PsychLuaScript.CONTINUE) result = value;
          if (!ignoreStops && value == PsychLuaScript.STOP_ALL) return result;
          if (!ignoreStops && value == PsychLuaScript.STOP_LUA) break;
        }
        if (includeHScripts)
        {
          if (!ignoreStops && (result == PsychLuaScript.STOP || result == PsychLuaScript.STOP_HSCRIPT || result == PsychLuaScript.STOP_ALL)) return result;
          var value:Dynamic = host.callHScripts(hook, args ?? [], ignoreStops, exclusions, excludeValues);
          if (value != PsychLuaScript.CONTINUE) result = value;
        }
        return result;
      });
    }
    for (name in ['setOnLuas', 'setOnScripts'])
    {
      final includeHScripts = name == 'setOnScripts';
      add(name, (field:String, value:Dynamic, ignoreSelf:Bool = false, exclusions:Array<String> = null) -> {
        for (entry in host.scripts) if ((!ignoreSelf || entry != script) && (exclusions == null || !exclusions.contains(entry.path))) entry.set(field, value);
        if (includeHScripts) host.setOnHScripts(field, value, exclusions);
      });
    }
    add('reloadLuaScripts', () -> { host.reloadRequested = true; return true; });
    add('setLuaAutoReload', (enabled:Bool) -> host.autoReload = enabled);
    add('isLuaFunctionSupported', (name:String) -> name != 'setTimeBarColors' && script.hasCallback(name));
  }

  function installCompat():Void
  {
    add('addToGroup', (group:String, tag:String, index:Int = -1) -> {
      var object = get(tag);
      if (!Std.isOfType(object, FlxBasic)) throw 'Object is not a Flixel object: $tag';
      var target:Dynamic = get(group);
      if (target == object) throw 'Cannot add a group to itself: $group';
      var members = groupMembers(target);
      if (members == null) throw 'Object is not a group: $group';
      if (members.contains(object)) return false;
      host.detachObject(tag);
      host.game.remove(cast object, true);
      if (Std.isOfType(target, Array))
      {
        if (index < 0 || index >= members.length) members.push(object);
        else members.insert(index, object);
      }
      else if (index < 0) target.add(object);
      else target.insert(Std.int(Math.min(index, members.length)), object);
      if (host.objects.get(tag) == object) host.containers.set(tag, target);
      return true;
    });
    add('removeFromGroup', (group:String, index:Int = -1, tag:String = null, destroy:Bool = true) -> {
      var target:Dynamic = get(group);
      var members = groupMembers(target);
      if (members == null) throw 'Object is not a group: $group';
      var object:Dynamic = tag == null || tag == '' ? null : get(tag);
      if (object == null && index >= 0 && index < members.length) object = members[index];
      if (object == null || !members.contains(object)) return false;
      if (Std.isOfType(target, Array)) members.remove(object);
      else target.remove(object, true);
      var owned = [for (key => value in host.objects) if (value == object) key];
      for (key in owned) if (host.containers.get(key) == target) host.containers.remove(key);
      if (destroy)
      {
        if (owned.length > 0) for (key in owned) host.removeObject(key, true);
        else if (Std.isOfType(object, FlxBasic)) cast(object, FlxBasic).destroy();
      }
      return true;
    });
    add('makeFlxAnimateSprite', (tag:String, x:Float = 0, y:Float = 0, folder:String = null) -> {
      var object = new FunkinSprite(x, y);
      try { if (folder != null && folder != '') loadAnimate(object, folder); }
      catch (error:Dynamic) { object.destroy(); throw error; }
      host.own(tag.replace('.', ''), object, script);
      return true;
    });
    add('loadAnimateAtlas', (tag:String, folder:String, spriteJson:String = null, animationJson:String = null) -> {
      if ((spriteJson != null && spriteJson != '') || (animationJson != null && animationJson != ''))
        throw 'Custom Animate JSON filenames are not supported; use Animation.json and spritemap JSON files';
      loadAnimate(atlasSprite(tag), folder);
      return true;
    });
    add('addAnimationBySymbol', (tag:String, name:String, symbol:String, fps:Float = 24, loop:Bool = false, x:Float = 0, y:Float = 0) -> {
      var object = atlasSprite(tag);
      object.anim.addBySymbol(name, symbol, fps, loop);
      if (object.animation.getByName(name) == null) return false;
      setAnimateOffset(object, name, x, y);
      if (object.animation.curAnim == null) playAnim(tag, name, true, false, 0);
      return true;
    });
    add('addAnimationBySymbolIndices', (tag:String, name:String, symbol:String, indices:Dynamic = null, fps:Float = 24, loop:Bool = false, x:Float = 0, y:Float = 0) -> {
      var object = atlasSprite(tag);
      object.anim.addBySymbolIndices(name, symbol, parseIndices(indices), fps, loop);
      if (object.animation.getByName(name) == null) return false;
      setAnimateOffset(object, name, x, y);
      if (object.animation.curAnim == null) playAnim(tag, name, true, false, 0);
      return true;
    });
    add('loadMultipleFrames', (tag:String, images:Array<String>) -> {
      if (images == null || images.length == 0) return false;
      var frames:FlxAtlasFrames = null;
      var loaded:Array<FlxAtlasFrames> = [];
      for (image in images)
      {
        var atlas = atlasFor(image, 'auto');
        if (atlas == null) throw 'Atlas not found: $image';
        if (loaded.contains(atlas)) continue;
        loaded.push(atlas);
        if (frames == null) frames = new FlxAtlasFrames(atlas.parent);
        frames.addAtlas(atlas, true);
      }
      sprite(tag).frames = frames;
      return true;
    });
    add('exitSong', (skipTransition:Bool = false) -> {
      if (skipTransition)
      {
        FlxTransitionableState.skipNextTransIn = true;
        FlxTransitionableState.skipNextTransOut = true;
      }
      var story = funkin.play.PlayStatePlaylist.isStoryMode;
      if (story) funkin.play.PlayStatePlaylist.reset();
      host.game.deathCounter = 0;
      if (story) FlxG.switchState(() -> new funkin.ui.story.StoryMenuState());
      else FlxG.switchState(() -> funkin.ui.freeplay.FreeplayState.build());
      return true;
    });
    add('loadSong', (name:String = null, difficultyNum:Int = -1) -> {
      var song = name == null || name == '' ? host.game.currentSong : funkin.data.song.SongRegistry.instance.fetchEntry(songId(name));
      if (song == null) throw 'Song not found: $name';
      var variation = host.game.currentVariation;
      if (!song.variations.contains(variation)) variation = funkin.util.Constants.DEFAULT_VARIATION;
      var difficulties = song.listDifficulties(variation);
      if (difficulties.length == 0) throw 'Song has no playable difficulties: $name ($variation)';
      var difficulty = difficultyNum >= 0 && difficultyNum < difficulties.length ? difficulties[difficultyNum] : host.game.currentDifficulty;
      if (!difficulties.contains(difficulty)) difficulty = difficulties[0];
      FlxG.sound.music?.stop();
      funkin.ui.transition.LoadingState.loadPlayState({
        targetSong: song,
        targetDifficulty: difficulty,
        targetVariation: variation,
        practiceMode: host.game.isPracticeMode,
        botPlayMode: host.game.isBotPlayMode
      }, true);
      return true;
    });
    add('getModSetting', (tag:String, modName:String = null) -> modSetting(script.root, tag, modName));
    add('setRatingPercent', (value:Float) -> { host.setRating(value, null, null); return true; });
    add('setRatingName', (value:String) -> { host.setRating(null, value, null); return true; });
    add('setRatingFC', (value:String) -> { host.setRating(null, null, value); return true; });
    add('updateScoreText', () -> { host.game.updateScoreText(); return true; });
    add('setTimeBarColors', (left:String = null, right:String = null) -> {
      throw 'setTimeBarColors is unavailable: V-Slice does not have a Psych time bar';
    });
    add('setHealthBarColors', (left:String = null, right:String = null) -> {
      host.setHealthBarColors(left == null || left == '' ? null : parseColor(left), right == null || right == '' ? null : parseColor(right));
      return true;
    });
    add('startDialogue', (file:String, music:String = null) -> {
      var id = Path.withoutExtension(Path.withoutDirectory(file ?? ''));
      if (id == '' || !funkin.data.dialogue.ConversationRegistry.instance.hasEntry(id)) throw 'Conversation not found: $file';
      if (music != null && music != '') FlxG.sound.playMusic(soundAsset(music, true));
      host.game.startConversation(id);
      return true;
    });
    add('startVideo', (file:String, canSkip:Bool = true, forMidSong:Bool = false, loop:Bool = false, playOnLoad:Bool = true) -> {
      #if FEATURE_VIDEO_PLAYBACK
      if (!canSkip || loop || !playOnLoad) throw 'This video backend supports skippable, non-looping, immediately played cutscenes only';
      var path = Paths.videos(file);
      if (!openfl.Assets.exists(path)) throw 'Video not found: $file';
      var assetPath = funkin.assets.Paths.file(Paths.stripLibrary(path), haxe.io.Path.extension(path), false, Paths.getLibrary(path));
      PlayState.instance?.cutscenePlayer.playVideoCutscene(file, assetPath);
      return true;
      #else
      if (!forMidSong) host.game.startCountdown();
      return false;
      #end
    });
    add('addHScript', (name:String, ignoreAlreadyRunning:Bool = false) -> {
      var path = hscriptPath(name);
      if (!FileSystem.exists(path)) throw 'HScript not found: $name';
      if (host.findHScript(path) != null)
      {
        if (!ignoreAlreadyRunning) return false;
        host.unloadHScript(path);
      }
      return host.loadHScript(path, script);
    });
    add('removeHScript', (name:String) -> host.unloadHScript(hscriptPath(name)));
    add('callOnHScript', (hook:String, args:Array<Dynamic> = null, ignoreStops:Bool = false, ignoreSelf:Bool = true, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null) ->
      host.callHScripts(hook, args ?? [], ignoreStops, exclusions, excludeValues));
    add('setOnHScript', (field:String, value:Dynamic, ignoreSelf:Bool = false, exclusions:Array<String> = null) -> {
      final excluded = exclusions == null ? [] : exclusions.copy();
      if (ignoreSelf && !excluded.contains(script.path)) excluded.push(script.path);
      host.setOnHScripts(field, value, excluded);
      return true;
    });
  }

  public static function modSetting(root:String, tag:String, modName:String = null):Dynamic
  {
    var folder = root;
    if (modName != null && modName != '')
    {
      if (modName.contains('..') || modName.contains('/') || modName.contains('\\') || modName.contains(':') || Path.isAbsolute(modName))
        throw 'Expected a mod folder name: $modName';
      folder = Path.normalize(PolymodHandler.MOD_FOLDER + '/' + modName);
    }
    var file = folder + '/data/settings.json';
    if (!FileSystem.exists(file) || FileSystem.isDirectory(file)) throw 'Mod settings not found: $file';
    var stored:Dynamic = funkin.save.Save.instance.getModOptions('PsychLuaModSettings');
    var modValues:Dynamic = stored == null ? null : Reflect.field(stored, Path.withoutDirectory(Path.removeTrailingSlashes(folder)));
    if (modValues != null && Reflect.hasField(modValues, tag)) return Reflect.field(modValues, tag);
    var parsed:Dynamic = haxe.Json.parse(File.getContent(file));
    if (!Std.isOfType(parsed, Array)) throw 'Mod settings must be a JSON array: $file';
    for (entry in cast(parsed, Array<Dynamic>))
    {
      if (entry == null || Reflect.field(entry, 'save') != tag) continue;
      if (Reflect.field(entry, 'type') == 'keybind')
        return {keyboard: Reflect.field(entry, 'keyboard') ?? 'NONE', gamepad: Reflect.field(entry, 'gamepad') ?? 'NONE'};
      return Reflect.field(entry, 'value');
    }
    return null;
  }

  function atlasSprite(tag:String):FunkinSprite
  {
    var object = get(tag);
    if (!Std.isOfType(object, FunkinSprite)) throw 'Animate sprite not found: $tag';
    return cast object;
  }

  function loadAnimate(object:FunkinSprite, folder:String):Void
  {
    if (folder == null || folder == '') throw 'Animate atlas folder must not be empty';
    var separator = folder.indexOf(':');
    if (separator >= 0) object.loadTextureAtlas(folder.substr(separator + 1), folder.substr(0, separator));
    else
    {
      var path = Paths.file('images/$folder/Animation.json');
      object.loadTextureAtlas(folder, Paths.getLibrary(path));
    }
  }

  function setAnimateOffset(object:FunkinSprite, name:String, x:Float, y:Float):Void
  {
    var offsets = animateOffsets.get(object);
    if (offsets == null) { offsets = []; animateOffsets.set(object, offsets); }
    offsets.set(name, [x, y]);
  }

  static function parseIndices(indices:Dynamic):Array<Int>
  {
    if (indices == null) return [0];
    var values:Array<Dynamic> = Std.isOfType(indices, Array) ? cast indices : cast Std.string(indices).split(',');
    var result:Array<Int> = [];
    for (part in values)
    {
      var value = Std.parseInt(Std.string(part).trim());
      if (value == null || value < 0) throw 'Invalid animation index: $part';
      result.push(value);
    }
    return result;
  }

  static function songId(name:String):String
  {
    return ~/[^a-z0-9-]+/g.replace(name.trim().toLowerCase().replace(' ', '-'), '');
  }

  function hscriptPath(name:String):String
  {
    if (name == null || name == '') throw 'HScript path must not be empty';
    if (!name.toLowerCase().endsWith('.hx')) name += '.hx';
    return localPath(name);
  }

  function localPath(relative:String):String
  {
    if (relative == null || Path.isAbsolute(relative)) throw 'Expected a path relative to this mod';
    var root = Path.normalize(script.root).replace('\\', '/');
    var path = Path.normalize(root + '/' + relative).replace('\\', '/');
    if (path != root && !path.startsWith(root + '/')) throw 'Path is outside this mod: $relative';
    return path;
  }

  function scriptPath(name:String):String
  {
    if (!name.toLowerCase().endsWith('.luap') && !name.toLowerCase().endsWith('.luapg')) name += '.luap';
    return localPath(name);
  }

  function findScript(name:String):PsychLuaScript
  {
    var path = Path.isAbsolute(name) ? Path.normalize(name).replace('\\', '/') : scriptPath(name);
    for (entry in host.scripts) if (!entry.closed && entry.path == path) return entry;
    return null;
  }

  function assetPath(relative:String):String
  {
    if (assetPaths.exists(relative)) return assetPaths.get(relative);
    var exact = localPath(relative);
    if (FileSystem.exists(exact)) { assetPaths.set(relative, exact); return exact; }
    var current = Path.normalize(script.root).replace('\\', '/');
    for (part in relative.replace('\\', '/').split('/'))
    {
      if (!FileSystem.exists(current) || !FileSystem.isDirectory(current)) return exact;
      var next = current + '/' + part;
      if (!FileSystem.exists(next))
      {
        var matches = [for (entry in FileSystem.readDirectory(current)) if (entry.toLowerCase() == part.toLowerCase()) entry];
        if (matches.length != 1) return exact;
        next = current + '/' + matches[0];
      }
      current = next;
    }
    assetPaths.set(relative, current);
    return current;
  }

  function imageAsset(name:String):Dynamic
  {
    var local = assetPath('images/' + name + '.png');
    if (!FileSystem.exists(local)) return Paths.image(name);
    var graphic = FlxG.bitmap.get(local);
    if (graphic != null) return graphic;
    var bitmap = BitmapData.fromFile(local);
    if (bitmap == null) throw 'Could not decode image: $local';
    return FlxG.bitmap.add(bitmap, false, local);
  }

  function soundAsset(name:String, music:Bool):flixel.system.FlxAssets.FlxSoundAsset
  {
    var local = assetPath((music ? 'music/' : 'sounds/') + name + '.ogg');
    return FileSystem.exists(local) ? openfl.media.Sound.fromFile(local) : music ? Paths.music(name) : Paths.sound(name);
  }

  function loadFrames(obj:FlxSprite, image:String, type:String):Void
  {
    obj.frames = atlasFor(image, type);
  }

  function atlasFor(image:String, type:String):FlxAtlasFrames
  {
    var xml = assetPath('images/' + image + '.xml');
    var txt = assetPath('images/' + image + '.txt');
    if (type == 'packer' || (type == 'auto' && FileSystem.exists(txt))) return FlxAtlasFrames.fromSpriteSheetPacker(imageAsset(image), File.getContent(txt));
    return FileSystem.exists(xml) ? FlxAtlasFrames.fromSparrow(imageAsset(image), File.getContent(xml)) : Paths.getSparrowAtlas(image);
  }

  function makeSprite(tag:String, image:String, x:Float, y:Float, animated:Bool, type:String = 'sparrow'):Void
  {
    var obj = new PsychLuaSprite(x, y);
    host.own(tag, obj, script);
    if (animated && host.game.currentStage != null)
    {
      for (character in [host.game.currentStage.getBoyfriend(), host.game.currentStage.getDad(), host.game.currentStage.getGirlfriend()])
      {
        if (Std.isOfType(character, funkin.play.character.SparrowCharacter) && character.getAssetPath() == image)
        {
          obj.frames = character.frames;
          obj.animation.copyFrom(character.animation);
          obj.antialiasing = character.antialiasing;
          return;
        }
      }
    }
    if (image != null && image != '') { if (animated) loadFrames(obj, image, type); else obj.loadGraphic(imageAsset(image)); }
  }

  function addObject(tag:String, front:Bool):Bool
  {
    var obj = get(tag);
    if (!Std.isOfType(obj, FlxBasic)) throw 'Object is not a Flixel object: $tag';
    if (host.game.members.contains(obj)) return false;
    host.detachObject(tag);
    cast(obj, FlxBasic).zIndex = front ? 2000 : (host.game.currentStage?.zIndex ?? 0) - 1;
    if (front) host.game.add(cast obj);
    else host.game.insert(Std.int(Math.max(0, host.game.members.indexOf(host.game.currentStage))), cast obj);
    return true;
  }

  function sprite(tag:String):FlxSprite
  {
    var obj = get(tag); if (!Std.isOfType(obj, FlxSprite)) throw 'Sprite not found: $tag'; return cast obj;
  }

  function text(tag:String):FlxText
  {
    var obj = get(tag); if (!Std.isOfType(obj, FlxText)) throw 'Text not found: $tag'; return cast obj;
  }

  function sound(tag:String):FlxSound
  {
    var obj = tag == null || tag == '' ? FlxG.sound.music : host.sounds.get(tag);
    if (obj == null) throw 'Sound not found: $tag'; return obj;
  }

  function save(name:String):FlxSave
  {
    var result = saves.get(name); if (result == null) throw 'Call initSaveData first: $name'; return result;
  }

  function runtimeShader(tag:String):FlxRuntimeShader
  {
    var target:Dynamic = get(tag);
    var shader:Dynamic = null;
    if (Std.isOfType(target, flixel.FlxCamera))
    {
      var filters = (target : flixel.FlxCamera).filters;
      if (filters != null) for (filter in filters) if (Std.isOfType(filter, openfl.filters.ShaderFilter)) { shader = (cast filter : openfl.filters.ShaderFilter).shader; break; }
    }
    else shader = sprite(tag).shader;
    if (!Std.isOfType(shader, FlxRuntimeShader)) throw 'No runtime shader on $tag'; return cast shader;
  }

  function initShader(name:String):Bool
  {
    var frag = localPath('shaders/' + name + '.frag'); var vert = localPath('shaders/' + name + '.vert');
    if (!FileSystem.exists(frag) && !FileSystem.exists(vert)) return false;
    shaderSources.set(name, [FileSystem.exists(frag) ? File.getContent(frag) : null, FileSystem.exists(vert) ? File.getContent(vert) : null]);
    return true;
  }

  function playAnim(tag:String, name:String, forced:Bool, reverse:Bool, frame:Int):Bool
  {
    var obj = sprite(tag);
    if (Std.isOfType(obj, PsychLuaSprite)) cast(obj, PsychLuaSprite).playAnim(name, forced, reverse, frame);
    else if (Std.isOfType(obj, Bopper)) cast(obj, Bopper).playAnimation(name, forced, false, reverse);
    else obj.animation.play(name, forced, reverse, frame);
    if (Std.isOfType(obj, FunkinSprite))
    {
      var offset = animateOffsets.get(cast obj)?.get(name);
      if (offset != null) obj.offset.set(offset[0], offset[1]);
    }
    return true;
  }

  function addIndices(tag:String, name:String, prefix:String, indices:String, fps:Float, loop:Bool):Void
  {
    var frames:Array<Int> = [];
    for (part in indices.split(',')) { var value = Std.parseInt(part.trim()); if (value == null) throw 'Invalid animation index: $part'; frames.push(value); }
    sprite(tag).animation.addByIndices(name, prefix, frames, '', fps, loop);
  }

  function tween(tag:String, target:String, values:Dynamic, duration:Float, options:Dynamic):Void
  { tweenObject(tag, get(target), values, duration, options, target); }

  function tweenObject(tag:String, object:Dynamic, values:Dynamic, duration:Float, options:Dynamic, target:String):Void
  {
    if (object == null) throw 'Tween target not found: $target';
    if (values == null || duration < 0) throw 'Invalid tween parameters';
    host.tweens.get(tag)?.cancel(); host.tweenOwners.set(tag, script);
    var kind:flixel.tweens.FlxTween.FlxTweenType = switch (Std.string(options?.type).toLowerCase())
    { case 'looping': LOOPING; case 'pingpong': PINGPONG; case 'backward': BACKWARD; case 'persist': PERSIST; default: ONESHOT; };
    host.tweens.set(tag, FlxTween.tween(object, values, duration, {
      type: kind, ease: easeFor(options?.ease ?? 'linear'), startDelay: options?.startDelay ?? 0, loopDelay: options?.loopDelay ?? 0,
      onStart: tween -> { if (options?.onStart != null) script.call(options.onStart, [tag, target]); },
      onUpdate: tween -> { if (options?.onUpdate != null) script.call(options.onUpdate, [tag, target]); },
      onComplete: tween -> {
        if (kind != LOOPING && kind != PINGPONG) { host.tweens.remove(tag); host.tweenOwners.remove(tag); }
        if (options?.onComplete != null) script.call(options.onComplete, [tag, target]);
        else host.call('onTweenCompleted', [tag, target]);
      }
    }));
  }

  function finishTween(tag:String, target:String):Void
  { host.tweens.remove(tag); host.tweenOwners.remove(tag); host.call('onTweenCompleted', [tag, target]); }

  static function easeFor(name:String):Float->Float
  {
    var method:Dynamic = Reflect.field(FlxEase, name);
    if (method == null) throw 'Unknown easing: $name'; return cast method;
  }

  static function parseColor(value:String):FlxColor
  {
    var color = FlxColor.fromString(value.startsWith('#') || value.startsWith('0x') ? value : '#' + value);
    if (color == null) color = FlxColor.fromString(value);
    if (color == null) throw 'Invalid color: $value'; return color;
  }

  static function characterName(name:String):String
  { return switch (name.toLowerCase()) { case 'bf', 'boyfriend', '0': 'boyfriend'; case 'gf', 'girlfriend', '2': 'gf'; default: 'dad'; }; }

  static function pointComponent(point:FlxPoint, x:Bool):Float
  { var value = x ? point.x : point.y; point.put(); return value; }

  function mouse(button:String, property:String):Bool
  { return Reflect.getProperty(FlxG.mouse, property + (button == 'right' ? 'Right' : button == 'middle' ? 'Middle' : '')) == true; }

  function tokens(path:String):Array<String>
  {
    var parts = path.replace('[', '.').replace(']', '').split('.');
    return [for (part in parts) if (part != '') part.replace('"', '').replace("'", '')];
  }

  function read(object:Dynamic, field:String, maps:Bool):Dynamic
  {
    if (object == null) throw 'Cannot read $field from a missing object';
    if (Std.isOfType(object, funkin.play.character.BaseCharacter))
    {
      var character:funkin.play.character.BaseCharacter = cast object;
      switch (field)
      {
        case 'imageFile': return character.getAssetPath();
        case 'curCharacter': return character.characterId;
        case 'healthColorArray': return host.healthColor(character);
        default:
      }
    }
    if (host.noteOptions.supports(field) && host.noteOptions.data(object) != null) return host.noteOptions.read(object, field);
    if (Std.isOfType(object, Array))
    {
      if (field == 'length') return cast(object, Array<Dynamic>).length;
      var index = Std.parseInt(field); if (index == null) throw 'Invalid array index: $field'; return cast(object, Array<Dynamic>)[index];
    }
    if (Std.isOfType(object, NoteSprite))
    {
      var note:NoteSprite = cast object;
      switch (field) { case 'noteData': return cast(note.direction, Int); case 'noteType': return note.kind; case 'mustPress': return note.noteData.getMustHitNote(); case 'isSustainNote': return false; case 'sustainLength': return note.length; default: }
    }
    if (Std.isOfType(object, funkin.play.notes.SustainTrail))
    {
      var hold:funkin.play.notes.SustainTrail = cast object;
      switch (field) { case 'noteData': return cast(hold.noteDirection, Int); case 'noteType': return hold.noteData?.kind ?? ''; case 'mustPress': return hold.noteData?.getMustHitNote() ?? false; case 'isSustainNote': return true; default: }
    }
    if (Std.isOfType(object, funkin.data.song.SongData.SongNoteDataRaw))
    {
      var data:funkin.data.song.SongData.SongNoteDataRaw = cast object;
      switch (field) { case 'strumTime': return data.time; case 'noteData': return data.data % 4; case 'mustPress': return data.data < 4; case 'noteType': return data.kind; case 'sustainLength': return data.length; case 'isSustainNote': return false; default: }
    }
    if (maps && Std.isOfType(object, haxe.ds.StringMap)) return cast(object, Map<String, Dynamic>).get(field);
    return Reflect.getProperty(object, field);
  }

  function write(object:Dynamic, field:String, value:Dynamic, maps:Bool):Void
  {
    if (object == null) throw 'Cannot write $field on a missing object';
    if (object == host.game && field == 'isCameraOnForcedPos') { host.cameraForced = value == true; return; }
    if (Std.isOfType(object, funkin.play.character.BaseCharacter) && field == 'healthColorArray')
    {
      host.setHealthColor(cast object, value);
      return;
    }
    if (host.noteOptions.supports(field) && host.noteOptions.data(object) != null)
    {
      host.noteOptions.write(object, field, value, script.root);
      return;
    }
    if (Std.isOfType(object, Array))
    {
      var index = Std.parseInt(field); var array:Array<Dynamic> = cast object;
      if (index == null || index < 0 || index >= array.length) throw 'Invalid array index: $field'; array[index] = value; return;
    }
    if (Std.isOfType(object, NoteSprite)) field = switch (field) { case 'noteData': 'direction'; case 'noteType': 'kind'; case 'sustainLength': 'length'; default: field; };
    if (Std.isOfType(object, funkin.data.song.SongData.SongNoteDataRaw))
    {
      var data:funkin.data.song.SongData.SongNoteDataRaw = cast object;
      switch (field)
      {
        case 'noteData': data.data = Std.int(data.data / 4) * 4 + Std.int(value) % 4; return;
        case 'mustPress': data.data = data.data % 4 + (value == true ? 0 : 4); return;
        default:
      }
      field = switch (field) { case 'strumTime': 'time'; case 'noteType': 'kind'; case 'sustainLength': 'length'; default: field; };
    }
    if (maps && Std.isOfType(object, haxe.ds.StringMap)) cast(object, Map<String, Dynamic>).set(field, value);
    else Reflect.setProperty(object, field, value);
  }

  function get(path:String, parent:Dynamic = null, maps:Bool = false):Dynamic
  {
    var parts = tokens(path);
    if (parts.length == 0)
    {
      if (parent != null) return parent;
      return host.game;
    }
    var obj = parent == null ? host.rootObject(parts.shift()) : parent;
    for (part in parts) obj = read(obj, part, maps); return obj;
  }

  function set(path:String, value:Dynamic, parent:Dynamic = null, maps:Bool = false):Dynamic
  {
    var parts = tokens(path); if (parts.length == 0) throw 'Empty property path';
    var field = parts.pop(); var obj:Dynamic = parent;
    if (obj == null) obj = host.game;
    if (parent == null && parts.length > 0) obj = host.rootObject(parts.shift());
    for (part in parts) obj = read(obj, part, maps);
    write(obj, field, value, maps); return value;
  }

  function classFor(name:String):Class<Dynamic>
  {
    name = switch (name) { case 'states.PlayState', 'PlayState': 'funkin.play.PlayState'; case 'backend.Conductor', 'Conductor': 'funkin.Conductor'; case 'backend.ClientPrefs', 'ClientPrefs': 'funkin.Preferences'; default: name; };
    var cls = Type.resolveClass(name); if (cls == null) throw 'Class not available in V-Slice: $name'; return cls;
  }

  function invoke(path:String, args:Array<Dynamic>, parent:Dynamic = null):Dynamic
  {
    var parts = tokens(path); var name = parts.pop(); var obj:Dynamic = parent;
    if (parts.length > 0) obj = get(parts.join('.'), parent);
    else if (obj == null) obj = host.game;
    if (obj == null) throw 'Method target not found: $path';
    var method = Reflect.field(obj, name); if (!Reflect.isFunction(method)) throw 'Method not available: $path';
    return Reflect.callMethod(obj, method, [for (arg in args ?? []) parseInstance(arg)]);
  }

  function parseInstance(value:Dynamic):Dynamic
  {
    if (Std.isOfType(value, String) && cast(value, String).startsWith('##PSYCHLUA_STRINGTOOBJ'))
    {
      var path = cast(value, String).substr('##PSYCHLUA_STRINGTOOBJ'.length); var split = path.split('::');
      return split.length == 2 ? get(split[1], classFor(split[0])) : get(path);
    }
    if (Std.isOfType(value, Array)) return [for (entry in cast(value, Array<Dynamic>)) parseInstance(entry)];
    return value;
  }

  function groupMembers(group:Dynamic):Array<Dynamic>
  { if (group == null) throw 'Group not found'; return Std.isOfType(group, Array) ? cast group : cast Reflect.getProperty(group, 'members'); }

  function member(group:String, index:Int):Dynamic
  {
    var members = groupMembers(get(group)); if (members == null || index < 0 || index >= members.length || members[index] == null) throw 'Missing member $index of $group';
    return members[index];
  }
}
#end
