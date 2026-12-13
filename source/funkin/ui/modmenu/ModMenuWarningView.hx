package funkin.ui.modmenu;

import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.graphics.FunkinSprite;
import funkin.group.FunkinGroup.FunkinSpriteGroup;

class ModMenuWarningView extends FunkinSpriteGroup
{
  static inline final FONT:String = 'ui/fonts/FunkinLingLong';
  static inline final PER_PAGE:Int = 4;
  static inline final MARGIN:Int = 90;

  public var isOpen(default, null):Bool = false;

  var background:FunkinSprite;
  var titleText:FlxText;
  var bodyText:FlxText;
  var footerText:FlxText;
  var entries:Array<String> = [];
  var page:Int = 0;

  public function new()
  {
    super();

    background = new FunkinSprite(0, 0);
    background.makeSolidColor(FlxG.width * 3, FlxG.height * 3, FlxColor.BLACK);
    background.localAlpha = 0.88;
    background.localX = -FlxG.width;
    background.localY = -FlxG.height;
    background.scrollFactor.set(0, 0);
    add(background);

    titleText = new FlxText(0, 0, FlxG.width - MARGIN * 2);
    titleText.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 36, 0xFFFFC040, FlxTextAlign.LEFT);
    titleText.localX = MARGIN;
    titleText.localY = 40;
    titleText.scrollFactor.set(0, 0);
    add(titleText);

    bodyText = new FlxText(0, 0, FlxG.width - MARGIN * 2);
    bodyText.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 22, FlxColor.WHITE, FlxTextAlign.LEFT);
    bodyText.localX = MARGIN;
    bodyText.localY = 110;
    bodyText.scrollFactor.set(0, 0);
    add(bodyText);

    footerText = new FlxText(0, 0, FlxG.width - MARGIN * 2);
    footerText.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 22, FlxColor.WHITE, FlxTextAlign.CENTER);
    footerText.localX = MARGIN;
    footerText.localY = FlxG.height - 60;
    footerText.localAlpha = 0.7;
    footerText.scrollFactor.set(0, 0);
    add(footerText);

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

  public function show(title:String, list:Array<String>):Void
  {
    titleText.text = title;
    entries = list;
    page = 0;
    isOpen = true;
    visible = true;
    redraw();
  }

  public function hide():Void
  {
    isOpen = false;
    visible = false;
  }

  public function turnPage(step:Int):Bool
  {
    var next:Int = page + step;
    if (next < 0 || next >= pageCount()) return false;

    page = next;
    redraw();
    return true;
  }

  function pageCount():Int
  {
    return Std.int(Math.max(1, Math.ceil(entries.length / PER_PAGE)));
  }

  function redraw():Void
  {
    var start:Int = page * PER_PAGE;
    var shown:Array<String> = entries.slice(start, start + PER_PAGE).map(text -> '- ' + text);
    bodyText.text = shown.join('\n\n');

    var last:Bool = page == pageCount() - 1;
    var footer:String = 'BACK to close';
    #if FEATURE_TOUCH_CONTROLS
    footer = last ? 'Tap or BACK to close' : 'Tap for the next page, BACK to close';
    #end
    if (pageCount() > 1) footer = 'Page ${page + 1} of ${pageCount()}   ' + footer;
    footerText.text = footer;
  }
}
