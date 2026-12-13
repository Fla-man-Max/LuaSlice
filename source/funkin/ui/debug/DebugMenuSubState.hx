package funkin.ui.debug;

import flixel.math.FlxPoint;
import flixel.FlxObject;
import flixel.FlxSprite;
import funkin.ui.MusicBeatSubState;
import funkin.ui.FullScreenScaleMode;
import funkin.ui.mainmenu.MainMenuState;
import funkin.audio.FunkinSound;
import funkin.ui.TextMenuList;
import funkin.ui.debug.charting.ChartEditorState;
import funkin.util.logging.CrashHandler;
import flixel.addons.transition.FlxTransitionableState;
import funkin.util.FileUtil;
import funkin.ui.transition.Transition;

class DebugMenuSubState extends MusicBeatSubState
{
  var items:TextMenuList;
  final exitCallback:Null<Void->Void>;

  /**
   * Camera focus point
   */
  var camFocusPoint:FlxObject;

  public function new(?exitCallback:Void->Void)
  {
    super();
    this.exitCallback = exitCallback;
  }

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    return funkin.ui.mainmenu.MainMenuState.queryAssets(type);
  }

  override function create():Void
  {
    transIn = null;
    transOut = null;
    FlxTransitionableState.skipNextTransIn = true;
    super.create();

    bgColor = 0x00000000;

    // Create an object for the camera to track.
    camFocusPoint = new FlxObject(0, 0);
    add(camFocusPoint);

    // Follow the camera focus as we scroll.
    FlxG.camera.follow(camFocusPoint, null, 0.06);

    // Create the green background.
    var menuBG = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat'));
    menuBG.color = 0xFF4CAF50;
    menuBG.setGraphicSize(Std.int(menuBG.width * 1.1 * FullScreenScaleMode.wideScale.x));
    menuBG.updateHitbox();
    menuBG.screenCenter();
    menuBG.scrollFactor.set(0, 0);
    add(menuBG);

    // Create the list for menu items.
    items = new TextMenuList();
    // Move the camera when the menu is scrolled.
    items.onChange.add(onMenuChange);
    add(items);

    FlxTransitionableState.skipNextTransIn = true;

    // Create each menu item.
    // Call onMenuChange when the first item is created to move the camera .
    #if FEATURE_CHART_EDITOR
    createItem("CHART EDITOR", openChartEditor);
    #end
    #if (FEATURE_HAXEUI && (windows || android))
    createItem("DIALOGUE EDITOR", openDialogueEditor);
    createItem("SHADER EDITOR", openShaderEditor);
    createItem("CHAR SELECT EDITOR", openCharSelectEditor);
    createItem("HUD EDITOR", openHudEditor);
    #end
    #if FEATURE_CAMERA_EDITOR
    createItem("CAMERA EDITOR", openCameraEditor);
    #end
    #if (FEATURE_HAXEUI && desktop)
    createItem("MODCHART EDITOR (WIP)", openModchartEditor);
    #end
    #if FEATURE_POLYMOD_MODS
    createItem("MOD MENU", openModMenu);
    #end
    #if FEATURE_ANIMATION_EDITOR
    createItem("ANIMATION EDITOR", openAnimationEditor);
    #end
    #if FEATURE_STAGE_EDITOR
    createItem("STAGE EDITOR", openStageEditor);
    #end
    #if FEATURE_RESULTS_DEBUG
    createItem("RESULTS SCREEN DEBUG", openTestResultsScreen);
    #end
    if (luaslice.debug.ModDebugSession.current == null)
    {
      createItem("RELOAD GAME", reloadGame);
    }
    #if (sys && !mobile)
    createItem("OPEN CRASH LOG FOLDER", openLogFolder);
    #end
    onMenuChange(items.members[0]);
    FlxG.camera.focusOn(new FlxPoint(camFocusPoint.x, camFocusPoint.y + 500));

    #if (android && FEATURE_TOUCH_CONTROLS)
    final back = new funkin.touch.ui.FunkinBackButton(FlxG.width - 230, FlxG.height - 200, exitDebugMenu, 0.8);
    back.scrollFactor.set(0, 0);
    add(back);
    #end

    #if FEATURE_HAXEUI
    // Remove the "user" stylesheet to prevent components using incorrect style data when entering an editor.
    haxe.ui.Toolkit.styleSheet.clear("user");
    #end
  }

  function onMenuChange(selected:TextMenuItem)
  {
    camFocusPoint.setPosition(selected.x + selected.width / 2, selected.y + selected.height / 2);
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (controls.BACK_P)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'));
      exitDebugMenu();
    }
  }

  function createItem(name:String, callback:Void->Void, fireInstantly = false):TextMenuItem
  {
    var item = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    item.screenCenter(X);
    return item;
  }

  #if FEATURE_CHART_EDITOR
  function openChartEditor():Void
  {
    var chartEditorParams = {};

    Transition.switchState(() -> new ChartEditorState(chartEditorParams), {
      transition: Throbber,
      assetQuery: ChartEditorState.queryAssets.bind(_, chartEditorParams)
    });
  }
  #end

  function openCharSelect():Void
  {
    Transition.switchState(() -> new funkin.ui.charSelect.CharacterSelectState(), {
      transition: Throbber,
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS
    });
  }

  #if (FEATURE_HAXEUI && desktop)
  function openModchartEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.modchart.ModchartEditorState(), {
      transition: None,
      assetQuery: Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }
  #end

  #if (FEATURE_HAXEUI && (windows || android))
  function openShaderEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.shader.ShaderEditorState(), {
      transition: None,
      assetQuery: Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }

  function openHudEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.hud.HudEditorState(), {
      transition: None,
      assetQuery: Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }

  function openCharSelectEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.charselect.CharSelectEditorState(), {
      transition: None,
      assetQuery: Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }

  function openDialogueEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.dialogue.DialogueEditorState(), {
      transition: None,
      assetQuery: Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }

  #end

  #if FEATURE_ANIMATION_EDITOR
  function openAnimationEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.anim.DebugBoundingState(), {
      transition: Throbber,
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS
    });
  }
  #end

  #if FEATURE_STAGE_EDITOR
  function openStageEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.stageeditor.StageEditorState(), {
      transition: Throbber,
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS
    });
  }
  #end

  #if FEATURE_POLYMOD_MODS
  function openModMenu():Void
  {
    Transition.switchState(() -> new funkin.ui.modmenu.ModMenuState(), {
      assetQuery: funkin.ui.modmenu.ModMenuState.queryAssets,
      transition: Throbber
    });
  }
  #end

  #if FEATURE_CAMERA_EDITOR
  function openCameraEditor():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.cameraeditor.CameraEditorState(), {
      transition: None,
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS
    });
  }
  #end

  #if FEATURE_RESULTS_DEBUG
  function openTestResultsScreen():Void
  {
    Transition.switchState(() -> new funkin.ui.debug.results.ResultsDebugSubState(), {
      transition: None,
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS
    });
  }
  #end

  function reloadGame():Void
  {
    funkin.ui.transition.preload.hotreload.HotReloadMenu.open();
  }

  #if (sys && !mobile)
  function openLogFolder()
  {
    FileUtil.openFolder(CrashHandler.LOG_FOLDER);
  }
  #end

  function exitDebugMenu()
  {
    if (exitCallback != null)
    {
      exitCallback();
    }
    else
    {
      this.close();
    }
  }
}
