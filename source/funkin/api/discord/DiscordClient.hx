package funkin.api.discord;

#if FEATURE_DISCORD_RPC
import hxdiscord_rpc.Discord;
import hxdiscord_rpc.Types.DiscordButton;
import hxdiscord_rpc.Types.DiscordEventHandlers;
import hxdiscord_rpc.Types.DiscordRichPresence;
import hxdiscord_rpc.Types.DiscordUser;
import sys.thread.Thread;

/**
 * Handles integration with the Discord Rich Presence API.
 */
@:build(funkin.util.macro.EnvironmentMacro.build())
@:nullSafety
class DiscordClient
{
  @:envField({warnIfMissing: false})
  static final DISCORD_CLIENT_ID:Null<String>;
  static final APPLICATION_ID:String = DISCORD_CLIENT_ID == null || DISCORD_CLIENT_ID == '' ? '1520873146100486195' : DISCORD_CLIENT_ID;

  /**
   * The current instance of the singleton Discord client.
   */
  public static var instance(get, never):DiscordClient;

  static var _instance:Null<DiscordClient> = null;

  static function get_instance():DiscordClient
  {
    if (DiscordClient._instance == null) _instance = new DiscordClient();
    if (DiscordClient._instance == null) throw "Could not initialize singleton DiscordClient!";
    return DiscordClient._instance;
  }

  var handlers:DiscordEventHandlers;

  /**
   * Latest passed parameters for the presence.
   */
  public static var presenceParamsCache:Null<DiscordClientPresenceParams>;

  private function new()
  {
    trace(' DISCORD '.bold().bg_blue() + ' Initializing event handlers...');

    handlers = new DiscordEventHandlers();

    handlers.ready = cpp.Function.fromStaticFunction(DiscordClientCallbacks.onReady);
    handlers.disconnected = cpp.Function.fromStaticFunction(DiscordClientCallbacks.onDisconnected);
    handlers.errored = cpp.Function.fromStaticFunction(DiscordClientCallbacks.onError);
  }

  public function init():Void
  {
    trace(' DISCORD '.bold().bg_blue() + ' Initializing connection...');

    if (!hasValidCredentials())
    {
      FlxG.log.warn("Tried to initialize Discord connection, but credentials are invalid!");
      return;
    }

    @:nullSafety(Off)
    {
      Discord.Initialize(APPLICATION_ID, cpp.RawPointer.addressOf(handlers), false, '');
    }

    createDaemon();
    FlxG.signals.postStateSwitch.add(onStateSwitch);
  }

  static final SCREEN_NAMES:Map<String, String> = [
    'funkin.ui.debug.anim.DebugBoundingState' => 'Animation Editor',
    'funkin.ui.debug.cameraeditor.CameraEditorState' => 'Camera Editor',
    'funkin.ui.debug.charselect.CharSelectEditorState' => 'Character Select Editor',
    'funkin.ui.debug.dialogue.DialogueEditorState' => 'Dialogue Editor',
    'funkin.ui.debug.dialogue.ConversationDebugState' => 'Testing a Dialogue',
    'funkin.ui.debug.notestyle.NoteStyleEditorState' => 'Note Style Editor',
    'funkin.ui.debug.shader.ShaderEditorState' => 'Shader Editor',
    'funkin.ui.debug.hud.HudEditorState' => 'HUD Editor',
    'funkin.ui.debug.stageeditor.StageEditorState' => 'Stage Editor',
    'funkin.ui.debug.modchart.ModchartEditorState' => 'Modchart Editor',
    'funkin.ui.debug.playtest.ChartPlaytestMenu' => 'Chart Playtest',
    'funkin.ui.debug.DebugMenuState' => 'Debug Menu',
    'funkin.ui.options.OptionsState' => 'In the Options',
    'funkin.ui.credits.CreditsState' => 'Reading the Credits',
    'funkin.ui.title.TitleState' => 'Title Screen',
    'funkin.play.ResultState' => 'Looking at the Results',
    'luaslice.online.OnlineLobbyState' => 'Online Lobby'
  ];

  function onStateSwitch():Void
  {
    if (FlxG.state == null) return;
    var name:Null<String> = SCREEN_NAMES.get(Type.getClassName(Type.getClass(FlxG.state)));
    if (name == null) return;
    var text:String = name;
    setPresence({state: text, details: null});
  }

  /**
   * @returns `false` if the client ID is invalid.
   */
  static function hasValidCredentials():Bool
  {
    return APPLICATION_ID != '' && !APPLICATION_ID.contains(' ');
  }

  var daemon:Null<Thread> = null;

  function createDaemon():Void
  {
    daemon = Thread.create(doDaemonWork);
  }

  function doDaemonWork():Void
  {
    while (true)
    {
      #if DISCORD_DISABLE_IO_THREAD
      Discord.updateConnection();
      #end

      Discord.RunCallbacks();
      Sys.sleep(2);
    }
  }

  public function shutdown():Void
  {
    trace(' DISCORD '.bold().bg_blue() + ' Shutting down...');

    Discord.Shutdown();
  }

  public function setPresence(params:DiscordClientPresenceParams):Void
  {
    presenceParamsCache = params;

    var presence:DiscordRichPresence = new DiscordRichPresence();

    // Presence should always be playing the game.
    presence.type = DiscordActivityType_Playing;

    // Text when hovering over the large image. We just leave this as the game name.
    presence.largeImageText = "LuaSlice Engine";

    // State should be generally what the person is doing, like "In the Menus" or "Pico (Pico Mix) [Freeplay Hard]"
    presence.state = cast(params.state, Null<String>) ?? "";
    // Details should be what the person is specifically doing, including stuff like timestamps (maybe something like "03:24 elapsed").
    presence.details = cast(params.details, Null<String>) ?? "";

    // The large image displaying what the user is doing.
    // This should probably be album art.
    // IMPORTANT NOTE: This can be an asset key uploaded to Discord's developer panel OR any URL you like.
    presence.largeImageKey = cast(params.largeImageKey, Null<String>) ?? "album-volume1";

    // TODO: Make this use the song's album art.
    // presence.largeImageKey = "icon";
    // presence.largeImageKey = "https://f4.bcbits.com/img/a0746694746_16.jpg";

    // The small inset image for what the user is doing.
    // This can be the opponent's health icon?
    // NOTE: Like largeImageKey, this can be a URL, or an asset key.
    presence.smallImageKey = cast(params.smallImageKey, Null<String>) ?? "";

    // NOTE: In previous versions, this showed as "Elapsed", but now shows as playtime and doesn't look good
    // presence.startTimestamp = time - 10;
    // presence.endTimestamp = time + 30;

    final button1:DiscordButton = new DiscordButton();
    button1.label = "Get LuaSlice Engine";
    button1.url = "https://gamebanana.com/tools/23050";
    presence.buttons[0] = button1;

    Discord.UpdatePresence(cpp.RawConstPointer.addressOf(presence));
  }
}

@:access(funkin.api.discord.DiscordClient)
@:unreflective
private class DiscordClientCallbacks
{
  // TODO: WHAT THE FUCK get this pointer bullfuckery out of here
  @:noCompletion @:noDebug @:unreflective
  public static function onReady(request:cpp.RawConstPointer<DiscordUser>):Void
  {
    trace(' DISCORD '.bold().bg_blue() + ' Client has connected!');

    final username:String = request[0].username;
    final globalName:String = request[0].username;
    final discriminator:Null<Int> = Std.parseInt(request[0].discriminator);

    if (discriminator != null && discriminator != 0)
    {
      trace(' DISCORD '.bold().bg_blue() + ' User: ${username}#${discriminator} (${globalName})');
    }
    else
    {
      trace(' DISCORD '.bold().bg_blue() + ' User: @${username} (${globalName})');
    }
  }

  @:noCompletion @:noDebug @:unreflective
  public static function onDisconnected(errorCode:Int, message:cpp.ConstCharStar):Void
  {
    trace(' DISCORD '.bold().bg_blue() + ' Client has disconnected! ($errorCode) "${cast (message, String)}"');
  }

  @:noCompletion @:noDebug @:unreflective
  public static function onError(errorCode:Int, message:cpp.ConstCharStar):Void
  {
    trace(' DISCORD '.bold().bg_blue() + ' Client has received an error! ($errorCode) "${cast (message, String)}"');
  }

  // public var type(get, set):DiscordActivityType;
  // public var state(get, set):String;
  // public var details(get, set):String;
  // public var startTimestamp(get, set):Int;
  // public var endTimestamp(get, set):Int;
  // public var largeImageKey(get, set):String;
  // public var largeImageText(get, set):String;
  // public var smallImageKey(get, set):String;
  // public var smallImageText(get, set):String;
  //
  //
  // public var partyId(get, set)
  // public var partySize(get, set)
  // public var partyMax(get, set)
  // public var partyPrivacy(get, set)
  //
  // public var buttons(get, set)
  //
  // public var matchSecret(get, set)
  // public var joinSecret(get, set)
  // public var spectateSecret(get, set)
}

typedef DiscordClientPresenceParams =
{
  /**
   * The first row of text below the game title.
   */
  var state:String;

  /**
   * The second row of text below the game title.
   * Use `null` to display no text.
   */
  var details:Null<String>;

  /**
   * A large, 4-row high image to the left of the content.
   */
  var ?largeImageKey:String;

  /**
   * A small, inset image to the bottom right of `largeImageKey`.
   */
  var ?smallImageKey:String;

  /**
   * How much of the song is left, in milliseconds.
   * Carried over from the old rich presence and not shown yet, `setPresence` sets no timestamps.
  **/
  var ?timeRemaining:Float;
}

class DiscordClientSandboxed
{
  public static function setPresence(params:DiscordClientPresenceParams):Void
  {
    DiscordClient.instance.setPresence(params);
  }

  public static function shutdown():Void
  {
    DiscordClient.instance.shutdown();
  }
}
#else
class DiscordClientSandboxed
{
  public static function setPresence(params:Dynamic):Void
  {
    // Do nothing.
  }

  public static function shutdown():Void
  {
    // Do nothing.
  }
}
#end
