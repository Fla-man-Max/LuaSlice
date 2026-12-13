package funkin.ui.quickpanel;

#if FEATURE_DEBUG_MENU
import funkin.ui.quickpanel.QuickPanelTypes.QuickPanelButtonData;
import funkin.ui.transition.Transition;

class QuickPanelEditors
{
  public static final EDITORS_PAGE:String = 'editors';
  public static final MAIN_PAGE:String = QuickPanelState.DEFAULT_PANEL_ID;

  static var returnPage:String = QuickPanelState.DEFAULT_PANEL_ID;

  public static function openPage(pageId:String):Void
  {
    var panel:Null<QuickPanelState> = QuickPanelState.instance;
    if (panel != null) panel.switchPage(pageId);
    else
      funkin.util.plugins.SidePanelPlugin.requestPanel(pageId);
  }

  public static function mainButton():QuickPanelButtonData
  {
    return {
      text: 'Editors',
      callback: () ->
      {
        returnPage = QuickPanelState.instance?.panelId ?? MAIN_PAGE;
        openPage(EDITORS_PAGE);
      },
      callbackSelect: null,
      callbackUnselect: null,
      icon: 'blank',
      description: 'Open the editors and developer tools.',
      disabled: false,
      transitioning: false
    };
  }

  static function allEditors():Array<QuickPanelButtonData>
  {
    var list:Array<QuickPanelButtonData> = [];

    #if FEATURE_CHART_EDITOR
    list.push(editor('Chart Editor', 'Create and edit song charts.', () ->
    {
      var chartEditorParams = {};
      Transition.switchState(() -> new funkin.ui.debug.charting.ChartEditorState(chartEditorParams), {
        transition: Throbber,
        assetQuery: funkin.ui.debug.charting.ChartEditorState.queryAssets.bind(_, chartEditorParams)
      });
    }));
    #end

    #if FEATURE_CAMERA_EDITOR
    list.push(editor('Camera Editor', 'Edit camera events for a chart.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.cameraeditor.CameraEditorState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS
      });
    }));
    #end

    #if FEATURE_ASSET_EDITOR
    list.push(editor('Asset Editor', 'Build stages and edit characters.', () ->
    {
      QuickPanelState.stopMusic();
      Transition.switchState(() -> new funkin.ui.debug.asseteditor.AssetEditorState(), {
        transition: TransitionType.None,
        assetQuery: Transition.NO_ASSETS
      });
    }));
    #end

    #if (FEATURE_HAXEUI && desktop)
    list.push(editor('Modchart Editor (WIP)','Animate the arrows and notes of a song.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.modchart.ModchartEditorState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS,
        shouldPurgeCache: false
      });
    }));
    #end

    #if (FEATURE_HAXEUI && (windows || android))
    list.push(editor('Dialogue Editor', 'Create and edit conversations.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.dialogue.DialogueEditorState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS,
        shouldPurgeCache: false
      });
    }));
    list.push(editor('Char Select Editor', 'Move the Character Select characters and save their offsets.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.charselect.CharSelectEditorState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS,
        shouldPurgeCache: false
      });
    }));
    list.push(editor('HUD Editor', 'Move and style the health bar, icons, arrows, score and ratings.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.hud.HudEditorState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS,
        shouldPurgeCache: false
      });
    }));
    list.push(editor('Shader Editor', 'Write, preview and export GLSL shaders.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.shader.ShaderEditorState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS,
        shouldPurgeCache: false
      });
    }));
    #end

    #if FEATURE_RESULTS_DEBUG
    list.push(editor('Results Screen Debug', 'Preview the results screen.', () ->
    {
      Transition.switchState(() -> new funkin.ui.debug.results.ResultsDebugSubState(), {
        transition: None,
        assetQuery: Transition.NO_ASSETS
      });
    }));
    #end

    #if mobile
    list.push(editor('Reload Game', 'Reload assets and mods without restarting.', () ->
    {
      funkin.ui.transition.preload.hotreload.HotReloadMenu.open();
    }));
    #end
    return list;
  }

public static function isEditorsPage(page:String):Bool { return StringTools.startsWith(page, EDITORS_PAGE); }  static function pageId(index:Int):String { return index == 0 ? EDITORS_PAGE : EDITORS_PAGE + (index + 1); }  public static function buttons(page:String):Array<QuickPanelButtonData> { var items = allEditors(); var index = page == EDITORS_PAGE ? 0 : (Std.parseInt(page.substr(EDITORS_PAGE.length)) ?? 2) - 1; var result = items.slice(index * 4, index * 4 + 4); if (items.length > (index + 1) * 4) result.push(nav('More', 'Show more editors and tools.', pageId(index + 1))); result.push(nav('Back', 'Go back.', index == 0 ? returnPage : pageId(index - 1))); return result; }

  static function nav(text:String, description:String, pageId:String):QuickPanelButtonData
  {
    return {
      text: text,
      callback: () -> openPage(pageId),
      callbackSelect: null,
      callbackUnselect: null,
      icon: 'blank',
      description: description,
      disabled: false,
      transitioning: false
    };
  }

  static function editorIcon(text:String):String
  {
    var id = text == 'Reload Game' ? 'gameReload' : camelCase(StringTools.replace(text, ' (WIP)', ''));
    return funkin.assets.Paths.image('ui/quick-panel/icons/' + id, false).exists() ? id : 'blank';
  }

  static function camelCase(text:String):String
  {
    var words = text.split(' ');
    var result = words[0].toLowerCase();
    for (i in 1...words.length) result += words[i].charAt(0).toUpperCase() + words[i].substr(1);
    return result;
  }

  static function editor(text:String, description:String, callback:Void->Void):QuickPanelButtonData
  {
    return {
      text: text,
      callback: callback,
      callbackSelect: null,
      callbackUnselect: null,
      icon: editorIcon(text),
      description: description,
      disabled: false,
      transitioning: true
    };
  }
}
#end
