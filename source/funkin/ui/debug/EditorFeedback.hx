package funkin.ui.debug;

#if FEATURE_HAXEUI
import flixel.FlxG;
import funkin.audio.FunkinSound;
import haxe.ui.animation.AnimationBuilder;
import haxe.ui.core.Screen;
import haxe.ui.notifications.Notification;
import haxe.ui.notifications.NotificationManager;
import haxe.ui.notifications.NotificationType;

class EditorFeedback
{
  static final BAD_WORDS:Array<String> = [
    'fail', 'error', 'cannot', "can't", 'could not', 'invalid', 'not supported', 'not in', 'cancelled', 'missing', 'no such', 'no registered'
  ];
  static final GOOD_WORDS:Array<String> = ['saved', 'exported'];

  static var lastText:String = '';
  static var lastTime:Float = 0;
  static var hudCam:Null<flixel.FlxCamera> = null;

  public static function setup(?cam:flixel.FlxCamera):Void
  {
    hudCam = cam;
    @:privateAccess NotificationManager.GUTTER_SIZE = 10;
    NotificationManager.instance.animationFn = animateFromBottom;
  }

  public static function teardown():Void
  {
    NotificationManager.instance.clearNotifications();
  }

  public static function notify(text:String):Void
  {
    if (text == null || text == '') return;
    var lower = text.toLowerCase();
    var type = NotificationType.Info;
    for (w in GOOD_WORDS) if (lower.indexOf(w) >= 0) type = NotificationType.Success;
    for (w in BAD_WORDS) if (lower.indexOf(w) >= 0) type = NotificationType.Error;
    if (type == NotificationType.Info) return;
    var now = haxe.Timer.stamp();
    if (text == lastText && now - lastTime < 2) return;
    lastText = text;
    lastTime = now;
    var notif = NotificationManager.instance.addNotification({
      title: text.split('\n')[0],
      body: text.indexOf('\n') >= 0 ? text.substr(text.indexOf('\n') + 1) : '',
      type: type,
      expiryMs: Constants.NOTIFICATION_DISMISS_TIME
    });
    if (hudCam != null) notif.cameras = [hudCam];
  }

  public static function clickSounds():Void
  {
    if (FlxG.mouse.justPressed || FlxG.mouse.justPressedRight) FunkinSound.playOnce(funkin.Paths.sound('ui/editors/chart-editor/charting-sounds/click-down'));
    if (FlxG.mouse.justReleased || FlxG.mouse.justReleasedRight) FunkinSound.playOnce(funkin.Paths.sound('ui/editors/chart-editor/charting-sounds/click-up'));
  }

  public static function playSound(name:String):Void
  {
    FunkinSound.playOnce(funkin.Paths.sound('ui/editors/chart-editor/charting-sounds/' + name));
  }

  static function animateFromBottom(notifications:Array<Notification>):Array<AnimationBuilder>
  {
    var builders = [];
    var baselineY = Screen.instance.height - 35;
    for (notification in notifications)
    {
      var builder = new AnimationBuilder(notification);
      builder.setPosition(0, 'top', Std.int(notification.top), true);
      builder.setPosition(100, 'top', Std.int(baselineY - notification.height), true);
      if (notification.opacity == 0)
      {
        builder.setPosition(0, 'opacity', 0, true);
        builder.setPosition(100, 'opacity', 1, true);
      }
      builders.push(builder);
      baselineY -= (notification.height + @:privateAccess NotificationManager.SPACING);
    }
    return builders;
  }
}
#end
