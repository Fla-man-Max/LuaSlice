package funkin.ui.options;

import funkin.Preferences;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
import lime.ui.WindowVSyncMode;
import funkin.util.WindowUtil;
import funkin.util.WindowUtil.NVIDIAReflex;

class PerformanceMenu extends PreferencesMenu
{
  override function createPrefItems():Void
  {
    createPrefItemCheckbox('Shaders', 'Enable song shaders on stages, characters, and cameras.', function(value:Bool):Void
    {
      Preferences.songShaders = value;
    }, Preferences.songShaders);

    createPrefItemEnum('Low Quality', 'None keeps all visuals. Minimal removes heavier effects. Max also disables gameplay shaders.',
      ['None' => 'None', 'Minimal' => 'Minimal', 'Max' => 'Max'], function(key:String, value:String):Void
      {
        Preferences.lowQualityMode = value;
      }, Preferences.lowQualityMode);

    createPrefItemCheckbox('Loading Screens', 'When disabled, songs open without displaying the loading screen.', function(value:Bool):Void
    {
      Preferences.loadingScreens = value;
    }, Preferences.loadingScreens);

    createPrefItemCheckbox('Memory Cleanup', 'When enabled, the game hands unused memory back after each screen change. Turn it off if you notice stutters.', function(value:Bool):Void
    {
      Preferences.memoryCleanup = value;
    }, Preferences.memoryCleanup);

    #if !(mobile || web)
    createSection('Framerate', 'VSync and framerate settings.');
    createPrefItemEnum('VSync', "When enabled, the game attempts to match the framerate with your monitor's refresh rate.",
      ['Off' => WindowVSyncMode.OFF, 'On' => WindowVSyncMode.ON, 'Adaptive' => WindowVSyncMode.ADAPTIVE], function(key:String, value:WindowVSyncMode):Void
      {
        Preferences.vsyncMode = value;
      }, switch (Preferences.vsyncMode)
      {
        case WindowVSyncMode.OFF: 'Off';
        case WindowVSyncMode.ON: 'On';
        case WindowVSyncMode.ADAPTIVE: 'Adaptive';
      });
    #end
    #if lime_bgfx
    if (WindowUtil.supportsReflex())
    {
      createPrefItemEnum(
        'Low Latency',
        'Toggles NVIDIA Reflex Low Latency to sync the CPU and GPU in order of reducing input latency.\nBoost also keeps GPU clocks high under light loads.',
        [
          "Disabled" => NVIDIAReflex.OFF,
          "Enabled" => NVIDIAReflex.ON,
          "Boost" => NVIDIAReflex.BOOST,
        ],
        function(key:String, value:NVIDIAReflex):Void
        {
          Preferences.nvReflex = value;
        },
        switch (Preferences.nvReflex)
        {
          case NVIDIAReflex.ON:
            "Enabled";
          case NVIDIAReflex.BOOST:
            "Boost";
          default:
            "Disabled";
        }
      );
    }
    #end
    #if lime_bgfx
    if (Preferences.getAvailableRenderers().length > 2)
    {
      createPrefItemEnum(
        'Renderer',
        'Which render backend the game should run on. Requires a restart.\nCurrently running ${Preferences.getRendererName(lime.graphics.bgfx.BGFX.getRendererType())}',
        [for (name in Preferences.getAvailableRendererNames()) name => name],
        function(key:String, value:String):Void
        {
          Preferences.renderer = value;
        },
        Preferences.renderer
      );
    }
    #end
    #if mobile
    createPrefItemEnum('Resolution', 'Lower resolutions save performance and battery, Native gives the best visuals.', [
      "Performance" => Preferences.RENDER_SCALE_PERFORMANCE,
      "Balanced" => Preferences.RENDER_SCALE_BALANCED,
      "Quality" => Preferences.RENDER_SCALE_QUALITY,
      "Native" => Preferences.RENDER_SCALE_NATIVE,
    ], function(key:String, value:Int):Void
    {
      Preferences.renderScale = value;
    }, switch (Preferences.renderScale)
      {
        case Preferences.RENDER_SCALE_PERFORMANCE:
          "Performance";
        case Preferences.RENDER_SCALE_BALANCED:
          "Balanced";
        case Preferences.RENDER_SCALE_QUALITY:
          "Quality";
        default:
          "Native";
      });
    #end

    #if (android || (!mobile && !web))
    #if android
    if (Preferences.supportsUnlockedFramerate())
    {
    #end
    createPrefItemCheckbox(#if android 'Unlimited FPS' #else 'Unlocked Framerate' #end,
      #if android 'Removes the software framerate limit. Your display may still limit the result.' #else 'When enabled, the framerate is unlocked.\nThis setting is mutually exclusive with FPS.' #end,
      function(value:Bool):Void
      {
        Preferences.unlockedFramerate = value;
      }, Preferences.unlockedFramerate);
    #if android
    }
    #end
    #end

    #if !(mobile || web)
    createPrefItemNumber('FPS', 'The maximum framerate that the game targets.\nThis setting is mutually exclusive with Unlocked Framerate.',
      function(value:Float):Void
      {
        Preferences.framerate = Std.int(value);
      }, null, Preferences.framerate, 30, 500, 5, 0);
    #end
    endSection();

    #if FEATURE_DEBUG_DISPLAY
    createSection('Debug Display', 'FPS counter and debug stats.');
    createPrefItemEnum('Debug Display', 'When enabled, FPS and other debug stats are displayed.',
      ['Advanced' => DebugDisplayMode.Advanced, 'Simple' => DebugDisplayMode.Simple, 'Off' => DebugDisplayMode.Off],
      (key:String, value:DebugDisplayMode) -> Preferences.debugDisplay = value, Preferences.debugDisplay);
    createPrefItemPercentage('Debug Display BG', "Adjust the debug display's background opacity.", function(value:Int):Void
    {
      Preferences.debugDisplayBGOpacity = value;
    }, Preferences.debugDisplayBGOpacity);
    #end
  }
}
