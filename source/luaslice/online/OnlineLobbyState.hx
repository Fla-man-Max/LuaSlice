package luaslice.online;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.assets.Paths;
import funkin.data.song.SongRegistry;
import funkin.ui.MusicBeatState;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.Constants;
import funkin.util.TouchUtil;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import luaslice.online.OnlineProtocol.OnlineFiles;

typedef LobbySongOption =
{
  variation:String,
  difficulty:String
}

typedef LobbySong =
{
  id:String,
  name:String,
  options:Array<LobbySongOption>
}

typedef LobbyRow =
{
  bg:FlxSprite,
  label:FlxText,
  action:String
}

class OnlineLobbyState extends MusicBeatState
{
  static inline final ROW_WIDTH:Int = 820;
  static inline final ROW_HEIGHT:Int = 64;
  static inline final ROW_GAP:Int = 10;
  static inline final ROWS_Y:Int = 190;
  static inline final FONT:String = 'ui/fonts/FunkinLingLong';
  static inline final MENU_COLOR:FlxColor = 0xFF9271FD;
  static inline final ROOM_COLOR:FlxColor = 0xFF33C7FF;
  static final MENU_ROWS:Array<String> = ['name', 'server', 'create', 'code', 'join', 'back'];
  static final ROOM_ROWS:Array<String> = ['song', 'difficulty', 'ready', 'leave'];

  var background:FlxSprite;
  var title:FlxText;
  var titleBop:Float = 0;
  var infoText:FlxText;
  var statusText:FlxText;
  var rows:Array<LobbyRow> = [];
  var selected:Int = 0;
  var inRoom:Bool = false;

  var playerName:String = '';
  var server:String = '';
  var code:String = '';
  var editing:String = '';
  var pendingEnter:Bool = false;
  var pendingAction:Null<Dynamic> = null;
  var blink:Float = 0;

  var songs:Array<LobbySong> = [];
  var songIndex:Int = 0;
  var optionIndex:Int = 0;
  var myFiles:Null<OnlineFiles> = null;
  var peerFiles:Null<OnlineFiles> = null;
  var differences:Array<String> = [];
  var myReady:Bool = false;
  var peerReady:Bool = false;
  var songDirty:Bool = false;
  var songTimer:Float = 0;
  var starting:Bool = false;
  var status:String = '';

  public function new()
  {
    super();
  }

  override public function create():Void
  {
    super.create();
    FlxG.mouse.visible = true;
    setDiscordStatus('In the Online lobby');
    FunkinSound.playMusic('ui/main-menu/freaky-menu/freaky-menu', {
      overrideExisting: true,
      restartTrack: false,
      persist: true
    });

    background = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat').toFlxGraphicAsset());
    background.setGraphicSize(Std.int(FlxG.width * 1.1));
    background.updateHitbox();
    background.screenCenter();
    background.scrollFactor.set();
    background.color = MENU_COLOR;
    add(background);

    title = makeText(0, 26, 76, 'ONLINE 1V1');
    title.borderSize = 5;
    infoText = makeText(0, 122, 28, '');
    statusText = makeText(0, FlxG.height - 78, 28, '');
    statusText.color = 0xFFFFE97A;

    final settings = OnlineMatch.loadSettings();
    playerName = settings.name;
    server = settings.server;
    OnlineMatch.myName = playerName;
    buildSongList();

    FlxG.stage.window.onTextInput.add(onTextInput);
    FlxG.stage.window.onKeyDown.add(onKeyDown);

    if (OnlineMatch.isConnected() && OnlineMatch.roomCode != '')
    {
      enterRoom();
      OnlineMatch.send({t: 'ready', ready: false});
      if (OnlineMatch.isHost) markSongDirty(0);
      status = 'Back in the room.';
    }
    else
    {
      OnlineMatch.disconnect();
      buildRows(MENU_ROWS);
      status = 'Create a room or join one with a code.';
    }
  }

  function makeText(x:Float, y:Float, size:Int, text:String):FlxText
  {
    final label = new FlxText(x, y, FlxG.width, text);
    label.setFormat(Paths.font(FONT, 'otf'), size, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    label.borderSize = 3;
    add(label);
    return label;
  }

  function buildSongList():Void
  {
    for (id in SongRegistry.instance.listEntryIds())
    {
      final song = SongRegistry.instance.fetchEntry(id);
      if (song == null) continue;
      final options:Array<LobbySongOption> = [];
      for (variation in song.variations)
      {
        for (difficulty in song.listDifficulties(variation, null, false, false))
          options.push({variation: variation, difficulty: difficulty});
      }
      if (options.length > 0) songs.push({id: id, name: song.songName, options: options});
    }
    songs.sort((a, b) -> a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1);
  }

  function buildRows(actions:Array<String>):Void
  {
    for (row in rows)
    {
      remove(row.bg, true);
      remove(row.label, true);
      row.bg.destroy();
      row.label.destroy();
    }
    rows = [];
    FlxTween.cancelTweensOf(background);
    FlxTween.color(background, 0.5, background.color, actions == ROOM_ROWS ? ROOM_COLOR : MENU_COLOR);
    for (i in 0...actions.length)
    {
      final y = (actions.length > 4 ? ROWS_Y : ROWS_Y + 70) + i * (ROW_HEIGHT + ROW_GAP);
      final bg = roundedRow((FlxG.width - ROW_WIDTH) / 2, y);
      add(bg);
      final label = new FlxText(bg.x, y + (ROW_HEIGHT - 46) / 2, ROW_WIDTH, '');
      label.setFormat(Paths.font(FONT, 'otf'), 40, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
      label.borderSize = 3;
      add(label);
      rows.push({bg: bg, label: label, action: actions[i]});
    }
    selected = 0;
    refreshRows();
  }

  function currentSong():Null<LobbySong>
  {
    return songs[songIndex];
  }

  function currentOption():Null<LobbySongOption>
  {
    return currentSong()?.options[optionIndex];
  }

  function optionLabel(option:Null<LobbySongOption>):String
  {
    if (option == null) return '?';
    final name = option.difficulty.toUpperCase();
    return option.variation == Constants.DEFAULT_VARIATION ? name : '${name} (${option.variation})';
  }

  function rowText(action:String):String
  {
    final cursor = (blink % 1.0) < 0.5 ? '_' : ' ';
    final typing = action == editing;
    final arrows = OnlineMatch.isHost;
    return switch (action)
    {
      case 'name': 'Name: ' + playerName + (typing ? cursor : '');
      case 'server': 'Server: ' + server + (typing ? cursor : '');
      case 'create': 'Create Room';
      case 'code': 'Room code: ' + code + (typing ? cursor : '');
      case 'join': 'Join Room';
      case 'back': 'Back';
      case 'song': (arrows ? '< ' : '') + 'Song: ' + (currentSong()?.name ?? 'none') + (arrows ? ' >' : '');
      case 'difficulty': (arrows ? '< ' : '') + 'Difficulty: ' + optionLabel(currentOption()) + (arrows ? ' >' : '');
      case 'ready': myReady ? 'READY! (press to cancel)' : 'Ready';
      case 'leave': 'Leave Room';
      default: action;
    }
  }

  function roundedRow(x:Float, y:Float):FlxSprite
  {
    final sprite = new FlxSprite(x, y).makeGraphic(ROW_WIDTH, ROW_HEIGHT, FlxColor.TRANSPARENT, true);
    final radius = ROW_HEIGHT * 0.9;
    flixel.util.FlxSpriteUtil.drawRoundRect(sprite, 0, 0, ROW_WIDTH, ROW_HEIGHT, radius, radius, 0xFF101010, {thickness: 4, color: 0xFFFFFFFF});
    return sprite;
  }

  function refreshRows():Void
  {
    for (i in 0...rows.length)
    {
      final row = rows[i];
      final isSelected = i == selected;
      row.bg.alpha = isSelected ? 0.85 : 0.45;
      row.bg.color = isSelected ? 0xFFFFD84A : FlxColor.WHITE;
      final bgTarget = isSelected ? 1.04 : 1.0;
      final bgScale = row.bg.scale.x + (bgTarget - row.bg.scale.x) * Math.min(1, FlxG.elapsed * 14);
      row.bg.scale.set(bgScale, bgScale);
      row.label.text = rowText(row.action);
      row.label.alpha = isSelected ? 1 : 0.6;
      row.label.color = row.action == editing ? 0xFFFFE97A : FlxColor.WHITE;
      final target = isSelected ? 1.12 : 1.0;
      final scale = row.label.scale.x + (target - row.label.scale.x) * Math.min(1, FlxG.elapsed * 14);
      row.label.scale.set(scale, scale);
    }
  }

  function refreshInfo():Void
  {
    if (!inRoom)
    {
      infoText.text = OnlineMatch.isConnected() ? 'Connected to ${server}' : 'Not connected';
    }
    else
    {
      final role = OnlineMatch.isHost ? 'you pick the song' : 'the host picks the song';
      final me = '${playerName}${myReady ? ' [READY]' : ''}';
      final them = OnlineMatch.peerName == '' ? 'waiting for a player...' : '${OnlineMatch.peerName}${peerReady ? ' [READY]' : ''}';
      var files = '';
      if (OnlineMatch.peerName != '')
      {
        if (myFiles == null || peerFiles == null) files = differences.length > 0 ? 'Blocked: ${differences.join(', ')}' : 'Checking files...';
        else files = differences.length == 0 ? 'Files match' : 'Blocked, different: ${differences.join(', ')}';
      }
      infoText.text = 'Room code: ${OnlineMatch.roomCode} (${role})\nYou: ${me}   VS   ${them}\n${files}';
    }
    statusText.text = status;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    blink += elapsed;
    titleBop += elapsed;
    final titleScale = 1 + Math.max(0, Math.sin(titleBop * Math.PI * 2 * 102 / 60)) * 0.04;
    title.scale.set(titleScale, titleScale);
    handleMessages();

    if (songDirty)
    {
      songTimer -= elapsed;
      if (songTimer <= 0)
      {
        songDirty = false;
        sendSong();
      }
    }

    if (pendingEnter)
    {
      pendingEnter = false;
      stopTyping();
    }
    else if (editing != '')
    {
      if (TouchUtil.justReleased && !overlapsRow(editing)) stopTyping();
    }
    else if (!starting) handleInput();

    refreshRows();
    refreshInfo();
  }

  function overlapsRow(action:String):Bool
  {
    for (row in rows)
      if (row.action == action) return TouchUtil.overlaps(row.bg);
    return false;
  }

  function handleInput():Void
  {
    if (controls.UI_UP_P) changeSelection(-1);
    if (controls.UI_DOWN_P) changeSelection(1);
    if (controls.UI_LEFT_P) adjust(rows[selected]?.action, -1);
    if (controls.UI_RIGHT_P) adjust(rows[selected]?.action, 1);
    if (controls.ACCEPT_P && rows[selected] != null) activate(rows[selected].action, 1);
    else if (controls.BACK_P) goBack();
    else if (TouchUtil.justReleased && TouchUtil.touch != null)
    {
      for (i in 0...rows.length)
      {
        final row = rows[i];
        if (!TouchUtil.overlaps(row.bg)) continue;
        selected = i;
        final direction = TouchUtil.touch.x < row.bg.x + row.bg.width / 3 ? -1 : 1;
        activate(row.action, direction);
        break;
      }
    }
  }

  function changeSelection(change:Int):Void
  {
    if (rows.length == 0) return;
    selected = (selected + change + rows.length) % rows.length;
    playSound('scroll-menu', 0.4);
  }

  function playSound(name:String, volume:Float = 1):Void
  {
    FunkinSound.playOnce(funkin.Paths.sound('ui/main-menu/${name}'), volume);
  }

  function adjust(action:Null<String>, direction:Int):Void
  {
    if (!OnlineMatch.isHost || songs.length == 0) return;
    if (action == 'song' || action == 'difficulty') playSound('scroll-menu', 0.4);
    switch (action)
    {
      case 'song':
        songIndex = (songIndex + direction + songs.length) % songs.length;
        optionIndex = 0;
        markSongDirty(0.4);
      case 'difficulty':
        final count = currentSong()?.options.length ?? 1;
        optionIndex = (optionIndex + direction + count) % count;
        markSongDirty(0.4);
      default:
    }
  }

  function activate(action:String, direction:Int):Void
  {
    if (action == 'leave') playSound('cancel-menu');
    else if (action != 'back' && action != 'song' && action != 'difficulty') playSound('confirm-menu', 0.7);
    switch (action)
    {
      case 'name' | 'server' | 'code':
        startTyping(action);
      case 'create':
        requestRoom({t: 'create'});
      case 'join':
        code = OnlineProtocol.normalizeRoomCode(code);
        if (!OnlineProtocol.isValidRoomCode(code)) status = 'Type the 6 letter room code first.';
        else requestRoom({t: 'join', code: code});
      case 'back':
        goBack();
      case 'song' | 'difficulty':
        if (OnlineMatch.isHost) adjust(action, direction);
        else status = 'Only the host can pick the song.';
      case 'ready':
        toggleReady();
      case 'leave':
        leaveRoom();
      default:
    }
  }

  function requestRoom(message:Dynamic):Void
  {
    playerName = OnlineProtocol.cleanName(playerName);
    OnlineMatch.myName = playerName;
    OnlineMatch.saveSettings(playerName, server);
    message.name = playerName;
    if (OnlineMatch.isConnected())
    {
      OnlineMatch.send(message);
      status = 'Please wait...';
      return;
    }
    final error = OnlineMatch.connect(server);
    if (error != null)
    {
      status = error;
      return;
    }
    pendingAction = message;
    status = 'Connecting to ${server}...';
  }

  function handleMessages():Void
  {
    for (message in OnlineMatch.poll())
    {
      switch (message.t)
      {
        case '_connected':
          status = 'Connected.';
          OnlineMatch.callHook('onOnlineConnect', []);
          if (pendingAction != null) OnlineMatch.send(pendingAction);
          pendingAction = null;
        case '_closed':
          final reason = OnlineProtocol.readString(message, 'reason');
          final wasInRoom = inRoom;
          OnlineMatch.disconnect();
          pendingAction = null;
          starting = false;
          if (wasInRoom) buildRows(MENU_ROWS);
          inRoom = false;
          status = reason;
          OnlineMatch.callHook('onOnlineDisconnect', ['connection']);
        case 'created':
          OnlineMatch.roomCode = OnlineProtocol.readString(message, 'code');
          OnlineMatch.isHost = true;
          OnlineMatch.peerName = '';
          enterRoom();
          markSongDirty(0);
          status = 'Room created. Tell your friend the code.';
        case 'joined':
          OnlineMatch.roomCode = OnlineProtocol.readString(message, 'code');
          OnlineMatch.isHost = false;
          OnlineMatch.peerName = OnlineProtocol.cleanName(OnlineProtocol.readString(message, 'peer'));
          enterRoom();
          status = 'Joined the room of ${OnlineMatch.peerName}.';
        case 'error':
          status = OnlineProtocol.readString(message, 'reason');
        case 'peer_joined':
          OnlineMatch.peerName = OnlineProtocol.cleanName(OnlineProtocol.readString(message, 'name'));
          resetReady();
          markSongDirty(0);
          status = '${OnlineMatch.peerName} joined.';
        case 'peer_left':
          if (OnlineMatch.peerName != '') status = '${OnlineMatch.peerName} left the room.';
          OnlineMatch.peerName = '';
          peerFiles = null;
          differences = [];
          resetReady();
          OnlineMatch.callHook('onOnlineDisconnect', [OnlineProtocol.readString(message, 'reason')]);
        case 'song':
          if (!OnlineMatch.isHost) receiveSong(message);
        case 'files':
          if (OnlineMatch.isHost)
          {
            peerFiles = OnlineProtocol.readFiles(Reflect.field(message, 'files'));
            checkFiles();
          }
        case 'ready':
          peerReady = OnlineProtocol.readBool(message, 'ready');
          tryStart();
        case 'start':
          if (!OnlineMatch.isHost && inRoom) beginSong();
        default:
      }
    }
  }

  function enterRoom():Void
  {
    inRoom = true;
    setDiscordStatus('In an online room');
    starting = false;
    resetReady();
    myFiles = null;
    peerFiles = null;
    differences = [];
    selectSong(OnlineMatch.songId, OnlineMatch.variation, OnlineMatch.difficulty);
    buildRows(ROOM_ROWS);
  }

  function setDiscordStatus(text:String):Void
  {
    #if FEATURE_DISCORD_RPC
    funkin.api.discord.DiscordClient.instance.setPresence({state: text, details: 'Online 1v1'});
    #end
  }

  function resetReady():Void
  {
    myReady = false;
    peerReady = false;
  }

  function selectSong(id:String, variation:String, difficulty:String):Bool
  {
    for (i in 0...songs.length)
    {
      if (songs[i].id != id) continue;
      for (j in 0...songs[i].options.length)
      {
        final option = songs[i].options[j];
        if (option.variation != variation || option.difficulty != difficulty) continue;
        songIndex = i;
        optionIndex = j;
        return true;
      }
    }
    return false;
  }

  function markSongDirty(delay:Float):Void
  {
    if (!OnlineMatch.isHost) return;
    resetReady();
    songDirty = true;
    songTimer = delay;
  }

  function sendSong():Void
  {
    final song = currentSong();
    final option = currentOption();
    if (song == null || option == null) return;
    OnlineMatch.songId = song.id;
    OnlineMatch.variation = option.variation;
    OnlineMatch.difficulty = option.difficulty;
    myFiles = OnlineMatch.filesFor(song.id, option.variation, option.difficulty);
    peerFiles = null;
    differences = [];
    resetReady();
    OnlineMatch.send({
      t: 'song',
      songId: song.id,
      variation: option.variation,
      difficulty: option.difficulty,
      files: myFiles
    });
  }

  function receiveSong(message:Dynamic):Void
  {
    resetReady();
    final id = OnlineProtocol.readString(message, 'songId');
    final variation = OnlineProtocol.readString(message, 'variation');
    final difficulty = OnlineProtocol.readString(message, 'difficulty');
    OnlineMatch.songId = id;
    OnlineMatch.variation = variation;
    OnlineMatch.difficulty = difficulty;
    peerFiles = OnlineProtocol.readFiles(Reflect.field(message, 'files'));
    if (selectSong(id, variation, difficulty))
    {
      myFiles = OnlineMatch.filesFor(id, variation, difficulty);
      checkFiles();
      OnlineMatch.send({t: 'files', files: myFiles});
    }
    else
    {
      myFiles = null;
      differences = ['you do not have "${id}" (${difficulty}) installed'];
      OnlineMatch.send({t: 'files', files: null});
    }
  }

  function checkFiles():Void
  {
    if (peerFiles == null)
    {
      differences = ['${OnlineMatch.peerName} does not have this song installed'];
      return;
    }
    differences = OnlineProtocol.compareFiles(myFiles, peerFiles);
  }

  function filesOk():Bool
  {
    return OnlineMatch.peerName != '' && myFiles != null && peerFiles != null && differences.length == 0;
  }

  function toggleReady():Void
  {
    if (!filesOk())
    {
      status = OnlineMatch.peerName == '' ? 'Wait for a second player.' : 'Both players need the same files first.';
      return;
    }
    myReady = !myReady;
    OnlineMatch.send({t: 'ready', ready: myReady});
    tryStart();
  }

  function tryStart():Void
  {
    if (!OnlineMatch.isHost || !myReady || !peerReady || !filesOk() || starting || songDirty) return;
    OnlineMatch.send({t: 'start'});
    beginSong();
  }

  function beginSong():Void
  {
    stopTyping();
    starting = true;
    status = 'Starting...';
    if (!OnlineMatch.startSong())
    {
      starting = false;
      status = 'Could not load the song.';
      OnlineMatch.send({t: 'quit'});
    }
  }

  function leaveRoom():Void
  {
    OnlineMatch.send({t: 'leave_room'});
    OnlineMatch.roomCode = '';
    OnlineMatch.peerName = '';
    OnlineMatch.isHost = false;
    inRoom = false;
    songDirty = false;
    resetReady();
    buildRows(MENU_ROWS);
    setDiscordStatus('In the Online lobby');
    status = 'You left the room.';
  }

  function goBack():Void
  {
    playSound('cancel-menu');
    if (inRoom)
    {
      leaveRoom();
      return;
    }
    OnlineMatch.disconnect();
    starting = true;
    Transition.switchState(() -> new MainMenuState(), {
      transition: BlackScreen(Fade(North), Fade(South))
    });
  }

  function startTyping(field:String):Void
  {
    editing = field;
    blink = 0;
    FlxG.keys.enabled = false;
    FlxG.stage.window.textInputEnabled = true;
  }

  function stopTyping():Void
  {
    if (editing == '') return;
    if (editing == 'code') code = OnlineProtocol.normalizeRoomCode(code);
    if (editing == 'name') playerName = OnlineProtocol.cleanName(playerName);
    editing = '';
    FlxG.stage.window.textInputEnabled = false;
    FlxG.keys.enabled = true;
    OnlineMatch.myName = playerName;
    OnlineMatch.saveSettings(playerName, StringTools.trim(server));
  }

  function appendText(text:String):Void
  {
    final clean = ~/[\r\n\t]/g.replace(text, '');
    switch (editing)
    {
      case 'name':
        playerName = (playerName + clean).substr(0, OnlineProtocol.MAX_NAME_LENGTH);
      case 'server':
        server = (server + StringTools.replace(clean, ' ', '')).substr(0, 80);
      case 'code':
        code = (code + ~/[^A-Za-z0-9]/g.replace(clean, '').toUpperCase()).substr(0, 6);
      default:
    }
  }

  function onTextInput(text:String):Void
  {
    if (editing == '' || text == null) return;
    appendText(text);
  }

  function onKeyDown(key:KeyCode, modifier:KeyModifier):Void
  {
    if (editing == '') return;
    if (key == KeyCode.BACKSPACE)
    {
      switch (editing)
      {
        case 'name':
          playerName = playerName.substr(0, playerName.length - 1);
        case 'server':
          server = server.substr(0, server.length - 1);
        case 'code':
          code = code.substr(0, code.length - 1);
        default:
      }
    }
    else if (key == KeyCode.V && (modifier.ctrlKey || modifier.metaKey))
    {
      final pasted = lime.system.Clipboard.text;
      if (pasted != null) appendText(pasted);
    }
    else if (key == KeyCode.RETURN || key == KeyCode.NUMPAD_ENTER || key == KeyCode.RETURN2 || key == KeyCode.ESCAPE || key == KeyCode.APP_CONTROL_BACK)
      pendingEnter = true;
  }

  override public function destroy():Void
  {
    FlxG.stage.window.onTextInput.remove(onTextInput);
    FlxG.stage.window.onKeyDown.remove(onKeyDown);
    if (editing != '')
    {
      FlxG.stage.window.textInputEnabled = false;
      FlxG.keys.enabled = true;
    }
    super.destroy();
  }
}
