package funkin.ui.debug.modchart;

#if (FEATURE_HAXEUI && desktop)
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.graphics.FunkinCamera;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.ScrollVelocityTimeline;
import funkin.play.notes.Strumline;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.play.song.Song.SongDifficulty;
import funkin.ui.FullScreenScaleMode;
import luaslice.modchart.ModchartData;
import luaslice.modchart.ModchartPlayfield;
import luaslice.modchart.ModchartTimeline;

/**
 * The game's own strumlines, in a smaller camera, playing themselves.
 *
 * The camera shows a screen of the same size as the game's, so a modchart looks here as it does in
 * a song.
 */
class ModchartEditorPreview extends FlxGroup
{
  /**
   * Distinguishes the preview's presses from real keys.
   */
  static final BOT_KEY:Int = -1;

  public final previewCamera:FunkinCamera;

  var player:Null<Strumline> = null;
  var opponent:Null<Strumline> = null;
  var scrollSpeed:Float = 1;
  var timeline:ModchartTimeline = new ModchartTimeline([], _ -> null);

  public var showModchart(default, set):Bool = true;

  function set_showModchart(value:Bool):Bool
  {
    showModchart = value;
    applyModchart();
    return value;
  }

  /**
   * @param centerX Where the middle of the game's screen goes in the editor.
   * @param centerY Where the middle of the game's screen goes in the editor.
   * @param scale Its size compared to the game.
   */
  public function new(centerX:Float, centerY:Float, scale:Float)
  {
    super();

    // A camera of the game's size, zoomed out about its middle. It also shows a margin around the
    // game's screen, where notes can be seen coming in. The editor's panels are drawn over the rest.
    previewCamera = new FunkinCamera('modchartEditorPreview', Std.int(centerX - FlxG.width / 2), Std.int(centerY - FlxG.height / 2), FlxG.width,
      FlxG.height);
    previewCamera.zoom = scale;
    previewCamera.bgColor = 0xFF0C0C10;

    // What the player sees, with its middle marked: that is where depth converges.
    addShape(0, 0, FlxG.width, FlxG.height, 0xFF1B1B28);
    addShape(FlxG.width / 2 - 1, 0, 2, FlxG.height, 0x14FFFFFF);
    addShape(0, FlxG.height / 2 - 1, FlxG.width, 2, 0x14FFFFFF);
  }

  function addShape(left:Float, top:Float, width:Int, height:Int, color:FlxColor):Void
  {
    var shape:FlxSprite = new FlxSprite(left, top).makeGraphic(width, height, color);
    shape.cameras = [previewCamera];
    add(shape);
  }

  /**
   * Shows the notes of a difficulty. The conductor must already follow its time changes.
   */
  public function load(chart:SongDifficulty):Void
  {
    unload();

    var style:Null<NoteStyle> = NoteStyleRegistry.instance.fetchEntry(chart.noteStyle);
    if (style == null) style = NoteStyleRegistry.instance.fetchDefault();

    scrollSpeed = chart.scrollSpeed;
    var cutout:Float = FullScreenScaleMode.gameCutoutSize.x / 2.5;
    // As in `PlayState`. The opponent's keys are never held, so only the player's side presses them.
    player = createStrumline(style, true, FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET + cutout / 2);
    opponent = createStrumline(style, false, Constants.STRUMLINE_X_OFFSET + cutout);

    // Chart sides 0 and 1 are the player and the opponent.
    player.applyNoteData(chart.notes.filter(note -> note.getStrumlineIndex() == 0));
    opponent.applyNoteData(chart.notes.filter(note -> note.getStrumlineIndex() == 1));
    player.velocityLanes = funkin.play.notes.ScrollVelocityLane.build(chart.events, 'player');
    opponent.velocityLanes = funkin.play.notes.ScrollVelocityLane.build(chart.events, 'opponent');

    applyModchart();
  }

  public function setTimeline(value:ModchartTimeline):Void
  {
    timeline = value;
    applyModchart();
  }

  /**
   * Rebuilds what is on screen after the song position jumps.
   */
  public function seek():Void
  {
    for (strumline in [player, opponent])
    {
      if (strumline == null) continue;
      strumline.clean();
      // `clean` resets the speed to the one of the song being played, and there is none here.
      strumline.scrollSpeed = scrollSpeed;
      strumline.nextNoteIndex = 0;
    }
  }

  /**
   * Call before the strumlines update: holds the keys of the player's holds that are still going.
   */
  public function pressHeldKeys():Void
  {
    if (player == null) return;

    var time:Float = player.conductorInUse.songPosition;
    for (direction in 0...Strumline.KEY_COUNT)
      player.releaseKey(cast direction, BOT_KEY);

    for (hold in player.holdNotes.members)
    {
      if (hold == null || !hold.alive || !hold.hitNote || hold.missedNote) continue;
      if (time < hold.strumTime + hold.fullSustainLength && !player.isKeyHeld(hold.noteDirection)) player.pressKey(hold.noteDirection, BOT_KEY);
    }
  }

  /**
   * Call after the strumlines update: hits every note that has arrived.
   *
   * @param playing Whether to show the splash of each hit.
   */
  public function hitArrivedNotes(playing:Bool):Void
  {
    for (strumline in [player, opponent])
    {
      if (strumline == null) continue;

      var time:Float = strumline.conductorInUse.songPosition;
      for (note in strumline.notes.members)
      {
        if (note == null || !note.alive || note.hasBeenHit || note.strumTime > time) continue;

        var direction:NoteDirection = note.direction;
        var hold = note.holdNoteSprite;
        strumline.hitNote(note);
        if (hold != null)
        {
          strumline.playNoteHoldCover(hold);
          if (strumline == player) strumline.pressKey(direction, BOT_KEY);
        }
        else if (playing && strumline == player) strumline.playNoteSplash(direction);
      }
    }
  }

  function createStrumline(style:NoteStyle, isPlayer:Bool, left:Float):Strumline
  {
    var strumline:Strumline = new Strumline(style, isPlayer, scrollSpeed);
    strumline.x = left;
    strumline.y = strumline.isDownscroll ? FlxG.height - strumline.height - Constants.STRUMLINE_Y_OFFSET
      - style.getStrumlineOffsets()[1] : Constants.STRUMLINE_Y_OFFSET;
    strumline.cameras = [previewCamera];
    add(strumline);
    return strumline;
  }

  function applyModchart():Void
  {
    if (player != null) player.modchart = showModchart ? new ModchartPlayfield(timeline, ModchartData.PLAYER) : null;
    if (opponent != null) opponent.modchart = showModchart ? new ModchartPlayfield(timeline, ModchartData.OPPONENT) : null;
  }

  function unload():Void
  {
    for (strumline in [player, opponent])
    {
      if (strumline == null) continue;
      remove(strumline, true);
      strumline.destroy();
    }
    player = null;
    opponent = null;
  }
}
#end
