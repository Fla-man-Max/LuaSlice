package funkin.ui.options;

import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxPoint;
import funkin.ui.AtlasText.AtlasFont;
import funkin.ui.Page;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.ui.TextMenuList.TextMenuItem;
import funkin.ui.options.items.CheckboxPreferenceItem;
import funkin.ui.options.items.NumberPreferenceItem;
import funkin.ui.options.items.EnumPreferenceItem;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinBackButton;
#if !android
import funkin.touch.input.ControlsHandler;
import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;
#end
import funkin.util.TouchUtil;
import funkin.util.SwipeUtil;
#end
import funkin.util.HapticUtil;
import lime.ui.WindowVSyncMode;
import funkin.util.WindowUtil;
import funkin.util.WindowUtil.NVIDIAReflex;

class PreferencesMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;
  var preferenceItems:FlxTypedSpriteGroup<FlxSprite>;
  var preferenceDesc:Array<String> = [];
  var itemDesc:FlxText;
  var itemDescBox:FunkinSprite;
  var descBoxShader:Null<funkin.graphics.shaders.DescriptionBoxShader>;
  var menuCamera:FlxCamera;
  var hudCamera:FlxCamera;
  var camFollow:FlxObject;
  var rows:Map<TextMenuItem, PrefRow> = new Map();
  var sections:Array<TextMenuItem> = [];
  var sectionNames:Array<String> = [];
  var currentSection:Null<TextMenuItem> = null;
  var openSection:Null<TextMenuItem> = null;
  #if FEATURE_TOUCH_CONTROLS
  var backButton:FunkinBackButton;
  #end

  public function new()
  {
    super();

    menuCamera = new FunkinCamera('prefMenu');
    FlxG.cameras.add(menuCamera, false);
    menuCamera.bgColor = 0x0;

    hudCamera = new FlxCamera();
    FlxG.cameras.add(hudCamera, false);
    hudCamera.bgColor = 0x0;

    camera = menuCamera;

    add(items = new TextMenuList());
    items.cameras = [menuCamera];
    add(preferenceItems = new FlxTypedSpriteGroup<FlxSprite>());
    preferenceItems.cameras = [menuCamera];

    add(itemDescBox = new FunkinSprite());
    itemDescBox.cameras = [hudCamera];

    add(itemDesc = new FlxText(0, 0, 1180, null, 32));
    itemDesc.cameras = [hudCamera];

    createPrefItems();
    layoutRows(true);
    createPrefDescription();

    camFollow = new FlxObject(FlxG.width / 2, 0, 140, 70);

    menuCamera.follow(camFollow, null, 0.085);
    var margin = 160;
    menuCamera.deadzone.set(0, margin, menuCamera.width, menuCamera.height - margin * 2);
    menuCamera.minScrollY = 0;

    items.onChange.add(function(selected)
    {
      itemDesc.text = preferenceDesc[items.selectedIndex];
      layoutDescription();
    });

    #if FEATURE_TOUCH_CONTROLS
    backButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, exit, 1.0);
    add(backButton);
    backButton.cameras = [hudCamera];
    items.blocksTouchSelection = () -> backButton.confirming || TouchUtil.overlaps(backButton, hudCamera);
    #end
  }

  /**
   * Create the description for preferences.
   */
  function createPrefDescription():Void
  {
    itemDescBox.makeSolidColor(1, 1, FlxColor.BLACK);
    itemDescBox.alpha = 0.6;
    itemDesc.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 32, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    itemDesc.borderSize = 3;

    descBoxShader = new funkin.graphics.shaders.DescriptionBoxShader();
    itemDescBox.shader = descBoxShader;

    itemDesc.text = preferenceDesc[items.selectedIndex];
    layoutDescription();
  }

  function layoutDescription():Void
  {
    final padX:Float = 40;
    final padY:Float = 14;
    itemDesc.fieldWidth = FlxG.width - padX * 2;
    itemDesc.x = padX;

    final boxHeight:Float = itemDesc.height + padY * 2 + 36;
    if (descBoxShader != null) descBoxShader.heightPixels = boxHeight;
    itemDescBox.setGraphicSize(FlxG.width, Std.int(boxHeight));
    itemDescBox.updateHitbox();
    itemDescBox.setPosition(0, FlxG.height - 53 - boxHeight);
    itemDesc.y = itemDescBox.y + padY + 18;
  }

  /**
   * Create the menu items for each of the preferences.
   */
  function createPrefItems():Void {}

  function createSection(name:String, desc:String):Void
  {
    currentSection = null;
    var header:TextMenuItem = null;
    header = items.createItem(0, (120 * items.length) + 30, '$name >', AtlasFont.BOLD, function() toggleSection(header), true);
    header.cameras = [menuCamera];
    preferenceDesc.push(desc);
    trackRow(header, null);
    sections.push(header);
    sectionNames.push(name);
    currentSection = header;
  }

  function endSection():Void
  {
    currentSection = null;
  }

  function toggleSection(header:TextMenuItem):Void
  {
    openSection = openSection == header ? null : header;
    for (i => section in sections)
      section.atlasText.text = sectionNames[i] + (section == openSection ? ' ↓' : ' >');
    funkin.audio.FunkinSound.playOnce(funkin.assets.Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    layoutRows(false);
  }

  function trackRow(item:TextMenuItem, extra:Null<FlxSprite>):Void
  {
    rows.set(item, {
      extra: extra,
      extraDy: extra == null ? 0 : extra.y - item.y,
      section: currentSection,
      available: item.available,
      targetY: item.y
    });
  }

  function layoutRows(instant:Bool):Void
  {
    if (sections.length == 0) return;
    var nextY:Float = 30;
    for (item in items.members)
    {
      var row:Null<PrefRow> = rows.get(item);
      if (row == null) continue;
      var shown:Bool = row.section == null || row.section == openSection;
      if (shown && !item.visible && row.section != null) item.y = row.section.y;
      item.visible = shown;
      item.available = shown && row.available;
      if (row.extra != null) row.extra.visible = shown;
      row.targetY = nextY;
      if (instant) item.y = nextY;
      if (shown) nextY += 120;
    }
  }

  function updateRows(elapsed:Float):Void
  {
    if (sections.length == 0) return;
    var lerp:Float = Math.min(1, elapsed * 14);
    for (item in items.members)
    {
      var row:Null<PrefRow> = rows.get(item);
      if (row == null) continue;
      item.y += (row.targetY - item.y) * lerp;
      if (row.extra != null) row.extra.y = item.y + row.extraDy;
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (descBoxShader != null) descBoxShader.seconds += elapsed;

    updateRows(elapsed);

    // Positions the camera to the selected item.
    if (items != null) camFollow.y = items.selectedItem.y;

    // Indent the selected item.
    items.forEach(function(daItem:TextMenuItem)
    {
      var thyOffset:Int = 0;
      // Initializing thy text width (if thou text present)
      var thyTextWidth:Int = 0;
      switch (Type.typeof(daItem))
      {
        case TClass(CheckboxPreferenceItem):
          thyTextWidth = 0;
          thyOffset = 0;
        case TClass(EnumPreferenceItem):
          thyTextWidth = cast(daItem, EnumPreferenceItem<Dynamic>).lefthandText.getWidth();
          thyOffset = 0 + thyTextWidth - 75;
        case TClass(NumberPreferenceItem):
          thyTextWidth = cast(daItem, NumberPreferenceItem).lefthandText.getWidth();
          thyOffset = 0 + thyTextWidth - 75;
        default:
          // Huh?
      }

      if (items.selectedItem == daItem)
      {
        thyOffset += 150;
      }
      else
      {
        thyOffset += 120;
      }

      final notchOffset:Float = funkin.ui.FullScreenScaleMode.gameNotchSize.x;
      final labelX:Float = thyOffset + notchOffset;
      daItem.x = notchOffset;
      daItem.atlasText.x = labelX;
      daItem.width = FlxG.width - notchOffset * 2;
      daItem.height = 100;
    });
  }

  // - Preference item creation methods -
  // Should be moved into a separate PreferenceItems class but you can't access PreferencesMenu.items and PreferencesMenu.preferenceItems from outside.

  /**
   * Creates a pref item that works with booleans
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   */
  function createPrefItemCheckbox(prefName:String, prefDesc:String, onChange:Bool->Void, defaultValue:Bool, available:Bool = true):Void
  {
    var checkbox:CheckboxPreferenceItem = new CheckboxPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      120 * (items.length - 1 + 1),
      defaultValue,
      available
    );

    var item = items.createItem(0, (120 * items.length) + 30, prefName, AtlasFont.BOLD, function()
    {
      var value = !checkbox.currentValue;
      onChange(value);
      checkbox.currentValue = value;
    }, true, available);

    item.cameras = [menuCamera];
    checkbox.cameras = [menuCamera];
    preferenceItems.add(checkbox);
    preferenceDesc.push(prefDesc);
    trackRow(item, checkbox);
  }

  /**
   * Creates a pref item that works with general numbers
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param valueFormatter Will get called every time the game needs to display the float value; use this to change how the displayed value looks
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   * @param min Minimum value (example: 0)
   * @param max Maximum value (example: 10)
   * @param step The value to increment/decrement by (default = 0.1)
   * @param precision Rounds decimals up to a `precision` amount of digits (ex: 4 -> 0.1234, 2 -> 0.12)
   */
  function createPrefItemNumber(prefName:String,
    prefDesc:String,
    onChange:Float->Void,
    ?valueFormatter:Float->String,
    defaultValue:Float,
    min:Float,
    max:Float,
    step:Float = 0.1,
    precision:Int):Void
  {
    var item = new NumberPreferenceItem(funkin.ui.FullScreenScaleMode.gameNotchSize.x, (120 * items.length) + 30, prefName, defaultValue, min, max, step,
      precision, onChange, valueFormatter);
    item.cameras = [menuCamera];
    item.lefthandText.cameras = [menuCamera];
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
    trackRow(item, item.lefthandText);
  }

  /**
   * Creates a pref item that works with number percentages
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   * @param min Minimum value (default = 0)
   * @param max Maximum value (default = 100)
   */
  function createPrefItemPercentage(prefName:String, prefDesc:String, onChange:Int->Void, defaultValue:Int, min:Int = 0, max:Int = 100):Void
  {
    var newCallback = function(value:Float)
    {
      onChange(Std.int(value));
    };
    var formatter = function(value:Float)
    {
      return '${value}%';
    };
    var item = new NumberPreferenceItem(funkin.ui.FullScreenScaleMode.gameNotchSize.x, (120 * items.length) + 30, prefName, defaultValue, min, max, 10, 0,
      newCallback, formatter);
    item.cameras = [menuCamera];
    item.lefthandText.cameras = [menuCamera];
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
    trackRow(item, item.lefthandText);
  }

  /**
   * Creates a pref item that works with enums
   * @param values Maps enum values to display strings _(ex: `NoteHitSoundType.PingPong => "Ping pong"`)_
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   */
  function createPrefItemEnum<T>(prefName:String, prefDesc:String, values:Map<String, T>, onChange:String->T->Void, defaultKey:String, ?order:Array<String>):Void
  {
    var item = new EnumPreferenceItem<T>(funkin.ui.FullScreenScaleMode.gameNotchSize.x, (120 * items.length) + 30, prefName, values, defaultKey, onChange,
      order);
    item.cameras = [menuCamera];
    item.lefthandText.cameras = [menuCamera];
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
    trackRow(item, item.lefthandText);
  }

  override function exit():Void
  {
    camFollow.setPosition(640, 30);
    menuCamera.snapToTarget();
    super.exit();
  }
}

typedef PrefRow =
{
  var extra:Null<FlxSprite>;
  var extraDy:Float;
  var section:Null<TextMenuItem>;
  var available:Bool;
  var targetY:Float;
}
