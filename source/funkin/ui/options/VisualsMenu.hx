package funkin.ui.options;

import funkin.Preferences;

class VisualsMenu extends PreferencesMenu
{
  override function createPrefItems():Void
  {
    createPrefItemCheckbox('Camera Zooms', 'When enabled, the camera bounces during songs.', function(value:Bool):Void
    {
      Preferences.zoomCamera = value;
    }, Preferences.zoomCamera);

    createPrefItemCheckbox('Motion Blur', 'If enabled, scrolling notes have motion blur.\nWARNING: This can cause eye strain or motion sickness.',
      function(value:Bool):Void
      {
        Preferences.motionBlur = value;
      }, Preferences.motionBlur);

    createPrefItemCheckbox('Flashing Lights', 'When disabled, flashing effects are dampened. Useful for people with photosensitive epilepsy.',
      function(value:Bool):Void
      {
        Preferences.flashingLights = value;
      }, Preferences.flashingLights);

    createPrefItemCheckbox('Subtitles', 'When enabled, subtitles appear during some songs and cutscenes.', function(value:Bool):Void
    {
      Preferences.subtitles = value;
    }, Preferences.subtitles);

    #if android
    createPrefItemCheckbox('Touch Cursor', 'Show an indicator where you touch the screen.', function(value:Bool):Void
    {
      Preferences.touchCursor = value;
    }, Preferences.touchCursor);
    #end

    createSection('Notes', 'How notes and the strumline look.');
    createPrefItemPercentage('Strumline Background', 'Show a semi-transparent background behind the strumline.', function(value:Int):Void
    {
      Preferences.strumlineBackgroundOpacity = value;
    }, Preferences.strumlineBackgroundOpacity);

    createPrefItemCheckbox('Note Splashes', 'When disabled, no splash appears when you hit a note.', function(value:Bool):Void
    {
      Preferences.noteSplashes = value;
    }, Preferences.noteSplashes);

    createPrefItemCheckbox('Hold Covers', 'When disabled, hold notes show no cover while you hold them.', function(value:Bool):Void
    {
      Preferences.holdCovers = value;
    }, Preferences.holdCovers);
  }
}
