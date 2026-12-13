package luaslice.online;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.PlayerSettings;
import funkin.util.TouchUtil;
import luaslice.online.OnlineMatch.OnlineResult;

class OnlineResultsSubState extends FlxSubState
{
  var title:FlxText;
  var body:FlxText;
  var footer:FlxText;
  var decided:Bool = false;
  var timer:Float = 0;

  public function new()
  {
    super();
  }

  override public function create():Void
  {
    super.create();
    final shade = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    shade.scale.set(FlxG.width * 2, FlxG.height * 2);
    shade.updateHitbox();
    shade.screenCenter();
    shade.alpha = 0.75;
    shade.scrollFactor.set();
    add(shade);

    title = makeText(110, 64);
    body = makeText(260, 30);
    footer = makeText(FlxG.height - 110, 24);
    refreshView();
  }

  function makeText(y:Float, size:Int):FlxText
  {
    final text = new FlxText(40, y, FlxG.width - 80, '');
    text.setFormat(Paths.font('ui/fonts/FunkinLingLong', 'otf'), size, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    text.borderSize = 2;
    text.scrollFactor.set();
    add(text);
    return text;
  }

  function describe(name:String, result:Null<OnlineResult>):String
  {
    if (result == null) return '${name}: still playing...';
    final state = result.died ? ' (died)' : '';
    return '${name}: ${result.score} points, ${result.accuracy}%, ${result.misses} misses, best combo ${result.combo}${state}';
  }

  function refreshView():Void
  {
    final outcome = OnlineMatch.winner();
    var peerLine = describe(OnlineMatch.peerName, OnlineMatch.peerFinal);
    if (OnlineMatch.peerFinal == null && OnlineMatch.peerGone) peerLine = '${OnlineMatch.peerName}: left the match';
    body.text = describe(OnlineMatch.myName, OnlineMatch.myFinal) + '\n\n' + peerLine;
    if (outcome == null)
    {
      title.text = 'WAITING FOR ${OnlineMatch.peerName.toUpperCase()}';
      title.color = FlxColor.WHITE;
      footer.text = 'Press ENTER or tap to go back to the lobby now';
      return;
    }
    title.text = outcome > 0 ? 'YOU WIN!' : (outcome < 0 ? 'YOU LOSE' : 'DRAW');
    title.color = outcome > 0 ? FlxColor.LIME : (outcome < 0 ? FlxColor.RED : FlxColor.YELLOW);
    footer.text = 'Press ENTER or tap to go back to the lobby';
    if (!decided)
    {
      decided = true;
      OnlineMatch.callHook('onOnlineMatchEnd', [outcome > 0]);
    }
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    OnlineMatch.pollMatch();
    refreshView();
    timer += elapsed;
    if (timer < 0.6) return;
    final controls = PlayerSettings.player1.controls;
    if (controls.ACCEPT_P || controls.BACK_P || TouchUtil.justReleased)
    {
      timer = -100;
      OnlineMatch.returnToLobby();
    }
  }
}
