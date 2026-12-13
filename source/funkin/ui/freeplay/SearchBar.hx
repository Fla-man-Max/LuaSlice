package funkin.ui.freeplay;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import funkin.graphics.FunkinSprite;
import funkin.util.TouchUtil;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;

class SearchBar extends FlxSpriteGroup
{
  static inline final TEXT_X:Float = 105;
  static inline final TEXT_Y:Float = 84;
  static inline final TEXT_WIDTH:Float = 410;
  static inline final TEXT_SIZE:Int = 28;
  static inline final FADE_WIDTH:Int = 46;
  static inline final SCROLL_SPEED:Float = 420;
  static inline final MAX_LENGTH:Int = 40;
  static inline final FADE_AFTER:Int = 28;
  static inline final SLIDE_DISTANCE:Float = 160;

  public var query(default, null):String = '';
  public var typing(default, null):Bool = false;
  public var justClosed(default, null):Bool = false;
  public var onChange:Null<String->Void> = null;

  var box:FunkinSprite;
  var label:FlxText;
  var fadeLeft:FlxSprite;
  var fadeRight:FlxSprite;
  var restY:Float;
  var shown:Bool = false;
  var ready:Bool = false;
  var slide:Null<FlxTween> = null;
  var scroll:Float = 0;
  var blink:Float = 0;
  var pendingEnter:Bool = false;

  public function new(x:Float, y:Float)
  {
    super(x, y);
    restY = y;

    box = new FunkinSprite(0, 0).loadTextureAtlas('ui/freeplay/searchbox');
    box.anim.addByFrameLabel('loading', 'SearchBoxLoading', 24, false);
    box.anim.addByFrameLabel('idle', 'SearchBox', 24, false);
    box.animation.onFinish.add(name -> if (name == 'loading') box.animation.play('idle', true));
    box.animation.play('idle', true);
    add(box);

    label = new FlxText(TEXT_X, TEXT_Y, 0, '', TEXT_SIZE);
    label.setFormat(funkin.assets.Paths.font('ui/fonts/5by7'), TEXT_SIZE, 0xFFFFFFFF, FlxTextAlign.LEFT);
    add(label);

    var gradient = funkin.assets.Paths.image('ui/freeplay/searchbox/gradient').toFlxGraphicAsset();
    fadeLeft = new FlxSprite(TEXT_X, TEXT_Y).loadGraphic(gradient);
    fadeLeft.flipX = true;
    fadeRight = new FlxSprite(TEXT_X + TEXT_WIDTH - FADE_WIDTH, TEXT_Y).loadGraphic(gradient);
    for (fade in [fadeLeft, fadeRight])
    {
      fade.setGraphicSize(FADE_WIDTH, Std.int(label.height));
      fade.updateHitbox();
      add(fade);
    }

    visible = false;
    FlxG.stage.window.onTextInput.add(onTextInput);
    FlxG.stage.window.onKeyDown.add(onKeyDown);
    refreshView();
  }

  public function setShown(value:Bool):Void
  {
    if (value == shown) return;
    shown = value;
    slide?.cancel();
    if (!value)
    {
      stopTyping();
      visible = false;
      ready = false;
      return;
    }
    visible = true;
    ready = false;
    y = restY - SLIDE_DISTANCE;
    box.animation.play('loading', true);
    slide = FlxTween.tween(this, {y: restY}, 0.35, {ease: FlxEase.quartOut, onComplete: _ -> ready = true});
  }

  function startTyping():Void
  {
    typing = true;
    blink = 0;
    FlxG.stage.window.textInputEnabled = true;
    refreshView();
  }

  function stopTyping():Void
  {
    if (!typing) return;
    typing = false;
    justClosed = true;
    FlxG.stage.window.textInputEnabled = false;
    refreshView();
  }

  function setQuery(value:String):Void
  {
    if (value == query) return;
    query = value;
    scroll = Math.max(0, labelWidth() - TEXT_WIDTH);
    box.animation.play('loading', true);
    if (onChange != null) onChange(query);
  }

  function onTextInput(text:String):Void
  {
    if (!typing || text == null) return;
    var clean:String = ~/[\r\n\t]/g.replace(text, '');
    if (clean != '') setQuery((query + clean).substr(0, MAX_LENGTH));
  }

  function onKeyDown(key:KeyCode, modifier:KeyModifier):Void
  {
    if (!typing) return;
    if (key == KeyCode.BACKSPACE && query.length > 0) setQuery(query.substr(0, query.length - 1));
    else if (key == KeyCode.RETURN || key == KeyCode.NUMPAD_ENTER || key == KeyCode.RETURN2) pendingEnter = true;
  }

  function labelWidth():Float
  {
    return label.textField.textWidth + 4;
  }

  override public function update(elapsed:Float):Void
  {
    justClosed = false;
    super.update(elapsed);
    if (!visible) return;

    if (pendingEnter)
    {
      pendingEnter = false;
      stopTyping();
      return;
    }

    if (!typing)
    {
      if (ready && TouchUtil.justPressed && TouchUtil.overlaps(box, camera)) startTyping();
      refreshView();
      return;
    }

    var direction:Int = (FlxG.keys.pressed.RIGHT ? 1 : 0) - (FlxG.keys.pressed.LEFT ? 1 : 0);
    if (direction != 0) scroll += direction * SCROLL_SPEED * elapsed;

    blink += elapsed;
    refreshView();
  }

  function refreshView():Void
  {
    var cursor:String = typing && (blink % 1.0) < 0.5 ? '_' : '';
    label.text = query == '' && !typing ? 'Search...' : query + cursor;
    label.alpha = query == '' && !typing ? 0.5 : 1;

    var overflow:Float = Math.max(0, labelWidth() - TEXT_WIDTH);
    scroll = Math.min(Math.max(scroll, 0), overflow);

    label.x = x + TEXT_X - scroll;
    var clip:FlxRect = label.clipRect ?? FlxRect.get();
    clip.set(scroll, 0, TEXT_WIDTH, label.height);
    label.clipRect = clip;

    var long:Bool = query.length > FADE_AFTER;
    fadeLeft.visible = long && scroll > 0;
    fadeRight.visible = long && scroll < overflow;
  }

  override public function destroy():Void
  {
    FlxG.stage.window.onTextInput.remove(onTextInput);
    FlxG.stage.window.onKeyDown.remove(onKeyDown);
    if (typing) FlxG.stage.window.textInputEnabled = false;
    slide?.cancel();
    super.destroy();
  }
}
