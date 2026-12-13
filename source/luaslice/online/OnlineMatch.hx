package luaslice.online;

import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.Highscore;
import funkin.assets.Paths;
import funkin.data.song.SongRegistry;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;
import funkin.play.song.Song;
import funkin.save.Save;
import funkin.ui.MusicBeatState;
import funkin.ui.transition.Transition;
import funkin.util.Constants;
import luaslice.online.OnlineProtocol.OnlineFiles;

typedef OnlineResult =
{
  score:Int,
  accuracy:Float,
  combo:Int,
  misses:Int,
  died:Bool
}

@:access(funkin.play.PlayState)
@:access(funkin.ui.MusicBeatState)
@:access(funkin.data.song.SongRegistry)
class OnlineMatch
{
  static inline final SAVE_KEY:String = 'luaslice-online';
  static inline final STATS_INTERVAL:Float = 0.1;

  public static var active(default, null):Bool = false;

  public static var client:Null<OnlineClient> = null;
  public static var roomCode:String = '';
  public static var isHost:Bool = false;
  public static var myName:String = 'Player';
  public static var peerName:String = '';
  public static var songId:String = '';
  public static var variation:String = Constants.DEFAULT_VARIATION;
  public static var difficulty:String = Constants.DEFAULT_DIFFICULTY;
  public static var backlog:Array<Dynamic> = [];

  public static var peerScore:Int = 0;
  public static var peerAccuracy:Float = 100;
  public static var peerCombo:Int = 0;
  public static var peerMisses:Int = 0;
  public static var peerHealth:Float = 1;
  public static var peerFinal:Null<OnlineResult> = null;
  public static var peerGone:Bool = false;
  public static var peerQuit:Bool = false;
  public static var notice:String = '';
  public static var myFinal:Null<OnlineResult> = null;

  static var finished:Bool = false;
  static var statsTimer:Float = 0;
  static var hud:Null<FlxText> = null;
  static var fileCache:Map<String, OnlineFiles> = [];

  public static function isConnected():Bool
  {
    return client != null && client.connected && !client.closed;
  }

  public static function connect(address:String):Null<String>
  {
    final parsed = OnlineProtocol.parseServer(address);
    if (parsed == null) return 'Server should be "public" or look like host:port';
    disconnect();
    client = parsed.publicServer ? new OnlinePublicClient() : new OnlineClient();
    client.connect(parsed.host, parsed.port);
    return null;
  }

  public static function disconnect():Void
  {
    client?.close();
    client = null;
    roomCode = '';
    peerName = '';
    isHost = false;
    backlog = [];
  }

  public static function send(message:Dynamic):Bool
  {
    return client?.send(message) ?? false;
  }

  public static function poll():Array<Dynamic>
  {
    if (client == null) return [];
    final messages = backlog.concat(client.poll());
    backlog = [];
    return messages;
  }

  public static function loadSettings():{name:String, server:String}
  {
    final stored:Dynamic = Save.instance.modOptions.get(SAVE_KEY);
    final name = stored == null ? '' : OnlineProtocol.readString(stored, 'name');
    final server = stored == null ? '' : OnlineProtocol.readString(stored, 'server');
    return {name: name == '' ? 'Player' : name, server: server == '' ? OnlineProtocol.PUBLIC_SERVER : server};
  }

  public static function saveSettings(name:String, server:String):Void
  {
    Save.instance.modOptions.set(SAVE_KEY, {name: name, server: server});
    Save.instance.flush();
  }

  public static function callHook(name:String, args:Array<Dynamic>):Void
  {
    #if FEATURE_LUA_SCRIPTS
    PlayState.instance?.luaScriptManager?.callHook(name, args);
    final state = FlxG.state;
    if (state != null && Std.isOfType(state, MusicBeatState)) (cast state : MusicBeatState).classLuaScriptManager?.callHook(name, args);
    #end
  }

  public static function filesFor(id:String, variationId:String, difficultyId:String):OnlineFiles
  {
    final key = '${id}|${variationId}|${difficultyId}';
    final cached = fileCache.get(key);
    if (cached != null) return cached;

    var chart = 'missing';
    try
    {
      chart = OnlineProtocol.hashText(SongRegistry.instance.loadEntryChartFile(id, variationId)?.contents);
    }
    catch (e) {}

    var audio = 'missing';
    try
    {
      final song:Null<Song> = SongRegistry.instance.fetchEntry(id);
      final instId = song?.getBaseInstrumentalId(difficultyId, variationId) ?? '';
      final path = Paths.inst(id, instId == '' ? '' : '-${instId}', false).toString();
      audio = OnlineProtocol.hashBytes(openfl.utils.Assets.getBytes(path));
    }
    catch (e) {}

    final scripts:Array<String> = [];
    #if FEATURE_LUA_SCRIPTS
    try
    {
      final songFolder = '/' + id.toLowerCase() + '/';
      for (path in luaslice.lua.LuaScriptManager.findGameplayScripts(id))
      {
        if (path.toLowerCase().split('\\').join('/').indexOf(songFolder) < 0) continue;
        scripts.push(OnlineProtocol.hashBytes(sys.io.File.getBytes(path)));
      }
    }
    catch (e) {}
    #end
    scripts.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));

    final files:OnlineFiles = {
      version: Constants.LUASLICE_VERSION,
      chart: chart,
      audio: audio,
      scripts: OnlineProtocol.hashList(scripts)
    };
    fileCache.set(key, files);
    return files;
  }

  public static function clearFileCache():Void
  {
    fileCache.clear();
  }

  public static function startSong():Bool
  {
    final song:Null<Song> = SongRegistry.instance.fetchEntry(songId, {variation: variation});
    if (song == null || song.getDifficulty(difficulty, variation) == null) return false;

    active = true;
    finished = false;
    statsTimer = 0;
    peerScore = 0;
    peerAccuracy = 100;
    peerCombo = 0;
    peerMisses = 0;
    peerHealth = 1;
    peerFinal = null;
    myFinal = null;
    peerGone = false;
    peerQuit = false;
    notice = '';

    PlayStatePlaylist.isStoryMode = false;
    PlayStatePlaylist.campaignId = null;
    Transition.openPlayState({
      targetSong: song,
      targetDifficulty: difficulty,
      targetVariation: variation,
      targetInstrumental: song.getBaseInstrumentalId(difficulty, variation) ?? '',
      practiceMode: false,
      botPlayMode: false,
      minimalMode: false
    }, {
      transition: LoadingScreen(None, Fade(South)),
      shouldStopMusic: true
    }, false);
    return true;
  }

  public static function attachPlay(play:PlayState):Void
  {
    hud = new FlxText(0, 6, FlxG.width, '');
    hud.setFormat(Paths.font('ui/fonts/FunkinLingLong', 'otf'), 26, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    hud.borderSize = 2;
    hud.cameras = [play.camHUD];
    hud.scrollFactor.set();
    hud.zIndex = 10000;
    play.add(hud);
    refreshHud();
    callHook('onOnlineConnect', []);
  }

  public static function updatePlay(play:PlayState, elapsed:Float):Void
  {
    play.isBotPlayMode = false;
    play.isPracticeMode = false;
    pollMatch();
    if (finished) return;
    statsTimer += elapsed;
    if (statsTimer >= STATS_INTERVAL)
    {
      statsTimer = 0;
      final stats = currentStats(play, false);
      send({
        t: 'stats',
        score: stats.score,
        accuracy: stats.accuracy,
        combo: stats.combo,
        misses: stats.misses,
        health: play.health
      });
    }
  }

  public static function pollMatch():Void
  {
    if (client == null) return;
    for (message in client.poll())
    {
      switch (message.t)
      {
        case 'stats' | 'final':
          peerScore = OnlineProtocol.readInt(message, 'score');
          peerAccuracy = OnlineProtocol.readFloat(message, 'accuracy');
          peerCombo = OnlineProtocol.readInt(message, 'combo');
          peerMisses = OnlineProtocol.readInt(message, 'misses');
          if (message.t == 'stats') peerHealth = OnlineProtocol.readFloat(message, 'health');
          else
            peerFinal = {
              score: peerScore,
              accuracy: peerAccuracy,
              combo: peerCombo,
              misses: peerMisses,
              died: OnlineProtocol.readBool(message, 'died')
            };
          callHook('onOpponentScore', [peerScore, peerAccuracy, peerCombo, peerMisses]);
        case 'quit':
          peerLeft('quit', '${peerName} quit the match.');
          peerQuit = true;
        case 'peer_left':
          peerLeft(OnlineProtocol.readString(message, 'reason'), '${peerName} left the match.');
          backlog.push(message);
        case '_closed':
          peerLeft('connection', 'Connection lost: ${OnlineProtocol.readString(message, 'reason')}');
          backlog.push(message);
        case 'ping':
        default:
          backlog.push(message);
      }
    }
    refreshHud();
  }

  static function peerLeft(reason:String, text:String):Void
  {
    if (peerGone) return;
    peerGone = true;
    notice = text;
    callHook('onOnlineDisconnect', [reason]);
  }

  static function refreshHud():Void
  {
    if (hud == null) return;
    var text = 'VS ${peerName}: ${peerScore} | ${peerAccuracy}% | ${peerMisses} misses';
    if (peerFinal != null) text += peerFinal.died ? ' | DIED' : ' | FINISHED';
    if (notice != '') text += '\n' + notice + (finished ? '' : ' Finish the song or quit from the pause menu.');
    hud.text = text;
  }

  public static function currentStats(play:PlayState, died:Bool):OnlineResult
  {
    final tallies = Highscore.tallies;
    return {
      score: Std.int(play.songScore),
      accuracy: OnlineProtocol.accuracy(tallies.totalNotesHit, tallies.missed),
      combo: tallies.combo,
      misses: tallies.missed,
      died: died
    };
  }

  public static function finishSong(play:PlayState, died:Bool):Void
  {
    if (finished) return;
    finished = true;
    final result = currentStats(play, died);
    result.combo = Highscore.tallies.maxCombo;
    myFinal = result;
    send({
      t: 'final',
      score: result.score,
      accuracy: result.accuracy,
      combo: result.combo,
      misses: result.misses,
      died: died
    });
    FlxG.sound.music?.pause();
    play.vocals?.pause();
    play.persistentUpdate = false;
    play.persistentDraw = true;
    play.mayPauseGame = false;
    if (hud != null) hud.visible = false;
    final results = new OnlineResultsSubState();
    results.cameras = [play.camPause];
    play.openSubState(results);
  }

  public static function winner():Null<Int>
  {
    if (myFinal == null || (peerFinal == null && !peerGone)) return null;
    return OnlineProtocol.decideWinner(myFinal.score, myFinal.died, peerFinal?.score ?? 0, peerFinal?.died ?? false, peerFinal == null);
  }

  public static function quitMatch():Void
  {
    if (!finished) send({t: 'quit'});
    finished = true;
    returnToLobby();
  }

  public static function returnToLobby():Void
  {
    active = false;
    hud = null;
    Transition.switchState(() -> new OnlineLobbyState(), {
      transition: BlackScreen(Fade(North), Fade(South)),
      shouldStopMusic: true
    });
  }

  public static function playDestroyed():Void
  {
    if (!active) return;
    if (!finished) send({t: 'quit'});
    finished = true;
    active = false;
    hud = null;
  }
}
