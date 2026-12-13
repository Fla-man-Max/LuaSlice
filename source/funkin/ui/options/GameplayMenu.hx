package funkin.ui.options;

import funkin.Preferences;
#if (FEATURE_TOUCH_CONTROLS && !android)
import funkin.touch.input.ControlsHandler;
import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;
#end

class GameplayMenu extends PreferencesMenu
{
  override function createPrefItems():Void
  {
    #if mobile
    final scrollKeys:Array<String> = ['Upscroll', 'Downscroll'];
    final scrollCurrent:String = Preferences.downscroll ? 'Downscroll' : 'Upscroll';
    #else
    final scrollKeys:Array<String> = ['Upscroll', 'Downscroll', 'Middlescroll'];
    final scrollCurrent:String = Preferences.middleScroll ? 'Middlescroll' : (Preferences.downscroll ? 'Downscroll' : 'Upscroll');
    #end
    createPrefItemEnum('Scroll',
      'Upscroll: notes move up toward the strumline at the top.\nDownscroll: notes move down toward the strumline at the bottom.\nMiddlescroll: your notes are centered and the opponent notes are faded to the sides.',
      [for (key in scrollKeys) key => key], function(key:String, value:String):Void
      {
        Preferences.downscroll = value == 'Downscroll';
        #if !mobile
        Preferences.middleScroll = value == 'Middlescroll';
        #end
      }, scrollCurrent, scrollKeys);

    createPrefItemEnum('Ghost Tapping',
      'Off: pressing a key with no note near costs health and score.\nSmart: free presses in the gaps between sections.\nOn: pressing a key with no note never costs anything.',
      ['Off' => 'Off', 'Smart' => 'Smart', 'On' => 'On'], function(key:String, value:String):Void
      {
        Preferences.ghostTapping = value;
      }, Preferences.ghostTapping, ['Off', 'Smart', 'On']);

    #if FEATURE_NAUGHTYNESS
    createPrefItemCheckbox('Naughtyness', 'When enabled, raunchy content (such as swearing, etc.) is displayed.', function(value:Bool):Void
    {
      Preferences.naughtyness = value;
    }, Preferences.naughtyness);
    #end

    #if FEATURE_TOUCH_CONTROLS
    createPrefItemCheckbox('Pause Button', 'When disabled, swipe down from the top-right corner to pause.', function(value:Bool):Void
    {
      Preferences.pauseButton = value;
    }, Preferences.pauseButton);
    #end
  }
}
