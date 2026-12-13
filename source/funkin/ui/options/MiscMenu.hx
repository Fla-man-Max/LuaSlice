package funkin.ui.options;

import funkin.Preferences;
import funkin.util.HapticUtil.HapticsMode;

class MiscMenu extends PreferencesMenu
{
  override function createPrefItems():Void
  {
    #if !mobile
    createPrefItemCheckbox('Pause on Unfocus', 'When enabled, the game automatically pauses when losing focus.', function(value:Bool):Void
    {
      Preferences.autoPause = value;
    }, Preferences.autoPause);
    createPrefItemCheckbox('Launch in Fullscreen', 'When enabled, the game automatically starts up in fullscreen mode.', function(value:Bool):Void
    {
      Preferences.autoFullscreen = value;
    }, Preferences.autoFullscreen);
    #end

    #if FEATURE_DISCORD_RPC
    createPrefItemCheckbox('Discord RPC', 'Toggles Discord RPC.', function(value:Bool):Void
    {
      Preferences.enabledDiscordRPC = value;
    }, Preferences.enabledDiscordRPC);
    #end

    createPrefItemEnum('Hot Reload', 'What F5 reloads. Ask shows a menu so you can pick each time. Shift+F5 always shows the menu.', [
      'Everything' => 'all',
      'Ask Every Time' => 'ask',
      'Everything Without Mods' => 'nomods',
      'Songs And Charts' => 'songs',
      'Characters' => 'characters',
      'Stages' => 'stages',
      'Note Styles And HUDs' => 'notestyles'
    ], function(key:String, value:String):Void
    {
      Preferences.hotReloadMode = value;
    }, switch (Preferences.hotReloadMode)
    {
      case 'ask': 'Ask Every Time';
      case 'nomods': 'Everything Without Mods';
      case 'songs': 'Songs And Charts';
      case 'characters': 'Characters';
      case 'stages': 'Stages';
      case 'notestyles': 'Note Styles And HUDs';
      default: 'Everything';
    });

    #if FEATURE_HAPTICS
    createSection('Haptics', 'Vibration settings.');
    createPrefItemEnum('Haptics', 'When enabled, the game plays haptic feedback effects.', [
      "All" => HapticsMode.ALL,
      "Notes Only" => HapticsMode.NOTES_ONLY,
      "None" => HapticsMode.NONE,
    ], function(key:String, value:HapticsMode):Void
    {
      Preferences.hapticsMode = value;
    }, switch (Preferences.hapticsMode)
      {
        case HapticsMode.NOTES_ONLY:
          "Notes Only";
        case HapticsMode.NONE:
          "None";
        default:
          "All";
      });
    createPrefItemNumber('Haptics Intensity', 'Intensity multiplier for all haptic feedback effects.', function(value:Float)
    {
      Preferences.hapticsIntensityMultiplier = value;
    }, null, Preferences.hapticsIntensityMultiplier, 0.1, 5, 0.1, 1);
    #end

    #if FEATURE_SCREENSHOTS
    createSection('Screenshots', 'Screenshot settings.');
    createPrefItemCheckbox('Hide Mouse', 'When enabled, the mouse is hidden while taking a screenshot.', function(value:Bool):Void
    {
      Preferences.shouldHideMouse = value;
    }, Preferences.shouldHideMouse);
    createPrefItemCheckbox('Fancy Preview', 'When enabled, a preview is shown after taking a screenshot.', function(value:Bool):Void
    {
      Preferences.fancyPreview = value;
    }, Preferences.fancyPreview);
    createPrefItemCheckbox('Preview on Save', 'When enabled, the preview is only shown after a screenshot is saved.', function(value:Bool):Void
    {
      Preferences.previewOnSave = value;
    }, Preferences.previewOnSave);
    #end
  }
}
