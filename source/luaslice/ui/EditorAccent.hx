package luaslice.ui;

#if FEATURE_HAXEUI
import flixel.FlxG;
import flixel.FlxState;
import flixel.util.FlxColor;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuCheckBox;
import haxe.ui.themes.ThemeManager;

@:access(haxe.ui.core.Screen)
class EditorAccent
{
  public static final NAMES:Array<String> = ['Blue', 'Purple', 'Pink', 'Red', 'Orange', 'Yellow', 'Green', 'Teal'];

  static final HUES:Array<Float> = [215, 275, 320, 0, 28, 50, 135, 180];

  static final BASE:Array<Array<String>> = [
    ['accent-color', '#3c5177'],
    ['accent-color-darker', '#407dbf'],
    ['accent-color-lighter', '#323e52'],
    ['accent-gradient-start', '#334666'],
    ['accent-gradient-end', '#2f3746'],
    ['selection-background-color', '#415982'],
    ['selection-background-color-hover', '#323e52']
  ];

  static var initialized:Bool = false;
  static var applied:String = '';

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.signals.postStateSwitch.add(() -> setupState(FlxG.state));
    apply('Blue');
  }

  static function editorId(state:FlxState):String
  {
    return Type.getClassName(Type.getClass(state)).split('.').pop() ?? 'Editor';
  }

  static function readAll():Map<String, String>
  {
    var result:Map<String, String> = [];
    for (pair in funkin.Preferences.editorAccent.split(';'))
    {
      var parts:Array<String> = pair.split('=');
      if (parts.length == 2 && NAMES.contains(parts[1])) result.set(parts[0], parts[1]);
    }
    return result;
  }

  public static function colourFor(id:String):String
  {
    return readAll().get(id) ?? 'Blue';
  }

  static function save(id:String, name:String):Void
  {
    var all:Map<String, String> = readAll();
    all.set(id, name);
    funkin.Preferences.editorAccent = [for (key => value in all) '$key=$value'].join(';');
  }

  static function setupState(state:Null<FlxState>):Void
  {
    if (state == null) return;
    haxe.ui.Toolkit.callLater(() -> setupStateNow(state));
  }

  static function findMenuBar():Null<MenuBar>
  {
    for (root in haxe.ui.core.Screen.instance.rootComponents)
    {
      if (root == null) continue;
      if (Std.isOfType(root, MenuBar)) return cast root;
      var found:Null<MenuBar> = root.findComponent(null, MenuBar, true);
      if (found != null) return found;
    }
    return null;
  }

  static function setupStateNow(state:FlxState):Void
  {
    if (FlxG.state != state) return;
    var bar:Null<MenuBar> = findMenuBar();
    if (bar == null)
    {
      apply('Blue');
      return;
    }
    var id:String = editorId(state);
    apply(colourFor(id));
    if (bar.findComponent('editorColourMenu', Menu, true) == null) addMenu(bar, id);
  }

  static function addMenu(bar:MenuBar, id:String):Void
  {
    var menus:Array<Menu> = cast Reflect.field(@:privateAccess bar._compositeBuilder, '_menus') ?? [];
    if (menus.length == 0) return;
    var fileMenu:Menu = Lambda.find(menus, menu -> menu.text == 'File') ?? menus[0];
    var target:Null<Menu> = null;
    for (menu in [fileMenu].concat(menus))
    {
      var subMenus:Null<Map<haxe.ui.containers.menus.MenuItem, Menu>> = cast Reflect.field(@:privateAccess menu._compositeBuilder, '_subMenus');
      if (subMenus == null) continue;
      for (sub in subMenus) if (sub != null && sub.text == 'Preferences') target = sub;
      if (target != null) break;
    }
    if (target == null) target = Lambda.find(menus, menu -> menu.text == 'Preferences');
    if (target == null)
    {
      target = new Menu();
      target.text = 'Preferences';
      fileMenu.addComponent(target);
    }

    var colourMenu:Menu = new Menu();
    colourMenu.text = 'Editor Colour';
    colourMenu.id = 'editorColourMenu';
    var items:Array<MenuCheckBox> = [];
    for (name in NAMES)
    {
      var item:MenuCheckBox = new MenuCheckBox();
      item.text = name;
      item.selected = name == colourFor(id);
      item.onClick = _ ->
      {
        for (other in items) other.selected = other == item;
        save(id, name);
        apply(name);
      };
      items.push(item);
      colourMenu.addComponent(item);
    }
    target.addComponent(colourMenu);
  }

  public static function apply(name:String):Void
  {
    if (name == applied) return;
    applied = name;
    var index:Int = NAMES.indexOf(name);
    if (index < 0) index = 0;
    var shift:Float = HUES[index] - HUES[0];
    for (entry in BASE)
    {
      var color:FlxColor = FlxColor.fromString(entry[1]) ?? FlxColor.BLUE;
      if (shift != 0) color.hue = (color.hue + shift + 360) % 360;
      ThemeManager.instance.setThemeVar('funkin-dark', entry[0], '#' + color.toHexString(false, false));
    }
    if (haxe.ui.Toolkit.theme != 'funkin-dark') return;
    ThemeManager.instance.applyTheme('funkin-dark');
    haxe.ui.core.Screen.instance.onThemeChanged();
    haxe.ui.core.Screen.instance.invalidateAll();
  }
}
#end
