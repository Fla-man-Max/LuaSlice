package funkin.play.notes;

import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.graphics.frames.FlxFramesCollection;
import funkin.util.assets.FlxAnimationUtil;
import flixel.FlxSprite;
import funkin.play.notes.notestyle.NoteStyle;

class NoteHoldCover extends FlxTypedSpriteGroup<FlxSprite>
{
  static final FRAMERATE_DEFAULT:Int = 24;

  public var holdNote:SustainTrail;
  public var glow:FlxSprite;

  var sparks:FlxSprite;
  var rgbStyle:Null<NoteStyle> = null;
  var endOffsets:Array<Float> = [0.0, 0.0];
  var baseOffsetX:Float = 0;
  var baseOffsetY:Float = 0;

  function applyRgb(direction:NoteDirection):Void
  {
    if (rgbStyle != null) glow.shader = NoteRgb.shaderFor(direction, rgbStyle);
  }

  public function new(noteStyle:NoteStyle)
  {
    super(0, 0);

    setupHoldNoteCover(noteStyle);
  }

  /**
   * Add ALL the animations to this sprite. We will recycle and reuse the FlxSprite multiple times.
   */
  function setupHoldNoteCover(noteStyle:NoteStyle):Void
  {
    glow = new FlxSprite();
    add(glow);

    // TODO: null check here like how NoteSplash does
    noteStyle.buildHoldCoverSprite(this);
    rgbStyle = noteStyle.isRgb() ? noteStyle : null;
    endOffsets = noteStyle.getHoldCoverEndOffsets();
    baseOffsetX = glow.offset.x;
    baseOffsetY = glow.offset.y;

    glow.animation.onFinish.add(this.onAnimationFinished);

    if (glow.animation.getAnimationList().length < 3 * 4)
    {
      trace('WARNING: NoteHoldCover failed to initialize all animations.');
    }
  }

  override public function update(elapsed):Void
  {
    super.update(elapsed);
  }

  public function playStart():Void
  {
    glow.setPosition(this.x, this.y);
    var direction:NoteDirection = holdNote.noteDirection;
    applyRgb(direction);
    glow.offset.set(baseOffsetX, baseOffsetY);
    glow.animation.play('holdCoverStart${direction.colorName.toTitleCase()}');
  }

  public function playContinue():Void
  {
    var direction:NoteDirection = holdNote.noteDirection;
    applyRgb(direction);
    glow.offset.set(baseOffsetX, baseOffsetY);
    glow.animation.play('holdCover${direction.colorName.toTitleCase()}');
  }

  public function playEnd():Void
  {
    var direction:NoteDirection = holdNote.noteDirection;
    applyRgb(direction);
    glow.offset.set(baseOffsetX - endOffsets[0], baseOffsetY - endOffsets[1]);
    glow.animation.play('holdCoverEnd${direction.colorName.toTitleCase()}');
  }

  override public function kill():Void
  {
    super.kill();

    this.visible = false;
    if (holdNote != null) holdNote.cover = null;

    if (glow != null) glow.visible = false;
    if (sparks != null) sparks.visible = false;
  }

  override public function revive():Void
  {
    super.revive();

    this.visible = true;
    this.alpha = 1.0;

    if (glow != null) glow.visible = true;
    if (sparks != null) sparks.visible = true;
  }

  public function onAnimationFinished(animationName:String):Void
  {
    if (animationName.startsWith('holdCoverStart'))
    {
      playContinue();
    }
    if (animationName.startsWith('holdCoverEnd'))
    {
      // *lightning* *zap* *crackle*
      this.visible = false;
      this.kill();
    }
  }
}
