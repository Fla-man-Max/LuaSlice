package funkin.ui.options;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.util.FlxSpriteUtil;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.util.FlxColor;
import funkin.util.TouchUtil;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import openfl.geom.Rectangle;

class NoteColorPicker extends FlxSpriteGroup
{
  public static inline final BAR_WIDTH:Int = 320;
  public static inline final BAR_HEIGHT:Int = 26;
  static inline final BAR_GAP:Int = 46;
  static inline final CURSOR_GAP:Float = 30;
  static inline final STEP:Float = 0.01;
  static inline final REPEAT_DELAY:Float = 0.35;
  static inline final REPEAT_RATE:Float = 0.03;
  static final LABELS:Array<String> = ['HUE', 'SATURATION', 'BRIGHTNESS', 'HEX'];
  static final FONT:String = 'ui/fonts/FunkinLingLong';
  static final CODE_FONT:String = 'ui/fonts/Inconsolata Bold';

  public var onChange:Null<Int->Void> = null;
  public var focused(default, set):Bool = false;
  public var row(default, set):Int = 0;
  public var rgb(default, null):Int = 0;

  var hue:Float = 0;
  var saturation:Float = 0;
  var brightness:Float = 1;
  var bars:Array<FlxSprite> = [];
  var markers:Array<FlxSprite> = [];
  var labels:Array<FlxText> = [];
  var hexText:FlxText;
  var cursor:FlxSprite;
  var dragBar:Int = -1;
  var cursorTime:Float = 0;
  var holdTime:Float = 0;
  var hexBuffer:String = '';
  var hexTyping:Bool = false;
  var softTyping:Bool = false;

  public function new(x:Float, y:Float)
  {
    super(x, y);

    for (i in 0...3)
    {
      var label:FlxText = new FlxText(0, i * BAR_GAP, BAR_WIDTH, LABELS[i]);
      label.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 18, 0xFFFFFFFF, FlxTextAlign.LEFT);
      labels.push(label);
      add(label);

      var bar:FlxSprite = new FlxSprite(0, i * BAR_GAP + 22);
      bar.makeGraphic(BAR_WIDTH, BAR_HEIGHT, 0xFF000000, true);
      bars.push(bar);
      add(bar);

      var marker:FlxSprite = new FlxSprite(0, i * BAR_GAP + 22 - 4);
      marker.makeGraphic(6, BAR_HEIGHT + 8, 0xFFFFFFFF);
      markers.push(marker);
      add(marker);
    }

    var hexLabel:FlxText = new FlxText(0, 3 * BAR_GAP, BAR_WIDTH, LABELS[3]);
    hexLabel.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 18, 0xFFFFFFFF, FlxTextAlign.LEFT);
    labels.push(hexLabel);
    add(hexLabel);

    hexText = new FlxText(0, 3 * BAR_GAP + 22, BAR_WIDTH, '#000000');
    hexText.setFormat(funkin.assets.Paths.font(CODE_FONT, 'ttf'), 28, 0xFFFFFFFF, FlxTextAlign.LEFT);
    add(hexText);

    cursor = new FlxSprite(-CURSOR_GAP, 0);
    cursor.makeGraphic(20, 22, FlxColor.TRANSPARENT, true);
    var tip:Array<FlxPoint> = [FlxPoint.get(3, 2), FlxPoint.get(18, 11), FlxPoint.get(3, 20)];
    FlxSpriteUtil.drawPolygon(cursor, tip, 0xFFFFDD33, {thickness: 3, color: 0xFF000000});
    for (point in tip) point.put();
    add(cursor);

    setColor(0xFF0000);
    focused = false;
    FlxG.stage.window.onTextInput.add(onTextInput);
    FlxG.stage.window.onKeyDown.add(onKeyDown);
  }

  function set_focused(value:Bool):Bool
  {
    focused = value;
    hexTyping = false;
    refreshHighlight();
    return value;
  }

  function set_row(value:Int):Int
  {
    row = Std.int(FlxMath.bound(value, 0, 3));
    hexTyping = false;
    refreshHighlight();
    refreshHex();
    return row;
  }

  function refreshHighlight():Void
  {
    for (i in 0...labels.length) labels[i].color = focused && i == row ? 0xFFFFDD33 : 0xFFFFFFFF;
    if (cursor != null)
    {
      cursor.visible = focused;
      cursor.y = y + row * BAR_GAP + 24;
    }
  }

  public function setColor(value:Int):Void
  {
    value &= 0xFFFFFF;
    if (value == rgb && bars[0] != null && hexText.text != '#000000') return;
    var color:FlxColor = FlxColor.fromRGB((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF);
    if (value != currentRgb())
    {
      hue = color.hue;
      saturation = color.saturation;
      brightness = color.brightness;
    }
    rgb = value;
    redraw();
  }

  function currentRgb():Int
  {
    return FlxColor.fromHSB(hue, saturation, brightness).to24Bit();
  }

  function redraw():Void
  {
    var hueBar:FlxSprite = bars[0];
    var satBar:FlxSprite = bars[1];
    var briBar:FlxSprite = bars[2];
    for (px in 0...BAR_WIDTH)
    {
      var t:Float = px / (BAR_WIDTH - 1);
      hueBar.pixels.fillRect(new Rectangle(px, 0, 1, BAR_HEIGHT), FlxColor.fromHSB(t * 360, 1, 1));
      satBar.pixels.fillRect(new Rectangle(px, 0, 1, BAR_HEIGHT), FlxColor.fromHSB(hue, t, brightness));
      briBar.pixels.fillRect(new Rectangle(px, 0, 1, BAR_HEIGHT), FlxColor.fromHSB(hue, saturation, t));
    }
    for (bar in bars) bar.dirty = true;
    markers[0].x = x + hue / 360 * (BAR_WIDTH - 1) - 3;
    markers[1].x = x + saturation * (BAR_WIDTH - 1) - 3;
    markers[2].x = x + brightness * (BAR_WIDTH - 1) - 3;
    refreshHex();
  }

  function refreshHex():Void
  {
    if (hexText == null) return;
    if (hexTyping) hexText.text = '#' + hexBuffer + [for (i in hexBuffer.length...6) '_'].join('');
    else
      hexText.text = '#' + StringTools.hex(rgb, 6);
  }

  function applyHsb():Void
  {
    var value:Int = currentRgb();
    rgb = value;
    redraw();
    if (onChange != null) onChange(value);
  }

  function setBarValue(index:Int, t:Float):Void
  {
    t = FlxMath.bound(t, 0, 1);
    switch (index)
    {
      case 0:
        hue = t * 360;
      case 1:
        saturation = t;
      default:
        brightness = t;
    }
    applyHsb();
  }

  function barValue(index:Int):Float
  {
    return switch (index)
    {
      case 0: hue / 360;
      case 1: saturation;
      default: brightness;
    }
  }

  function typedDigit(key:Int):String
  {
    if (key >= 48 && key <= 57) return String.fromCharCode(key);
    if (key >= 96 && key <= 105) return String.fromCharCode(key - 48);
    if (key >= 65 && key <= 70) return String.fromCharCode(key);
    return '';
  }

  function updateHex():Void
  {
    var key:Int = FlxG.keys.firstJustPressed();
    if (key <= 0) return;
    if (key == 8)
    {
      removeHexDigit();
      return;
    }
    addHexDigit(typedDigit(key));
  }

  function removeHexDigit():Void
  {
    if (hexTyping && hexBuffer.length > 0)
    {
      hexBuffer = hexBuffer.substr(0, hexBuffer.length - 1);
      refreshHex();
    }
  }

  function addHexDigit(digit:String):Void
  {
    if (digit == '') return;
    if (!hexTyping)
    {
      hexTyping = true;
      hexBuffer = '';
    }
    if (hexBuffer.length < 6) hexBuffer += digit;
    if (hexBuffer.length == 6)
    {
      var value:Null<Int> = Std.parseInt('0x' + hexBuffer);
      hexTyping = false;
      if (value != null)
      {
        var color:FlxColor = FlxColor.fromRGB((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF);
        hue = color.hue;
        saturation = color.saturation;
        brightness = color.brightness;
        rgb = value;
        redraw();
        if (onChange != null) onChange(value);
      }
      if (softTyping) stopTyping();
    }
    refreshHex();
  }

  public function isTyping():Bool
  {
    return softTyping;
  }

  function startTyping():Void
  {
    row = 3;
    softTyping = true;
    hexTyping = true;
    hexBuffer = '';
    FlxG.keys.enabled = false;
    FlxG.stage.window.textInputEnabled = true;
    refreshHex();
  }

  public function stopTyping():Void
  {
    if (!softTyping) return;
    softTyping = false;
    hexTyping = false;
    FlxG.stage.window.textInputEnabled = false;
    FlxG.keys.enabled = true;
    refreshHex();
  }

  function onTextInput(text:String):Void
  {
    if (!softTyping || text == null) return;
    for (i in 0...text.length)
    {
      final digit = text.charAt(i).toUpperCase();
      if ('0123456789ABCDEF'.indexOf(digit) >= 0) addHexDigit(digit);
    }
  }

  function onKeyDown(key:KeyCode, modifier:KeyModifier):Void
  {
    if (!softTyping) return;
    if (key == KeyCode.BACKSPACE) removeHexDigit();
    else if (key == KeyCode.RETURN || key == KeyCode.NUMPAD_ENTER || key == KeyCode.RETURN2 || key == KeyCode.ESCAPE
      || key == KeyCode.APP_CONTROL_BACK) stopTyping();
  }

  function overlapsHex(px:Float, py:Float):Bool
  {
    return px >= hexText.x && px <= hexText.x + BAR_WIDTH && py >= hexText.y - 24 && py <= hexText.y + 44;
  }

  function updateKeys(elapsed:Float):Void
  {
    if (FlxG.keys.justPressed.UP) row = row - 1;
    else if (FlxG.keys.justPressed.DOWN) row = row + 1;

    if (row == 3)
    {
      if (!softTyping) updateHex();
      return;
    }

    var direction:Int = FlxG.keys.pressed.LEFT ? -1 : (FlxG.keys.pressed.RIGHT ? 1 : 0);
    if (direction == 0)
    {
      holdTime = 0;
      return;
    }
    var fire:Bool = false;
    if (holdTime == 0) fire = true;
    holdTime += elapsed;
    if (holdTime > REPEAT_DELAY)
    {
      holdTime -= REPEAT_RATE;
      fire = true;
    }
    if (fire) setBarValue(row, barValue(row) + direction * STEP * (FlxG.keys.pressed.SHIFT ? 5 : 1));
  }

  function updatePointer():Void
  {
    if (TouchUtil.justPressed)
    {
      var px:Float = TouchUtil.touch.screenX;
      var py:Float = TouchUtil.touch.screenY;
      if (overlapsHex(px, py))
      {
        if (!softTyping) startTyping();
        return;
      }
      stopTyping();
      for (i in 0...3)
      {
        var bar:FlxSprite = bars[i];
        if (px >= bar.x && px <= bar.x + BAR_WIDTH && py >= bar.y - 12 && py <= bar.y + BAR_HEIGHT + 12)
        {
          dragBar = i;
          row = i;
        }
      }
    }
    if (dragBar >= 0)
    {
      if (TouchUtil.pressed) setBarValue(dragBar, (TouchUtil.touch.screenX - bars[dragBar].x) / (BAR_WIDTH - 1));
      else
        dragBar = -1;
    }
  }

  public function isDragging():Bool
  {
    return dragBar >= 0;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    cursorTime += elapsed;
    cursor.x = x - CURSOR_GAP + Math.sin(cursorTime * 8) * 3;
    updatePointer();
    if (focused) updateKeys(elapsed);
  }

  override public function destroy():Void
  {
    stopTyping();
    FlxG.stage.window.onTextInput.remove(onTextInput);
    FlxG.stage.window.onKeyDown.remove(onKeyDown);
    super.destroy();
  }
}
