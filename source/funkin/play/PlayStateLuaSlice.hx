package funkin.play;

#if FEATURE_LUA_SCRIPTS
import luaslice.lua.LuaScriptManager;
#end
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageRegistry;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter.CharacterType;

@:access(funkin.play.PlayState)
class PlayStateLuaSlice
{
  #if FEATURE_LUA_SCRIPTS
  public static function applyLuaPauseMenuHooks(play:PlayState, pauseSubState:PauseSubState):Void
  {
    if (play.luaScriptManager == null || pauseSubState == null) return;
    play.luaScriptManager.beginPauseMenu(pauseSubState);
    play.luaScriptManager.callHook('onPauseMenuCreate', [pauseSubState.getLuaPauseMenuMode()]);
    play.luaScriptManager.applyLuaPauseMenuConfig();
    play.luaScriptManager.endPauseMenu();
  }

  public static function reloadLuaScriptsFromDisk(play:PlayState):Bool
  {
    if (play.cleanupPerformed) return false;
    #if debug
    final reloadStartedAt:Float = haxe.Timer.stamp();
    #end
    play.luaScriptManager?.callHook('onDestroy', []);
    play.luaScriptManager?.destroy();
    play.luaScriptManager = null;
    initLuaScripts(play);
    play.luaScriptManager?.callHook('onCreate', []);
    play.luaScriptManager?.callHook('onCreatePost', []);
    play.luaScriptManager?.callHook('onReload', []);
    var loaded:Bool = play.luaScriptManager != null;
    #if FEATURE_PSYCH_LUA
    if (play.psychLua != null) loaded = play.psychLua.reload() || loaded;
    #end
    #if debug
    trace('Lua scripts reloaded in ${Math.round((haxe.Timer.stamp() - reloadStartedAt) * 1000)} ms');
    #end
    return loaded;
  }

  public static function initLuaScripts(play:PlayState):Void
  {
    for (path in LuaScriptManager.findGameplayScripts(play.currentSong.id))
    {
      if (play.cleanupPerformed) break;
      play.luaScriptManager ??= new LuaScriptManager();
      play.luaScriptManager.loadScript(path);
    }
  }
  #end

  public static function changeStage(play:PlayState, id:String):Bool
  {
    if (id == null || id == '' || !StageRegistry.instance.hasEntry(id)) return false;
    if (StageRegistry.instance.fetchEntry(id) == null) return false;
    play.clearCameraFollowCharacter();

    if (play.currentStage != null)
    {
      var event = ScriptEvent.get(DESTROY, false);
      ScriptEventDispatcher.callEvent(play.currentStage, event);
      event.finish();
      play.remove(play.currentStage);
      play.currentStage.kill();
      play.currentStage = null;
    }

    play.activeStageId = id;
    play.loadStage(id);
    if (play.currentStage == null) return false;

    if (play.iconP1 != null)
    {
      play.remove(play.iconP1, true);
      play.iconP1.destroy();
      play.iconP1 = null;
    }
    if (play.iconP2 != null)
    {
      play.remove(play.iconP2, true);
      play.iconP2.destroy();
      play.iconP2 = null;
    }

    play.initCharacters();
    play.refresh();
    return true;
  }

  public static function changeCharacter(play:PlayState, target:Int, id:String, reloadLua:Bool = false):Bool
  {
    if (play.currentStage == null || id == null || id == '' || target < 0 || target > 2) return false;
    final character = CharacterRegistry.instance.fetchEntry(id);
    if (character == null) return false;

    final oldCharacter = switch (target)
    {
      case 0: play.currentStage.getBoyfriend(true);
      case 1: play.currentStage.getDad(true);
      case 2: play.currentStage.getGirlfriend(true);
      default: null;
    };
    if (oldCharacter != null)
    {
      var event = ScriptEvent.get(DESTROY, false);
      ScriptEventDispatcher.callEvent(oldCharacter, event);
      event.finish();
      oldCharacter.destroy();
    }

    play.currentStage.addCharacter(character, switch (target)
    {
      case 0: CharacterType.BF;
      case 1: CharacterType.DAD;
      default: CharacterType.GF;
    });
    play.currentStage.refresh();

    #if FEATURE_LUA_SCRIPTS
    if (reloadLua) reloadLuaScriptsFromDisk(play);
    #end
    return true;
  }
}
