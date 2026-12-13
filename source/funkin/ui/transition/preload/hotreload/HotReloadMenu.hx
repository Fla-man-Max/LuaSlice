package funkin.ui.transition.preload.hotreload;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import funkin.util.TouchUtil;

class HotReloadMenu extends FlxSubState
{
  static final OPTIONS:Array<Array<String>> = [
    ['all', 'Everything (with mods)'],
    ['nomods', 'Everything without mods'],
    ['songs', 'Only songs and charts'],
    ['characters', 'Only characters'],
    ['stages', 'Only stages'],
    ['notestyles', 'Only note styles and HUD files'],
    ['cancel', 'Cancel']
  ];

  public static function open():Bool
  {
    if (FlxG.state == null) return false;
    if (funkin.util.plugins.ReloadAssetsDebugPlugin.hotReloadInProgress || ModReloader.isReloading) return false;
    var top:flixel.FlxState = FlxG.state;
    while (top.subState != null) top = top.subState;
    if (Std.isOfType(top, HotReloadMenu)) return false;
    top.openSubState(new HotReloadMenu());
    return true;
  }

  static final FONT:String = 'ui/fonts/FunkinLingLong';

  var rows:Array<FlxText> = [];
  var reloading:Bool = false;
  var quickPanelWasAllowed:Null<Bool>;
  var pausedParent:Null<flixel.FlxState>;
  var parentWasUpdating:Bool = false;
  var soundPaused:Bool = false;
  #if FEATURE_HAXEUI
  var disabledRoots:Array<haxe.ui.core.Component> = [];
  #end
  var selected:Int = 0;
  var menuCamera:FlxCamera;

  override public function create():Void
  {
    super.create();
    menuCamera = new FlxCamera();
    menuCamera.bgColor = 0x00000000;
    FlxG.cameras.add(menuCamera, false);
    cameras = [menuCamera];

    var shade:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xE6000000);
    shade.cameras = [menuCamera];
    add(shade);

    var title:FlxText = new FlxText(0, 110, FlxG.width, 'HOT RELOAD');
    title.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 44, 0xFFFFFFFF, CENTER, OUTLINE, 0xFF000000);
    title.cameras = [menuCamera];
    add(title);

    for (i in 0...OPTIONS.length)
    {
      var row:FlxText = new FlxText(0, 190 + i * 58, FlxG.width, OPTIONS[i][1]);
      row.setFormat(funkin.assets.Paths.font(FONT, 'otf'), 32, 0xFFFFFFFF, CENTER, OUTLINE, 0xFF000000);
      row.cameras = [menuCamera];
      rows.push(row);
      add(row);
    }
    refreshView();
    lockInput();
  }

  function lockInput():Void
  {
    pausedParent = _parentState;
    if (pausedParent != null)
    {
      parentWasUpdating = pausedParent.persistentUpdate;
      pausedParent.persistentUpdate = false;
    }
    FlxG.sound.pause();
    soundPaused = true;
    var panel = funkin.ui.quickpanel.QuickPanelState.instance;
    if (panel != null)
    {
      quickPanelWasAllowed = panel.allowOpen;
      panel.allowOpen = false;
    }
    #if FEATURE_HAXEUI
    for (root in haxe.ui.core.Screen.instance.rootComponents)
    {
      if (root == null || root.disabled) continue;
      root.disabled = true;
      disabledRoots.push(root);
    }
    #end
  }

  function unlockInput():Void
  {
    if (pausedParent != null)
    {
      pausedParent.persistentUpdate = parentWasUpdating;
      pausedParent = null;
    }
    if (soundPaused && !reloading) FlxG.sound.resume();
    soundPaused = false;
    var panel = funkin.ui.quickpanel.QuickPanelState.instance;
    if (panel != null && quickPanelWasAllowed != null) panel.allowOpen = quickPanelWasAllowed;
    quickPanelWasAllowed = null;
    #if FEATURE_HAXEUI
    for (root in disabledRoots) root.disabled = false;
    disabledRoots = [];
    #end
  }

  function refreshView():Void
  {
    for (i in 0...rows.length)
    {
      rows[i].color = i == selected ? 0xFFFFDD33 : 0xFFFFFFFF;
      rows[i].text = (i == selected ? '> ' : '') + OPTIONS[i][1] + (i == selected ? ' <' : '');
    }
  }

  function choose(index:Int):Void
  {
    var choice:String = OPTIONS[index][0];
    if (choice == 'cancel')
    {
      close();
      return;
    }
    reloading = true;
    for (i in 0...rows.length) rows[i].visible = i == 0;
    rows[0].text = 'Reloading...';
    rows[0].color = 0xFFFFFFFF;
    ModReloader.mode = choice;
    if (!funkin.util.plugins.ReloadAssetsDebugPlugin.requestReload())
    {
      ModReloader.mode = 'all';
      close();
    }
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (reloading) return;
    if (FlxG.keys.justPressed.UP || FlxG.keys.justPressed.W)
    {
      selected = (selected + rows.length - 1) % rows.length;
      refreshView();
    }
    else if (FlxG.keys.justPressed.DOWN || FlxG.keys.justPressed.S)
    {
      selected = (selected + 1) % rows.length;
      refreshView();
    }
    else if (FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.SPACE)
    {
      choose(selected);
      return;
    }
    else if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justPressed.BACK #end)
    {
      close();
      return;
    }

    if (TouchUtil.justPressed)
    {
      for (i in 0...rows.length)
      {
        if (TouchUtil.overlaps(rows[i], menuCamera))
        {
          choose(i);
          return;
        }
      }
    }
  }

  override public function close():Void
  {
    unlockInput();
    super.close();
  }

  override public function destroy():Void
  {
    unlockInput();
    if (menuCamera != null && FlxG.cameras.list.contains(menuCamera)) FlxG.cameras.remove(menuCamera);
    super.destroy();
  }
}
