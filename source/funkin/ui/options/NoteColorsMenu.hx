package funkin.ui.options;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.util.FlxColor;
import funkin.Preferences;
import funkin.audio.FunkinSound;
import flixel.math.FlxPoint;
import flixel.util.FlxSpriteUtil;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.graphics.FunkinCamera;
import funkin.play.notes.NoteRgb;
import funkin.play.notes.StrumlineNote;
import funkin.ui.Page;
import funkin.ui.mainmenu.MenuSlant;
import funkin.util.TouchUtil;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinBackButton;
#end

class NoteColorsMenu extends Page<OptionsState.OptionsMenuPageName>
{
  static final DIRECTION_NAMES:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
  static final TITLE_FONT:String = 'ui/fonts/FunkinLingLong';
  static final BODY_FONT:String = 'ui/fonts/Inconsolata Bold';
  static inline final PANEL_WIDTH:Int = 520;
  static inline final ARROW_X:Float = 590;
  static inline final ARROW_SPACING:Float = 150;
  static inline final ARROW_Y:Float = 90;
  static inline final GLOW_INTERVAL:Float = 1.2;
  static inline final SAVE_INTERVAL:Float = 0.08;
  static inline final BUTTON_X:Float = 40;
  static inline final BUTTON_WIDTH:Int = 340;
  static inline final BUTTON_HEIGHT:Int = 54;

  var arrows:Array<StrumlineNote> = [];
  var bodySwatches:Array<FlxSprite> = [];
  var outlineSwatches:Array<FlxSprite> = [];
  var pointer:FlxSprite;
  var picker:NoteColorPicker;
  var menuCamera:FunkinCamera;
  var directionText:FlxText;
  var hintText:FlxText;
  var buttons:Array<FlxSprite> = [];
  var buttonTexts:Array<FlxText> = [];
  var buttonActions:Array<Void->Void> = [];
  var selected:Int = 0;
  var focus:Int = 0;
  var picking:Bool = false;
  var glowTimer:Float = 0;
  var saveTimer:Float = 0;
  var pendingColor:Null<Int> = null;
  #if FEATURE_TOUCH_CONTROLS
  var backButton:FunkinBackButton;
  #end

  public function new()
  {
    super();

    add(new MenuSlant(0, 0, PANEL_WIDTH, FlxG.height));

    var title:FlxText = new FlxText(BUTTON_X, 36, 440, 'NOTE COLORS');
    title.setFormat(funkin.assets.Paths.font(TITLE_FONT, 'otf'), 52, 0xFFFFFFFF, FlxTextAlign.LEFT);
    add(title);

    directionText = new FlxText(BUTTON_X, 112, 440, '');
    directionText.setFormat(funkin.assets.Paths.font(TITLE_FONT, 'otf'), 30, 0xFFFFFFFF, FlxTextAlign.LEFT);
    add(directionText);

    var style = NoteStyleRegistry.instance.fetchDefault();
    for (i in 0...4)
    {
      var arrow:StrumlineNote = new StrumlineNote(style, true, i);
      arrow.x = ARROW_X + i * ARROW_SPACING;
      arrow.y = ARROW_Y;
      arrows.push(arrow);
      add(arrow);

      var body:FlxSprite = new FlxSprite(arrow.x + 36, ARROW_Y + 190).makeGraphic(1, 1, 0xFFFFFFFF);
      body.setGraphicSize(96, 30);
      body.updateHitbox();
      bodySwatches.push(body);
      add(body);

      var outline:FlxSprite = new FlxSprite(arrow.x + 36, ARROW_Y + 226).makeGraphic(1, 1, 0xFFFFFFFF);
      outline.setGraphicSize(96, 14);
      outline.updateHitbox();
      outlineSwatches.push(outline);
      add(outline);
    }

    pointer = new FlxSprite(0, ARROW_Y + 248);
    pointer.makeGraphic(40, 22, FlxColor.TRANSPARENT, true);
    var tip:Array<FlxPoint> = [FlxPoint.get(20, 3), FlxPoint.get(37, 20), FlxPoint.get(3, 20)];
    FlxSpriteUtil.drawPolygon(pointer, tip, 0xFFFFDD33, {thickness: 3, color: 0xFF000000});
    for (point in tip) point.put();
    add(pointer);

    picker = new NoteColorPicker(ARROW_X + 30, ARROW_Y + 300);
    picker.onChange = color -> pendingColor = color;
    add(picker);

    #if (FEATURE_HAXEUI && (windows || android))
    addButton('NOTE STYLES', 400, openStyleEditor);
    #end
    addButton('RESET COLORS', 466, resetColors);

    hintText = new FlxText(BUTTON_X, FlxG.height - 70, 450, '');
    hintText.setFormat(funkin.assets.Paths.font(BODY_FONT, 'ttf'), 16, 0xFFD2D2D8, FlxTextAlign.LEFT);
    add(hintText);

    #if FEATURE_TOUCH_CONTROLS
    backButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, () -> {
      stopPicking();
      exit();
    }, 1.0);
    add(backButton);
    #end

    menuCamera = new FunkinCamera('noteColors');
    FlxG.cameras.add(menuCamera, false);
    menuCamera.bgColor = 0x0;
    cameras = [menuCamera];

    selectArrow(0, false);
    refreshHint();
  }

  function addButton(label:String, y:Float, action:Void->Void):Void
  {
    var button:FlxSprite = new FlxSprite(BUTTON_X, y).makeGraphic(BUTTON_WIDTH, BUTTON_HEIGHT, 0xFFFFFFFF);
    add(button);
    var text:FlxText = new FlxText(BUTTON_X, y + 8, BUTTON_WIDTH, label);
    text.setFormat(funkin.assets.Paths.font(TITLE_FONT, 'otf'), 30, 0xFFFFFFFF, FlxTextAlign.CENTER);
    add(text);
    buttons.push(button);
    buttonTexts.push(text);
    buttonActions.push(action);
    refreshButtons();
  }

  function refreshButtons():Void
  {
    for (i in 0...buttons.length)
    {
      var active:Bool = focus == i + 1;
      buttons[i].color = active ? 0xFFFFDD33 : 0xFF303038;
      buttonTexts[i].color = active ? 0xFF000000 : 0xFFFFFFFF;
    }
  }

  function refreshHint():Void
  {
    #if mobile
    hintText.text = 'Tap an arrow, then drag the bars.\nTap HEX to type a colour code.';
    #else
    if (picking) hintText.text = 'UP / DOWN: pick a bar   LEFT / RIGHT: change it\nHEX: type the six digits   ENTER or BACK: done';
    else
      hintText.text = 'LEFT / RIGHT: pick an arrow   ENTER: change its colour\nUP / DOWN: buttons   BACK: leave';
    #end
  }

  function selectArrow(index:Int, sound:Bool = true):Void
  {
    if (sound) FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
    applyPendingColor();
    arrows[selected].playStatic();
    selected = index;
    glowTimer = GLOW_INTERVAL;
    picker.setColor(Preferences.getNoteColor(selected));
    directionText.text = DIRECTION_NAMES[selected] + ' ARROW';
    pointer.x = arrows[selected].x + 63;
    refreshSwatches();
  }

  function refreshSwatches():Void
  {
    for (i in 0...4)
    {
      bodySwatches[i].color = Preferences.getNoteColor(i) | 0xFF000000;
      outlineSwatches[i].color = NoteRgb.outlineColor(i);
    }
    var current:Int = Preferences.getNoteColor(selected);
    directionText.color = FlxColor.fromRGB((current >> 16) & 0xFF, (current >> 8) & 0xFF, current & 0xFF);
  }

  function applyPendingColor():Void
  {
    if (pendingColor == null) return;
    Preferences.setNoteColor(selected, pendingColor);
    pendingColor = null;
    saveTimer = 0;
    refreshSwatches();
  }

  function resetColors():Void
  {
    Preferences.resetNoteColors();
    pendingColor = null;
    picker.setColor(Preferences.getNoteColor(selected));
    refreshSwatches();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.6);
  }

  #if (FEATURE_HAXEUI && (windows || android))
  function openStyleEditor():Void
  {
    applyPendingColor();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.6);
    OptionsState.requestedPage = funkin.ui.options.OptionsState.OptionsMenuPageName.Colors;
    funkin.ui.transition.Transition.switchState(() -> new funkin.ui.debug.notestyle.NoteStyleEditorState(), {
      transition: None,
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }
  #end

  function startPicking():Void
  {
    picking = true;
    picker.focused = true;
    refreshHint();
  }

  function stopPicking():Void
  {
    picker.stopTyping();
    applyPendingColor();
    picking = false;
    picker.focused = false;
    refreshHint();
  }

  function handlePointer():Void
  {
    if (!TouchUtil.justPressed) return;

    for (i in 0...4)
    {
      if (TouchUtil.overlaps(arrows[i], menuCamera))
      {
        if (i != selected) selectArrow(i);
        focus = 0;
        refreshButtons();
        return;
      }
    }

    for (i in 0...buttons.length)
    {
      if (TouchUtil.overlaps(buttons[i], menuCamera))
      {
        stopPicking();
        buttonActions[i]();
        return;
      }
    }
  }

  override function updateEnabled(elapsed:Float):Void
  {
    handlePointer();

    glowTimer += elapsed;
    if (glowTimer >= GLOW_INTERVAL)
    {
      glowTimer = 0;
      arrows[selected].playConfirm();
      arrows[selected].hitHeld = false;
    }

    saveTimer += elapsed;
    if (pendingColor != null && saveTimer >= SAVE_INTERVAL) applyPendingColor();

    if (picker.isTyping())
    {
      canExit = false;
      return;
    }

    if (picking)
    {
      var rawBack:Bool = FlxG.keys.justPressed.ESCAPE || (picker.row != 3 && controls.BACK_P);
      if (rawBack || (controls.ACCEPT_P && picker.row != 3) || FlxG.keys.justPressed.ENTER)
      {
        stopPicking();
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'), 0.6);
      }
      canExit = false;
      return;
    }

    canExit = true;
    super.updateEnabled(elapsed);

    if (controls.UI_DOWN_P && focus < buttons.length)
    {
      focus++;
      refreshButtons();
      FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
    }
    else if (controls.UI_UP_P && focus > 0)
    {
      focus--;
      refreshButtons();
      FunkinSound.playOnce(Paths.sound('scrollMenu'), 0.4);
    }

    if (focus == 0)
    {
      if (controls.UI_LEFT_P) selectArrow((selected + 3) % 4);
      else if (controls.UI_RIGHT_P) selectArrow((selected + 1) % 4);
      else if (controls.ACCEPT_P)
      {
        FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.6);
        startPicking();
      }
    }
    else if (controls.ACCEPT_P)
    {
      buttonActions[focus - 1]();
    }
  }
}
