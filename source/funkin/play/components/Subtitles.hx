package funkin.play.components;

import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.sound.FlxSound;
import flixel.FlxSprite;
import funkin.util.SRTUtil.SubtitleEntry;
import funkin.util.SRTUtil.SRTParser;
//
// ~PATHS~
//
import funkin.assets.ValidatedPaths as Paths;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Assets.AssetType;

/**
 * A Sprite Group for displaying in-game subtitles.
 */
class Subtitles extends FlxSpriteGroup
{
  var subtitleText:SubtitlesText;
  var background:FlxSprite;
  var subtitlesData:Array<SubtitleEntry>;
  var assignedSound:FlxSound;

  public var offsets(default, set):Array<Float> = [0, 0];
  public var alignment(default, set):SubtitlesAlignment = SubtitlesAlignment.SUBTITLES_BOTTOM;

  public function new(x:Float = 0,
    y:Float = 0,
    alignment:SubtitlesAlignment = SubtitlesAlignment.SUBTITLES_BOTTOM)
  {
    super(0, 0);

    this.offsets = [x, y];
    this.alignment = alignment;

    background = new FlxSprite(0, 0);
    background.alpha = 0.5;
    add(background);

    subtitleText = new SubtitlesText(0, 0, 30, funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'));
    add(subtitleText);

    setText([], true);
  }

  var eventText:String = '';
  var eventTimeLeft:Float = 0;

  /**
   * Show a line of text for a while, on top of the lyrics file. Used by the Subtitles song event.
   * @param text The text to show. HTML tags work like in the lyrics file.
   * @param seconds How long it stays.
   */
  public function showEventText(text:String, seconds:Float):Void
  {
    eventText = text;
    eventTimeLeft = seconds;
    setText(text == '' ? [] : [text], text == '');
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (eventTimeLeft > 0)
    {
      eventTimeLeft -= elapsed;
      if (eventTimeLeft > 0) return;
      eventText = '';
      setText([], true);
    }

    if (assignedSound == null || subtitlesData == null) return;

    var currentLines:Array<String> = [];
    var hasRefreshedText:Bool = false;
    for (data in subtitlesData)
    {
      if (assignedSound.time >= data.start && assignedSound.time <= data.end)
      {
        currentLines.unshift(data.text);

        hasRefreshedText = true;
      }
    }

    if (hasRefreshedText)
    {
      setText(currentLines);
    }
    else
    {
      setText([], true);
    }
  }

  /**
   * Get the lyrics file of a song, without the `.srt` ending.
   * When Naughtyness is off, a `-clean` file next to it is used if the song has one.
   * @param songId The song.
   * @param variation The song's variation.
   */
  public static function lyricsFile(songId:String, variation:String):String
  {
    var base:String = 'gameplay/songs/$songId/subtitles/song-lyrics';
    var suffix:String = variation != funkin.util.Constants.DEFAULT_VARIATION ? '-$variation' : '';
    if (!funkin.Preferences.naughtyness)
    {
      var clean:String = base + '-clean' + suffix;
      if (Paths.srt(clean, false).exists()) return clean;
    }
    return base + suffix;
  }

  /**
   * A function which loads the subtitles.
   * @param filePath A path to the srt file.
   * @param sound The sound to assign to the current subtitles.
   */
  public function assignSubtitles(filePath:String, sound:FlxSound):Void
  {
    setText([], true);

    var assetPath:AssetPath = Paths.srt(filePath, false);

    if (!assetPath.exists() || sound == null) return;

    subtitlesData = SRTParser.parseFromAsset(assetPath);

    if (subtitlesData == null) return;

    assignedSound = sound;
  }

  function setText(lines:Array<String>, hide:Bool = false):Void
  {
    visible = !hide;

    var targetText:String = '';
    for (i in 0...lines.length)
    {
      if (i > 0) targetText += '\n';

      targetText += lines[i];
    }

    if (subtitleText.text == targetText) return;

    subtitleText.text = targetText;

    background.makeGraphic(Math.ceil(subtitleText.width), Math.ceil(subtitleText.height), FlxColor.BLACK, true);

    updatePosition();
  }

  function updatePosition():Void
  {
    screenCenter(X);
    x += offsets[0];

    switch (alignment)
    {
      case SubtitlesAlignment.SUBTITLES_TOP:
        y = 0 + offsets[1];
      case SubtitlesAlignment.SUBTITLES_BOTTOM:
        y = FlxG.height - this.height - offsets[1];
    }
  }

  function set_alignment(value:SubtitlesAlignment):SubtitlesAlignment
  {
    alignment = value;
    updatePosition();

    return alignment;
  }

  function set_offsets(value:Array<Float>):Array<Float>
  {
    offsets = value;
    updatePosition();

    return offsets;
  }
}

/**
 * A slightly modified `FlxText` specifically for subtitles.
 */
class SubtitlesText extends FlxText
{
  public function new(x:Float = 0, y:Float = 0, size:Int, fontPath:String)
  {
    super(x, y, 0, '', size);

    setFormat(fontPath, size, FlxColor.WHITE, FlxTextAlign.CENTER);
  }

  /**
   * Make it set the `htmlText` instead of `text` for properly working HTML text elements.
   */
  override function set_text(Text:String):String
  {
    text = Text;
    if (textField != null)
    {
      var ot:String = textField.htmlText;
      textField.htmlText = Text;
      _regen = (textField.htmlText != ot) || _regen;
    }
    return Text;
  }

  override function applyFormats(_:openfl.text.TextFormat, __:Bool = false):Void
  {
    // This function shouldn't get called because it messes up `htmlText`.
  }
}

/**
 * An abstract for subtitles alignment.
 */
enum abstract SubtitlesAlignment(String) from String to String
{
  /**
   * Subtitles will be aligned at the top.
   */
  public var SUBTITLES_TOP:String = 'top';

  /**
   * Subtitles will be aligned at the bottom.
   */
  public var SUBTITLES_BOTTOM:String = 'bottom';
}
