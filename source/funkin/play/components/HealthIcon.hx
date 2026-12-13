package funkin.play.components;

import funkin.data.character.CharacterData;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import funkin.data.character.CharacterRegistry;
import funkin.graphics.FunkinSprite;
import funkin.util.MathUtil;

/**
 * This is a rework of the health icon with the following changes:
 * - The health icon now owns its own state logic. It queries health and updates the sprite itself,
 *   rather than relying on PlayState to command it.
 * - The health icon now supports animations.
 * 	 - The health icon will now search for a SparrowV2 (XML) spritesheet, and use that for rendering if it can.
 * 	 - If it can't find a spritesheet, it will the old format; a two-frame 300x150 image.
 *   - If the spritesheet is found, the health icon will attempt to load and use the following animations as appropriate:
 * 		 - `idle`, `winning`, `losing`, `toWinning`, `fromWinning`, `toLosing`, `fromLosing`
 * - The health icon is now easier to control via scripts.
 * 	 - Set `autoUpdate` to false to prevent the health icon from changing its own animations.
 *   - Once `autoUpdate` is false, you can manually call `playAnimation()` to play a specific animation.
 *     - i.e. `PlayState.instance.iconP1.playAnimation("losing")`
 *   - Scripts can also utilize all functionality that a normal FlxSprite would have access to, such as adding supplimental animations.
 *     - i.e. `PlayState.instance.iconP1.animation.addByPrefix("jumpscare", "jumpscare", 24, false);`
 * @author EliteMasterEric
 */
@:nullSafety
class HealthIcon extends FunkinSprite
{
  /**
   * The character this icon is representing.
   * Setting this variable will automatically update the graphic.
   */
  public var characterId(default, set):String = Constants.DEFAULT_HEALTH_ICON;

  /**
   * Whether this health icon should automatically update its state based on the character's health.
   * Note that turning this off means you have to manually do the following:
   * - Boping the icon on the beat.
   * - Switching between winning/losing/idle animations.
   * - Repositioning the icon as health changes.
   */
  public var autoUpdate:Bool = true;

  /**
   * Since the `scale` of the sprite dynamically changes over time,
   * this value allows you to set a relative scale for the icon.
   * @default 1x scale = 150px width and height.
   */
  public var size:FlxPoint;

  /**
   * Apply the "bop" animation once every X steps.
   * Defaults to once per beat.
   */
  public var bopEvery:Int = Constants.STEPS_PER_BEAT;

  /**
   * The amount, in degrees, to rotate the icon by when boping.
   * ERIC NOTE: I experimented with this a bit but ended up turning it off,
   * but why not leave it in for the script kiddies?
   */
  public var bopAngle:Float = 0.0;

  /**
   * The player the health icon is attached to.
   */
  var playerId:Int = 0;

  /**
   * Whether the sprite is pixel art or not.
   */
  public var isPixel(default, set):Bool = false;

  /**
   * Whether this is a legacy icon or not.
   */
  var isLegacyStyle:Bool = false;

  /**
   * Whether this icon should bop or not.
   */
  var shouldBop:Bool = true;

  /**
   * At this amount of health, play the Winning animation instead of the idle.
   */
  static final WINNING_THRESHOLD:Float = 0.8 * 2;

  /**
   * At this amount of health, play the Losing animation instead of the idle.
   */
  static final LOSING_THRESHOLD:Float = 0.2 * 2;

  /**
   * The maximum health of the player.
   */
  static final MAXIMUM_HEALTH:Float = Constants.HEALTH_MAX;

  /**
   * The size of a non-pixel icon when using the legacy format.
   * Remember, modern icons can be any size.
   */
  public static final HEALTH_ICON_SIZE:Int = 150;

  /**
   * The size of a pixel icon when using the legacy format.
   * Remember, modern icons can be any size.
   */
  static final PIXEL_ICON_SIZE:Int = 32;

  /**
   * The amount, in percent, to scale the icon by when bopping.
   */
  static final BOP_SCALE:Float = 0.2;

  /**
   * shitty hardcoded value for a specific positioning!!!
   */
  static final POSITION_OFFSET:Int = 26;

  public var iconOffset:FlxPoint = FlxPoint.get();

  /**
   * Tween, that makes icon *bop*.
   */
  public var bopTween:Null<FlxTween> = null;

  public function new(char:Null<String>, playerId:Int = 0)
  {
    super(0, 0);
    this.playerId = playerId;
    this.size = new FlxCallbackPoint(onSetSize);
    this.scrollFactor.set();
    size.set(1.0, 1.0);
    this.characterId = char;
  }

  function onSetSize(value:FlxPoint):Void
  {
    snapToTargetSize();
  }

  function set_characterId(value:Null<String>):String
  {
    if (value == characterId) return value;

    characterId = value ?? Constants.DEFAULT_HEALTH_ICON;
    return characterId;
  }

  function set_isPixel(value:Bool):Bool
  {
    if (value == isPixel) return value;

    isPixel = value;
    return isPixel;
  }

  /**
   * Easter egg; press 9 in the PlayState to use the old player icon.
   */
  public function toggleOldIcon():Void
  {
    final playState:Null<PlayState> = PlayState.instance;
    if (playState == null || playState.currentStage == null) return;
    if (characterId == 'bf-old')
    {
      isPixel = playState.currentStage.getBoyfriend()?.isPixel ?? false;
      playState.currentStage.getBoyfriend()?.initHealthIcon(false);
    }
    else
    {
      characterId = 'bf-old';
      isPixel = false;
      loadCharacter(characterId);
    }

    snapToTargetSize();
  }

  /**
   * Use the provided CharacterHealthIconData to configure this health icon's appearance.
   * @param data The data to use to configure this health icon.
   */
  override public function destroy():Void
  {
    bopTween?.cancel();
    bopTween = null;
    super.destroy();
  }

  public function configure(data:Null<HealthIconData>):Void
  {
    if (data == null)
    {
      this.characterId = Constants.DEFAULT_HEALTH_ICON;
      this.isPixel = false;

      loadCharacter(characterId);

      this.size.set(1.0, 1.0);
      this.iconOffset.set();
      this.flipX = false;
      this.updatePosition();
    }
    else
    {
      this.characterId = data.id;
      this.isPixel = data.isPixel ?? false;
      this.shouldBop = data.shouldBop ?? true;

      loadCharacter(characterId);

      this.size.set(data.scale ?? 1.0, data.scale ?? 1.0);
      if (data.offsets != null && data.offsets.length == 2)
      {
        this.iconOffset.set(data.offsets[0], data.offsets[1]);
      }
      else
      {
        this.iconOffset.set(0, 0);
      }

      this.flipX = data.flipX ?? false; // Face the OTHER way by default, since that is more common.
      this.updatePosition();
    }
  }

  /**
   * Called by Flixel every frame. Includes logic to manage the currently playing animation.
   */
  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (bopEvery != 0)
    {
      this.angle = MathUtil.smoothLerpPrecision(this.angle, 0, elapsed, Constants.HEALTH_ICON_ANGLE_HALF_LIFE);
    }

    this.updatePosition();
  }

  /**
   * Immediately snap the health icon to its target size without lerping.
   */
  public function snapToTargetSize():Void
  {
    bopTween?.cancel();
    if (this.width > this.height)
    {
      setGraphicSize(Std.int(HEALTH_ICON_SIZE * this.size.x), 0);
    }
    else
    {
      setGraphicSize(0, Std.int(HEALTH_ICON_SIZE * this.size.y));
    }
    updateHitbox();
  }

  // Apply custom icons offset after hitbox update.

  override public function updateHitbox():Void
  {
    if (offset == null) return;

    super.updateHitbox();
    offset += iconOffset;
  }

  /**
   * Update the position (and status) of the health icon.
   */
  public function updatePosition():Void
  {
    // Make sure autoUpdate is false if the health icon is not being used in the PlayState.
    if (autoUpdate && PlayState.instance != null)
    {
      switch (playerId)
      {
        case 0: // Boyfriend
          // Update the animation based on the current state.
          updateHealthIcon(PlayState.instance.health);
          // Update the position to match the health bar.
          this.x =
            PlayState.instance.healthBar.x
            + (PlayState.instance.healthBar.width * (FlxMath.remapToRange(PlayState.instance.healthBar.value, 0, 2, 100, 0) * 0.01) - POSITION_OFFSET);
        case 1: // Dad
          // Update the animation based on the current state.
          updateHealthIcon(MAXIMUM_HEALTH - PlayState.instance.health);
          // Update the position to match the health bar.
          this.x =
            PlayState.instance.healthBar.x
            + (PlayState.instance.healthBar.width * (FlxMath.remapToRange(PlayState.instance.healthBar.value, 0, 2, 100, 0) * 0.01))
            - (this.width - POSITION_OFFSET);
      }
      // Keep the icon centered vertically on the health bar.
      this.y = PlayState.instance.healthBar.y - (this.height / 2); // - (PlayState.instance.healthBar.height / 2)
      if (PlayState.instance.hudStyle?.icons?.visible == false) this.visible = false;
    }
  }

  /**
   * Called on every step.
   * @param curStep The current step number.
   */
  public function onStepHit(curStep:Int):Void
  {
    // Make the icons bop.
    if (autoUpdate && PlayState.instance?.hudStyle?.icons?.bop == false) return;
    if (bopEvery != 0 && curStep % bopEvery == 0 && shouldBop)
    {
      bopTween?.cancel();
      setGraphicSize(Std.int(this.width + (HEALTH_ICON_SIZE * this.size.x * BOP_SCALE)), 0);
      bopTween = FlxTween.num(
        this.width + (HEALTH_ICON_SIZE * this.size.x * BOP_SCALE),
        HEALTH_ICON_SIZE * this.size.x,
        Math.min(Conductor.instance.stepLengthMs * 0.002, .175),
        {
          onComplete: _ -> bopTween = null
        },
        value ->
        {
          setGraphicSize(Std.int(value), 0);
          // Ensure the icon is positioned correctly after updating the hitbox, while its changing size.
          this.updateHitbox();
          this.updatePosition();
        }
      );
      // Ensure the icon is positioned correctly after updating the hitbox.
      this.updateHitbox();
      this.updatePosition();

      this.angle += bopAngle * (playerId == 0 ? 1 : -1);
    }
  }

  function updateHealthIcon(health:Float):Void
  {
    // We want to efficiently handle animation playback

    // Here, we use the current animation name to track the current state
    // of a simple state machine. Neat!

    switch (getCurrentAnimation())
    {
      case Idle:
        if (health < LOSING_THRESHOLD)
        {
          playAnimation(ToLosing, Losing);
        }
        else if (health > WINNING_THRESHOLD)
        {
          playAnimation(ToWinning, Winning);
        }
        else
        {
          playAnimation(Idle);
        }
      case Winning:
        if (health < WINNING_THRESHOLD)
        {
          playAnimation(FromWinning, Idle);
        }
        else
        {
          playAnimation(Winning, Idle);
        }
      case Losing:
        if (health > LOSING_THRESHOLD) playAnimation(FromLosing, Idle);
        else
        {
          playAnimation(Losing, Idle);
        }
      case ToLosing:
        if (isAnimationFinished())
        {
          playAnimation(Losing, Idle);
        }
      case ToWinning:
        if (isAnimationFinished())
        {
          playAnimation(Winning, Idle);
        }
      case FromLosing | FromWinning:
        if (isAnimationFinished())
        {
          playAnimation(Idle);
        }
      case '':
        playAnimation(Idle);
      default:
        playAnimation(Idle);
    }
  }

  /**
   * Load health icon animations from a Sparrow XML file (the kind used by characters)
   * Note that this is looking for SPECIFIC animation names, so you may need to modify the XML.
   * @param charId
   */
  function loadAnimationNew():Void
  {
    this.animation.addByPrefix(Idle, Idle, 24, true);
    this.animation.addByPrefix(Winning, Winning, 24, true);
    this.animation.addByPrefix(Losing, Losing, 24, true);
    this.animation.addByPrefix(ToWinning, ToWinning, 24, false);
    this.animation.addByPrefix(ToLosing, ToLosing, 24, false);
    this.animation.addByPrefix(FromWinning, FromWinning, 24, false);
    this.animation.addByPrefix(FromLosing, FromLosing, 24, false);
  }

  /**
   * Load health icon animations using the legacy format.
   * Simply assumes two icons, the idle and losing icons.
   * @param charId
   */
  function loadAnimationOld():Void
  {
    // Don't flip BF's icon here! That's done later.
    this.animation.add(Idle, [0], 0, false, false);
    this.animation.add(Losing, [1], 0, false, false);
    if (animation.numFrames >= 3)
    {
      this.animation.add(Winning, [2], 0, false, false);
    }
  }

  static function iconExists(charId:String):Bool
  {
    return funkin.assets.Paths.image('gameplay/characters/$charId/icon-$charId', false).exists();
  }

  public static function dominantColor(icon:Null<HealthIcon>):Null<Array<Int>>
  {
    if (icon == null) return null;
    final id:String = icon.characterId;
    var image:Null<lime.graphics.Image> = null;
    try
    {
      image = lime.utils.Assets.getImage(funkin.assets.Paths.image('gameplay/characters/$id/icon-$id', false).toString(), false);
    }
    catch (e) {}
    if (image == null) return null;

    final buckets:Map<Int, Array<Int>> = [];
    final step:Int = Std.int(Math.max(1, Math.min(image.width, image.height) / 64));
    var bestKey:Int = -1;
    var bestCount:Int = 0;
    var y:Int = 0;
    while (y < image.height)
    {
      var x:Int = 0;
      while (x < image.width)
      {
        final pixel:Int = image.getPixel32(x, y, lime.graphics.PixelFormat.ARGB32);
        x += step;
        if (((pixel >> 24) & 0xFF) < 200) continue;
        final r:Int = (pixel >> 16) & 0xFF;
        final g:Int = (pixel >> 8) & 0xFF;
        final b:Int = pixel & 0xFF;
        final high:Int = Std.int(Math.max(r, Math.max(g, b)));
        final low:Int = Std.int(Math.min(r, Math.min(g, b)));
        if (high < 50 || high - low < 40) continue;
        final key:Int = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
        var bucket:Null<Array<Int>> = buckets.get(key);
        if (bucket == null)
        {
          bucket = [0, 0, 0, 0];
          buckets.set(key, bucket);
        }
        bucket[0]++;
        bucket[1] += r;
        bucket[2] += g;
        bucket[3] += b;
        if (bucket[0] > bestCount)
        {
          bestCount = bucket[0];
          bestKey = key;
        }
      }
      y += step;
    }
    final best:Null<Array<Int>> = buckets.get(bestKey);
    if (best == null || best[0] == 0) return null;
    return [Std.int(best[1] / best[0]), Std.int(best[2] / best[0]), Std.int(best[3] / best[0])];
  }

  static function isNewSpritesheet(charId:String):Bool
  {
    return funkin.assets.Paths.xml('gameplay/characters/$charId/icon-$charId', false).exists();
  }

  function loadCharacter(charId:Null<String>):Void
  {
    if (charId == null || !iconExists(charId))
    {
      FlxG.log.warn('No icon for character: $charId : using default placeholder face instead!');
      characterId = Constants.DEFAULT_HEALTH_ICON;
      charId = characterId;
    }

    isLegacyStyle = !isNewSpritesheet(charId);

    trace('Loading health icon for character: $charId (legacy: $isLegacyStyle)');

    if (!isLegacyStyle)
    {
      loadSparrow('gameplay/characters/$charId/icon-$charId');

      loadAnimationNew();
    }
    else
    {
      loadGraphic(
        Paths.image('gameplay/characters/$charId/icon-$charId'),
        true,
        isPixel ? PIXEL_ICON_SIZE : HEALTH_ICON_SIZE,
        isPixel ? PIXEL_ICON_SIZE : HEALTH_ICON_SIZE
      );

      loadAnimationOld();
    }

    this.antialiasing = !isPixel;
  }

  /**
   * Plays the animation with the given name.
   * @param name The name of the animation to play.
   * @param fallback The fallback animation to play if the given animation is not found.
   * @param restart Whether to forcibly restart the animation if it is already playing.
   */
  public function playAnimation(name:String, fallback:String = null, restart = false):Void
  {
    // Attempt to play the animation
    if (hasAnimation(name))
    {
      this.animation.play(name, restart, false, 0);
      return;
    }

    // Play the fallback animation if the requested animation was not found
    if (fallback != null && hasAnimation(fallback))
    {
      this.animation.play(fallback, restart, false, 0);
      return;
    }

    // If we don't have an animation, we're done.
  }
}

/**
 * The current state of the health
 */
enum abstract HealthIconState(String) to String from String
{
  /**
   * Indicates the health icon is in the default animation.
   * Plays as long as health is between 20% and 80%.
   */
  public var Idle = 'idle';

  /**
   * Indicates the health icon is playing the Winning animation.
   * Plays as long as health is above 80%.
   */
  public var Winning = 'winning';

  /**
   * Indicates the health icon is playing the Losing animation.
   * Plays as long as health is below 20%.
   */
  public var Losing = 'losing';

  /**
   * Indicates that the health icon is transitioning between `idle` and `winning`.
   * The next animation will play once the current animation finishes.
   */
  public var ToWinning = 'toWinning';

  /**
   * Indicates that the health icon is transitioning between `idle` and `losing`.
   * The next animation will play once the current animation finishes.
   */
  public var ToLosing = 'toLosing';

  /**
   * Indicates that the health icon is transitioning between `winning` and `idle`.
   * The next animation will play once the current animation finishes.
   */
  public var FromWinning = 'fromWinning';

  /**
   * Indicates that the health icon is transitioning between `losing` and `idle`.
   * The next animation will play once the current animation finishes.
   */
  public var FromLosing = 'fromLosing';
}
