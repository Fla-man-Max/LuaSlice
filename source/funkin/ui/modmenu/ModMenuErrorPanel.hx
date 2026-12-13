package funkin.ui.modmenu;

import flixel.text.FlxText;
import funkin.graphics.FunkinSprite;
import funkin.group.FunkinGroup.FunkinSpriteGroup;
import funkin.ui.FullScreenScaleMode;

class ModMenuErrorPanel extends FunkinSpriteGroup
{
  static inline final LABEL_FONT:String = 'ui/fonts/FunkinLingLong';
  static inline final BODY_FONT:String = 'ui/fonts/Inconsolata Bold';
  static inline final PANEL_X:Float = 7;
  static inline final LABEL_Y:Float = 132;
  static inline final LABEL_WIDTH:Int = 110;
  static inline final LABEL_HEIGHT:Int = 30;
  static inline final BOX_Y:Float = 163;
  static inline final BOX_WIDTH:Int = 220;
  static inline final BOX_HEIGHT:Int = 300;
  static inline final BAR_HEIGHT:Int = 22;
  static inline final PADDING:Int = 6;
  static inline final PREVIEW_CHARS:Int = 320;

  public var bar(default, null):FunkinSprite;

  var labelBackground:FunkinSprite;
  var labelText:FlxText;
  var box:FunkinSprite;
  var bodyText:FlxText;
  var barText:FlxText;

  public function new()
  {
    super();

    var left:Float = PANEL_X + FullScreenScaleMode.gameCutoutSize.x / 10;

    labelBackground = new FunkinSprite(0, 0);
    labelBackground.makeSolidColor(LABEL_WIDTH, LABEL_HEIGHT, 0xFF1A0000);
    labelBackground.localX = left + 8;
    labelBackground.localY = LABEL_Y;
    labelBackground.scrollFactor.set(0, 0);
    add(labelBackground);

    labelText = new FlxText(0, 0, LABEL_WIDTH);
    labelText.setFormat(funkin.assets.Paths.font(LABEL_FONT, 'otf'), 28, 0xFFFF1A1A, FlxTextAlign.CENTER);
    labelText.text = 'ERROR!';
    labelText.localX = labelBackground.localX;
    labelText.localY = LABEL_Y - 2;
    labelText.scrollFactor.set(0, 0);
    add(labelText);

    box = new FunkinSprite(0, 0);
    box.makeSolidColor(BOX_WIDTH, BOX_HEIGHT, 0xE61A0030);
    box.localX = left;
    box.localY = BOX_Y;
    box.scrollFactor.set(0, 0);
    add(box);

    bodyText = new FlxText(0, 0, BOX_WIDTH - PADDING * 2);
    bodyText.setFormat(funkin.assets.Paths.font(BODY_FONT, 'ttf'), 14, 0xFFFFFFFF, FlxTextAlign.LEFT);
    bodyText.fieldHeight = BOX_HEIGHT - BAR_HEIGHT - PADDING * 2;
    bodyText.localX = left + PADDING;
    bodyText.localY = BOX_Y + PADDING;
    bodyText.scrollFactor.set(0, 0);
    add(bodyText);

    bar = new FunkinSprite(0, 0);
    bar.makeSolidColor(BOX_WIDTH, BAR_HEIGHT, 0xFF4A4A52);
    bar.localX = left;
    bar.localY = BOX_Y + BOX_HEIGHT - BAR_HEIGHT;
    bar.scrollFactor.set(0, 0);
    add(bar);

    barText = new FlxText(0, 0, BOX_WIDTH);
    barText.setFormat(funkin.assets.Paths.font(LABEL_FONT, 'otf'), 14, 0xFFD2D2D8, FlxTextAlign.CENTER);
    #if FEATURE_TOUCH_CONTROLS
    barText.text = 'Tap here to read the full error!';
    #else
    barText.text = 'Press here to read the full error!';
    #end
    barText.localX = left;
    barText.localY = bar.localY + 2;
    barText.scrollFactor.set(0, 0);
    add(barText);

    visible = false;
  }

  public function setCamera(target:flixel.FlxCamera):Void
  {
    camera = target;

    forEach(function(child:flixel.FlxSprite):Void
    {
      child.camera = target;
    });
  }

  public function setWarnings(list:Array<String>):Void
  {
    var text:String = list.map(entry -> '- ' + entry).join('\n');

    if (text.length > PREVIEW_CHARS)
    {
      var cut:Int = text.lastIndexOf(' ', PREVIEW_CHARS);
      text = text.substr(0, cut > 0 ? cut : PREVIEW_CHARS) + '...';
    }

    bodyText.text = text;
  }
}
