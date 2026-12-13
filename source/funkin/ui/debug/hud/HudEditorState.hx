package funkin.ui.debug.hud;

#if (FEATURE_HAXEUI && (windows || android))
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxBitmapText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.ui.FlxBar;
import flixel.util.FlxColor;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.data.notestyle.HudStyleData;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.input.Cursor;
import funkin.play.components.HealthIcon;
import funkin.play.notes.Strumline;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import funkin.util.TouchUtil;
import haxe.Json;
import haxe.io.Bytes;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.Box;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.core.Screen;

@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/hud-editor/main-view.xml'))
@:access(funkin.play.notes.Strumline)
@:access(funkin.play.components.HealthIcon)
class HudEditorState extends UIState
{
  var menubar:MenuBar;
  var menuSave:MenuItem;
  var menuReload:MenuItem;
  var menuExit:MenuItem;
  var menuReset:MenuItem;
  var stylePicker:DropDown;
  var previewDownscroll:CheckBox;
  var matchIcons:CheckBox;
  var iconsVisible:CheckBox;
  var iconsBop:CheckBox;
  var hideOpponent:CheckBox;
  var barX:NumberStepper;
  var barY:NumberStepper;
  var barDistance:NumberStepper;
  var barScale:NumberStepper;
  var barInset:NumberStepper;
  var oppColor:haxe.ui.components.popups.ColorPickerPopup;
  var playerColor:haxe.ui.components.popups.ColorPickerPopup;
  var scoreX:NumberStepper;
  var scoreY:NumberStepper;
  var scoreFormat:TextField;
  var popupX:NumberStepper;
  var popupY:NumberStepper;
  var comboX:NumberStepper;
  var comboY:NumberStepper;
  var previewBeat:Float = 0;
  var showScore:CheckBox;
  var showRating:CheckBox;
  var showCombo:CheckBox;
  var scoreSize:NumberStepper;
  var scoreColor:haxe.ui.components.popups.ColorPickerPopup;
  var scoreFont:TextField;
  var ratingSize:NumberStepper;
  var comboSize:NumberStepper;
  var stayTime:NumberStepper;
  var previewArea:Box;
  var status:Label;
  var bottomBar:Box;

  var camGame:FunkinCamera;
  var previewCam:FlxCamera;
  var camHUD:FlxCamera;
  var previewLayer:FlxGroup = new FlxGroup();
  var styleId:String = '';
  var hud:Null<HudStyleData>;
  var hudUp:Null<HudStyleData>;
  var hudDown:Null<HudStyleData>;
  var menuSaveMod:MenuItem;
  var menuCopyLayout:MenuItem;
  var modPicker:DropDown;
  var playerCharPicker:DropDown;
  var opponentCharPicker:DropDown;
  var comboWord:Null<FunkinSprite>;
  var noteStyle:Null<NoteStyle>;
  var dirty:Bool = false;
  var refreshing:Bool = false;
  var lastPreviewRect:String = '';

  var barBG:Null<FunkinSprite>;
  var bar:Null<FlxBar>;
  var score:Null<FlxBitmapText>;
  var iconPlayer:Null<HealthIcon>;
  var iconOpponent:Null<HealthIcon>;
  var playerStrums:Array<StrumlineNote> = [];
  var opponentStrums:Array<StrumlineNote> = [];
  var rating:Null<FunkinSprite>;
  var comboDigits:Array<FunkinSprite> = [];

  var dragTarget:String = '';
  var dragLast:Null<FlxPoint>;

  override public function create():Void
  {
    FlxG.sound.music?.stop();
    camGame = new FunkinCamera();
    camGame.bgColor = 0xFF181919;
    previewCam = new FlxCamera(0, 0, 640, 360);
    previewCam.bgColor = 0xFF000000;
    camHUD = new FlxCamera();
    camHUD.bgColor.alpha = 0;
    FlxG.cameras.reset(camGame);
    FlxG.cameras.add(previewCam, false);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.setDefaultDrawTarget(camGame, true);
    persistentUpdate = false;

    super.create();
    funkin.ui.debug.EditorFeedback.setup(camHUD);
    root.scrollFactor.set();
    root.cameras = [camHUD];
    root.width = FlxG.width;
    root.height = FlxG.height;
    menubar.height = 35;
    menubar.paddingLeft = Std.int(Math.max(FlxG.width / 2 - 100, funkin.ui.FullScreenScaleMode.gameNotchSize.x));
    Screen.instance.addComponent(root);
    Cursor.show();

    var background:FlxSprite = new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, 0xFF4A4A5A);
    background.cameras = [previewCam];
    add(background);
    add(previewLayer);

    var charIds:Array<String> = funkin.data.character.CharacterRegistry.instance.listEntryIds();
    charIds.sort(Reflect.compare);
    for (id in charIds)
    {
      playerCharPicker.dataSource.add({text: id, id: id});
      opponentCharPicker.dataSource.add({text: id, id: id});
    }
    playerCharPicker.selectedIndex = Std.int(Math.max(0, charIds.indexOf('bf')));
    opponentCharPicker.selectedIndex = Std.int(Math.max(0, charIds.indexOf('dad')));
    if (funkin.modding.PolymodHandler.CORE_FOLDER != null) modPicker.dataSource.add({text: 'Base Game', id: '#base'});
    for (mod in funkin.modding.PolymodHandler.getEnabledMods()) modPicker.dataSource.add({text: mod.title, id: mod.dirName});
    if (modPicker.dataSource.size > 0) modPicker.selectedIndex = 0;

    var ids:Array<String> = NoteStyleRegistry.instance.listEntryIds();
    ids.sort(Reflect.compare);
    for (id in ids) stylePicker.dataSource.add({text: id, id: id});

    wire();

    var first:String = ids.contains(Constants.DEFAULT_NOTE_STYLE) ? Constants.DEFAULT_NOTE_STYLE : (ids.length > 0 ? ids[0] : Constants.DEFAULT_NOTE_STYLE);
    refreshing = true;
    stylePicker.selectedIndex = Std.int(Math.max(0, ids.indexOf(first)));
    refreshing = false;
    loadStyle(first);
  }

  function wire():Void
  {
    menuSave.onClick = _ -> save();
    menuReload.onClick = _ -> confirmDiscard(() -> loadStyle(styleId));
    menuExit.onClick = _ -> confirmDiscard(leave);
    menuReset.onClick = _ -> resetToDefault();
    menuSaveMod.onClick = _ -> saveIntoMod();
    menuCopyLayout.onClick = _ -> copyLayout();
    playerCharPicker.onChange = _ -> if (!refreshing) buildPreview();
    opponentCharPicker.onChange = _ -> if (!refreshing) buildPreview();
    stylePicker.onChange = _ ->
    {
      if (refreshing) return;
      var id:String = stylePicker.selectedItem?.id ?? '';
      if (id == '' || id == styleId) return;
      confirmDiscard(() -> loadStyle(id), () -> selectStyleInPicker(styleId));
    };
    previewDownscroll.onChange = _ ->
    {
      hud = previewDownscroll.selected ? hudDown : hudUp;
      fillControls();
      buildPreview();
    };
    for (box in [matchIcons, iconsVisible, iconsBop, hideOpponent, showScore, showRating, showCombo]) box.onChange = _ -> readControls(true);
    for (stepper in [barX, barY, barDistance, barInset, scoreX, scoreY, popupX, popupY, comboX, comboY])
      stepper.onChange = _ -> readControls(false);
    barScale.onChange = _ -> readControls(true);
    for (stepper in [scoreSize, ratingSize, comboSize]) stepper.onChange = _ -> readControls(true);
    stayTime.onChange = _ -> readControls(false);
    scoreFont.onChange = _ -> readControls(true);
    scoreFormat.onChange = _ -> readControls(false);
    for (picker in [oppColor, playerColor, scoreColor]) picker.onChange = _ -> readControls(false);
  }

  function selectStyleInPicker(id:String):Void
  {
    refreshing = true;
    for (index in 0...stylePicker.dataSource.size)
    {
      if (stylePicker.dataSource.get(index).id == id) stylePicker.selectedIndex = index;
    }
    refreshing = false;
  }

  function loadStyle(id:String):Void
  {
    styleId = id;
    noteStyle = NoteStyleRegistry.instance.fetchEntry(id) ?? NoteStyleRegistry.instance.fetchDefault();
    hudUp = HudStyleLoader.load(id, false);
    hudDown = HudStyleLoader.load(id, true);
    hud = previewDownscroll.selected ? hudDown : hudUp;
    fillControls();
    buildPreview();
    dirty = false;
    setStatus('Loaded the HUD for $id. Drag parts of the preview or change the numbers, then use File > Save Into Mod.');
  }

  function resetToDefault():Void
  {
    hudUp = HudStyleLoader.load(Constants.DEFAULT_NOTE_STYLE, false);
    hudDown = HudStyleLoader.load(Constants.DEFAULT_NOTE_STYLE, true);
    hud = previewDownscroll.selected ? hudDown : hudUp;
    fillControls();
    buildPreview();
    dirty = true;
    setStatus('Reset to the normal HUD. Save to keep it.');
  }

  static function toInt(rgb:Array<Int>):Int
  {
    var color:FlxColor = HudStyleLoader.toColor(rgb, FlxColor.WHITE);
    return (color.red << 16) | (color.green << 8) | color.blue;
  }

  static function fromPicker(picker:haxe.ui.components.popups.ColorPickerPopup):Array<Int>
  {
    var value:Int = picker.selectedItem;
    return [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];
  }

  static function pair(values:Array<Float>):Array<Float>
  {
    return values.length >= 2 ? values : [0, 0];
  }

  function fillControls():Void
  {
    if (hud == null) return;
    refreshing = true;
    var h:HudStyleData = hud;
    barX.pos = pair(h.healthBar.offsets)[0];
    barY.pos = pair(h.healthBar.offsets)[1];
    barDistance.pos = h.healthBar.distanceFromEdge;
    barScale.pos = h.healthBar.scale;
    barInset.pos = h.healthBar.inset;
    oppColor.selectedItem = toInt(h.healthBar.opponentColor);
    playerColor.selectedItem = toInt(h.healthBar.playerColor);
    matchIcons.selected = h.healthBar.matchIconColors;
    scoreX.pos = h.scoreText.x;
    scoreY.pos = h.scoreText.y;
    scoreFormat.text = h.scoreText.format;
    scoreSize.pos = h.scoreText.size;
    scoreColor.selectedItem = toInt(h.scoreText.color);
    scoreFont.text = h.scoreText.font;
    showScore.selected = h.scoreText.visible;
    ratingSize.pos = h.popups.ratingScale;
    comboSize.pos = h.popups.comboScale;
    stayTime.pos = h.popups.stayTime;
    showRating.selected = h.popups.showRating;
    showCombo.selected = h.popups.showCombo;
    iconsVisible.selected = h.icons.visible;
    iconsBop.selected = h.icons.bop;
    hideOpponent.selected = h.strumlines.hideOpponent;
    var legacy:Array<Int> = h.popups.offsets != null && h.popups.offsets.length >= 2 ? h.popups.offsets : [0, 0];
    popupX.pos = (h.popups.ratingOffsets.length >= 2 ? h.popups.ratingOffsets[0] : 0) + legacy[0];
    popupY.pos = (h.popups.ratingOffsets.length >= 2 ? h.popups.ratingOffsets[1] : 0) + legacy[1];
    comboX.pos = (h.popups.comboOffsets.length >= 2 ? h.popups.comboOffsets[0] : 0) + legacy[0];
    comboY.pos = (h.popups.comboOffsets.length >= 2 ? h.popups.comboOffsets[1] : 0) + legacy[1];
    refreshing = false;
  }

  function readControls(rebuild:Bool):Void
  {
    if (refreshing || hud == null) return;
    var h:HudStyleData = hud;
    h.healthBar.offsets = [barX.pos, barY.pos];
    h.healthBar.distanceFromEdge = barDistance.pos;
    h.healthBar.scale = barScale.pos;
    h.healthBar.inset = barInset.pos;
    h.healthBar.opponentColor = fromPicker(oppColor);
    h.healthBar.playerColor = fromPicker(playerColor);
    h.healthBar.matchIconColors = matchIcons.selected;
    h.scoreText.x = scoreX.pos;
    h.scoreText.y = scoreY.pos;
    h.scoreText.format = scoreFormat.text;
    h.scoreText.size = scoreSize.pos;
    h.scoreText.color = fromPicker(scoreColor);
    h.scoreText.font = scoreFont.text;
    h.scoreText.visible = showScore.selected;
    h.popups.ratingScale = ratingSize.pos;
    h.popups.comboScale = comboSize.pos;
    h.popups.stayTime = stayTime.pos;
    h.popups.showRating = showRating.selected;
    h.popups.showCombo = showCombo.selected;
    h.icons.visible = iconsVisible.selected;
    h.icons.bop = iconsBop.selected;
    h.icons.offsets = [0, 0];
    h.icons.scale = 1.0;
    h.strumlines.hideOpponent = hideOpponent.selected;
    h.strumlines.playerOffsets = null;
    h.strumlines.opponentOffsets = null;
    h.popups.offsets = null;
    h.popups.ratingOffsets = [Std.int(popupX.pos), Std.int(popupY.pos)];
    h.popups.comboOffsets = [Std.int(comboX.pos), Std.int(comboY.pos)];
    dirty = true;
    status.text = 'Unsaved changes';
    if (rebuild) buildPreview();
    else
      layoutPreview();
  }

  function addPreview<T:flixel.FlxBasic>(item:T):T
  {
    item.cameras = [previewCam];
    previewLayer.add(item);
    return item;
  }

  function buildPreview():Void
  {
    for (icon in [iconPlayer, iconOpponent])
    {
      icon?.bopTween?.cancel();
      if (icon != null) icon.bopTween = null;
    }
    for (item in previewLayer.members)
    {
      if (item != null) item.destroy();
    }
    previewLayer.clear();
    playerStrums = [];
    opponentStrums = [];
    comboDigits = [];
    if (hud == null || noteStyle == null) return;
    var h:HudStyleData = hud;
    var style:NoteStyle = noteStyle;

    for (i in 0...Strumline.KEY_COUNT)
    {
      opponentStrums.push(addPreview(new StrumlineNote(style, false, Strumline.DIRECTIONS[i])));
      playerStrums.push(addPreview(new StrumlineNote(style, true, Strumline.DIRECTIONS[i])));
    }

    var newBarBG:FunkinSprite = FunkinSprite.create(0, 0, h.healthBar.assetPath);
    if (h.healthBar.scale != 1.0)
    {
      newBarBG.scale.set(h.healthBar.scale, h.healthBar.scale);
      newBarBG.updateHitbox();
    }
    if (h.healthBar.isPixel) newBarBG.antialiasing = false;
    barBG = addPreview(newBarBG);
    var inset:Float = Math.max(0, Math.min(h.healthBar.inset, (Math.min(newBarBG.width, newBarBG.height) - 2) / 2));
    var newBar:FlxBar = new FlxBar(0, 0, RIGHT_TO_LEFT, Std.int(newBarBG.width - inset * 2), Std.int(newBarBG.height - inset * 2), null, 0, 2);
    newBar.value = 1;
    bar = addPreview(newBar);

    iconOpponent = addPreview(makeIcon(opponentCharPicker.selectedItem?.id ?? 'dad', 1));
    iconPlayer = addPreview(makeIcon(playerCharPicker.selectedItem?.id ?? 'bf', 0));
    colorBar();

    var newScore:FlxBitmapText;
    try
    {
      newScore = new FlxBitmapText(0, 0, '', Assets.getAngelBitmapFont(Paths.image(h.scoreText.font)));
    }
    catch (e)
    {
      newScore = new FlxBitmapText(0, 0, '', Assets.getAngelBitmapFont(Paths.image('ui/fonts/vcr-bmp')));
      setStatus('Could not load the font "${h.scoreText.font}", showing the normal font.');
    }
    newScore.alignment = FlxTextAlign.RIGHT;
    newScore.borderStyle = OUTLINE;
    newScore.borderColor = HudStyleLoader.toColor(h.scoreText.borderColor, FlxColor.BLACK);
    newScore.letterSpacing = h.scoreText.letterSpacing;
    score = addPreview(newScore);

    var sick:Null<FunkinSprite> = style.buildJudgementSprite('sick');
    if (sick != null && h.popups.ratingScale != 1.0)
    {
      sick.scale.scale(h.popups.ratingScale);
      sick.updateHitbox();
    }
    rating = sick != null ? addPreview(sick) : null;
    for (digit in [1, 2, 3])
    {
      var sprite:Null<FunkinSprite> = style.buildComboNumSprite(digit);
      if (sprite == null) continue;
      if (h.popups.comboScale != 1.0)
      {
        sprite.scale.scale(h.popups.comboScale);
        sprite.updateHitbox();
      }
      comboDigits.push(addPreview(sprite));
    }
    comboWord = style.buildComboWordSprite();
    if (comboWord != null)
    {
      if (h.popups.comboScale != 1.0)
      {
        comboWord.scale.scale(h.popups.comboScale);
        comboWord.updateHitbox();
      }
      addPreview(comboWord);
    }

    layoutPreview();
  }

  function makeIcon(id:String, playerId:Int):HealthIcon
  {
    var icon:HealthIcon = new HealthIcon(id, playerId);
    icon.autoUpdate = false;
    icon.configure(funkin.data.character.CharacterRegistry.instance.fetchCharacterData(id)?.healthIcon);
    if (playerId == 0) icon.flipX = !icon.flipX;
    return icon;
  }

  function colorBar():Void
  {
    if (hud == null || bar == null) return;
    var h:HudStyleData = hud;
    var opponent:Array<Int> = h.healthBar.opponentColor;
    var player:Array<Int> = h.healthBar.playerColor;
    if (h.healthBar.matchIconColors)
    {
      opponent = HealthIcon.dominantColor(iconOpponent) ?? opponent;
      player = HealthIcon.dominantColor(iconPlayer) ?? player;
    }
    bar.createFilledBar(HudStyleLoader.toColor(opponent, Constants.COLOR_HEALTH_BAR_RED), HudStyleLoader.toColor(player, Constants.COLOR_HEALTH_BAR_GREEN));
  }

  function layoutPreview():Void
  {
    if (hud == null || noteStyle == null || barBG == null || bar == null || score == null) return;
    var h:HudStyleData = hud;
    var downscroll:Bool = previewDownscroll.selected;
    var barOffsets:Array<Float> = pair(h.healthBar.offsets);

    barBG.y = downscroll ? h.healthBar.distanceFromEdge : FlxG.height - h.healthBar.distanceFromEdge;
    barBG.screenCenter(X);
    barBG.x += barOffsets[0];
    barBG.y += barOffsets[1];
    var inset:Float = Math.max(0, Math.min(h.healthBar.inset, (Math.min(barBG.width, barBG.height) - 2) / 2));
    bar.x = barBG.x + inset;
    bar.y = barBG.y + inset;
    colorBar();

    score.text = StringTools.replace(h.scoreText.format, '{score}', '123,456');
    score.scale.set(h.scoreText.size, h.scoreText.size);
    score.updateHitbox();
    score.color = HudStyleLoader.toColor(h.scoreText.color, FlxColor.WHITE);
    score.visible = h.scoreText.visible;
    score.x = barBG.x + barBG.width + h.scoreText.x;
    score.y = barBG.y + h.scoreText.y;

    var iconOffsets:Array<Float> = [0.0, 0.0];
    if (iconPlayer != null)
    {
      iconPlayer.x = bar.x + bar.width * 0.5 - HealthIcon.POSITION_OFFSET + iconOffsets[0];
      iconPlayer.y = bar.y - iconPlayer.height / 2 + iconOffsets[1];
      iconPlayer.visible = h.icons.visible;
    }
    if (iconOpponent != null)
    {
      iconOpponent.x = bar.x + bar.width * 0.5 - (iconOpponent.width - HealthIcon.POSITION_OFFSET) + iconOffsets[0];
      iconOpponent.y = bar.y - iconOpponent.height / 2 + iconOffsets[1];
      iconOpponent.visible = h.icons.visible;
    }

    var strumY:Float = downscroll ? FlxG.height - Strumline.STRUMLINE_SIZE - Constants.STRUMLINE_Y_OFFSET - noteStyle.getStrumlineOffsets()[1] : Constants.STRUMLINE_Y_OFFSET;
    placeStrums(playerStrums, FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET, strumY, true);
    placeStrums(opponentStrums, Constants.STRUMLINE_X_OFFSET, strumY, !h.strumlines.hideOpponent);

    var ratingOffsets:Array<Int> = h.popups.ratingOffsets.length >= 2 ? h.popups.ratingOffsets : [0, 0];
    var comboOffsets:Array<Int> = h.popups.comboOffsets.length >= 2 ? h.popups.comboOffsets : [0, 0];
    if (rating != null)
    {
      var ratingStyleOffsets = noteStyle.getJudgementSpriteOffsets('sick');
      rating.x = FlxG.width * 0.474 - rating.width / 2 + ratingOffsets[0] + ratingStyleOffsets[0];
      rating.y = FlxG.height * 0.45 - 60 - rating.height / 2 + ratingOffsets[1] + ratingStyleOffsets[1];
      rating.visible = h.popups.showRating;
    }
    for (i in 0...comboDigits.length)
    {
      var digitStyleOffsets = noteStyle.getComboNumSpriteOffsets(i + 1);
      comboDigits[i].x = FlxG.width * 0.507 - 36 * h.popups.comboScale * (comboDigits.length - i) - 65 + comboOffsets[0] + digitStyleOffsets[0];
      comboDigits[i].y = FlxG.height * 0.44 + comboOffsets[1] + digitStyleOffsets[1];
      comboDigits[i].visible = h.popups.showCombo;
    }
    if (comboWord != null && comboDigits.length > 0)
    {
      var ones:FunkinSprite = comboDigits[comboDigits.length - 1];
      var wordOffsets:Array<Float> = noteStyle.getComboWordSpriteOffsets();
      comboWord.x = ones.x + ones.width + 14 + wordOffsets[0];
      comboWord.y = ones.y + (ones.height - comboWord.height) / 2 + wordOffsets[1];
      comboWord.visible = h.popups.showCombo;
    }
  }

  function placeStrums(strums:Array<StrumlineNote>, x:Float, y:Float, show:Bool):Void
  {
    for (i in 0...strums.length)
    {
      var strum:StrumlineNote = strums[i];
      strum.x = x + i * Strumline.NOTE_SPACING + Strumline.INITIAL_OFFSET;
      strum.y = y;
      noteStyle?.applyStrumlineOffsets(strum);
      strum.visible = show;
    }
  }

  function hitTest(point:FlxPoint):String
  {
    if (score != null && score.visible && score.overlapsPoint(point, true, previewCam)) return 'score';
    if (barBG != null && barBG.overlapsPoint(point, true, previewCam)) return 'bar';
    if (rating != null && rating.visible && rating.overlapsPoint(point, true, previewCam)) return 'rating';
    for (digit in comboDigits)
    {
      if (digit.visible && digit.overlapsPoint(point, true, previewCam)) return 'combo';
    }
    return '';
  }

  function targetBounds(target:String):Null<Array<Float>>
  {
    var sprites:Array<Null<FlxSprite>> = switch (target)
    {
      case 'bar': [barBG];
      case 'score': [score];
      case 'rating': [rating];
      case 'combo': [for (digit in comboDigits) digit];
      default: [];
    };
    var box:Null<Array<Float>> = null;
    for (sprite in sprites)
    {
      if (sprite == null) continue;
      var left:Float = sprite.x;
      var top:Float = sprite.y;
      var right:Float = sprite.x + sprite.width;
      var bottom:Float = sprite.y + sprite.height;
      if (box == null) box = [left, top, right, bottom];
      else
        box = [Math.min(box[0], left), Math.min(box[1], top), Math.max(box[2], right), Math.max(box[3], bottom)];
    }
    return box;
  }

  function nudge(target:String, dx:Float, dy:Float):Void
  {
    var x:NumberStepper;
    var y:NumberStepper;
    switch (target)
    {
      case 'bar':
        x = barX;
        y = barY;
      case 'score':
        x = scoreX;
        y = scoreY;
      case 'rating':
        x = popupX;
        y = popupY;
      case 'combo':
        x = comboX;
        y = comboY;
      default:
        return;
    }
    refreshing = true;
    x.pos = Math.round(x.pos + dx);
    y.pos = Math.round(y.pos + dy);
    refreshing = false;
    readControls(false);
  }

  function updateDrag():Void
  {
    if (!TouchUtil.pressed)
    {
      dragTarget = '';
      dragLast?.put();
      dragLast = null;
      return;
    }
    var point:FlxPoint = TouchUtil.touch.getWorldPosition(previewCam);
    if (TouchUtil.justPressed)
    {
      var insidePreview:Bool = TouchUtil.touch.viewX >= previewCam.x && TouchUtil.touch.viewX <= previewCam.x + previewCam.width
        && TouchUtil.touch.viewY >= previewCam.y && TouchUtil.touch.viewY <= previewCam.y + previewCam.height;
      dragTarget = insidePreview ? hitTest(point) : '';
      dragLast?.put();
      dragLast = dragTarget != '' ? FlxPoint.get(point.x, point.y) : null;
      point.put();
      return;
    }
    if (dragTarget != '' && dragLast != null)
    {
      var dx:Float = point.x - dragLast.x;
      var dy:Float = point.y - dragLast.y;
      var box:Null<Array<Float>> = targetBounds(dragTarget);
      if (box != null)
      {
        dx = Math.max(-box[0], Math.min(FlxG.width - box[2], dx));
        dy = Math.max(-box[1], Math.min(FlxG.height - box[3], dy));
      }
      if (Math.abs(dx) >= 1 || Math.abs(dy) >= 1)
      {
        nudge(dragTarget, dx, dy);
        dragLast.set(point.x, point.y);
      }
    }
    point.put();
  }

  function updatePreviewIcons(elapsed:Float):Void
  {
    if (hud == null) return;
    var h:HudStyleData = hud;
    previewBeat += elapsed;
    var bop:Bool = previewBeat >= 0.5;
    if (bop) previewBeat = 0;
    for (icon in [iconPlayer, iconOpponent])
    {
      if (icon == null) continue;
      icon.visible = h.icons.visible;
      if (bop && h.icons.bop) icon.onStepHit(0);
    }
    if (bop || (iconPlayer?.bopTween != null)) layoutPreview();
  }

  function fileText():String
  {
    var out:Dynamic = Json.parse(Json.stringify(hudUp));
    if (hudDown != null) Reflect.setField(out, 'downscroll', Json.parse(Json.stringify(hudDown)));
    return Json.stringify(out, null, '  ');
  }

  function copyLayout():Void
  {
    if (hud == null) return;
    var copy:HudStyleData = Json.parse(Json.stringify(hud));
    if (previewDownscroll.selected) hudUp = copy;
    else
      hudDown = copy;
    dirty = true;
    setStatus(previewDownscroll.selected ? 'Copied the downscroll layout to upscroll.' : 'Copied the upscroll layout to downscroll.');
  }

  function saveIntoMod():Void
  {
    if (hudUp == null) return;
    #if sys
    var dir:String = modPicker.selectedItem?.id ?? '';
    if (dir == '')
    {
      setStatus('No mod is enabled. Turn a mod on in the Mod Menu, or use File > Save As.');
      return;
    }
    try
    {
      var root:String = dir == '#base' ? funkin.modding.PolymodHandler.CORE_FOLDER ?? '' : '${funkin.modding.PolymodHandler.MOD_FOLDER}/$dir';
      var folder:String = '$root/gameplay/notestyles/$styleId';
      sys.FileSystem.createDirectory(folder);
      var text:String = fileText();
      sys.io.File.saveContent('$folder/$styleId-hud.json', text);
      funkin.data.notestyle.HudStyleData.HudStyleLoader.overrides.set(styleId, text);
      dirty = false;
      setStatus('Saved into "${modPicker.selectedItem?.text ?? dir}". Songs now use this HUD.');
    }
    catch (e)
    {
      setStatus('Could not save into the mod: $e');
    }
    #else
    setStatus('Saving is not supported on this platform.');
    #end
  }

  function save():Void
  {
    if (hudUp == null) return;
    #if sys
    var bytes = Bytes.ofString(fileText());
    var id:String = styleId;
    FileUtil.saveFile('Save HUD file', bytes, null, path ->
    {
      funkin.data.notestyle.HudStyleData.HudStyleLoader.overrides.set(id, bytes.toString());
      dirty = false;
      setStatus('Saved to $path. Songs now use this HUD until the game restarts. To keep it, save it into a mod or the base game.');
    }, () -> setStatus('Save cancelled.'), '$id-hud.json', e -> setStatus('Save failed: $e'));
    #else
    setStatus('Saving is not supported on this platform.');
    #end
  }

  function setStatus(text:String):Void
  {
    funkin.ui.debug.EditorFeedback.notify(text);
    status.text = dirty ? 'Unsaved changes' : '';
  }

  function confirmDiscard(then:Void->Void, ?otherwise:Void->Void):Void
  {
    if (!dirty)
    {
      then();
      return;
    }
    Dialogs.messageBox('You have unsaved changes.\n\nDiscard them?', 'HUD Editor', MessageBoxType.TYPE_YESNO, true, result ->
    {
      if (result == DialogButton.YES) then();
      else if (otherwise != null) otherwise();
    });
  }

  function leave():Void
  {
    camGame.bgColor = 0xFF000000;
    Cursor.hide();
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
  }

  function updatePreviewRect():Void
  {
    var pw = Std.int(previewArea.width);
    var ph = Std.int(previewArea.height);
    var rect = '${previewArea.screenLeft},${previewArea.screenTop},$pw,$ph';
    if (pw > 20 && ph > 20 && rect != lastPreviewRect)
    {
      lastPreviewRect = rect;
      previewCam.x = previewArea.screenLeft;
      previewCam.y = previewArea.screenTop;
      previewCam.setSize(pw, ph);
      previewCam.zoom = Math.min(pw / FlxG.width, ph / FlxG.height);
      previewCam.focusOn(FlxPoint.weak(FlxG.width / 2, FlxG.height / 2));
    }
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    funkin.ui.debug.EditorFeedback.clickSounds();
    updatePreviewRect();
    updateDrag();
    updatePreviewIcons(elapsed);

    if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justPressed.BACK #end) confirmDiscard(leave);
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveIntoMod();
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (root == null) return;
    root.width = FlxG.width;
    root.height = FlxG.height;
    lastPreviewRect = '';
  }

  override public function destroy():Void
  {
    funkin.ui.debug.EditorFeedback.teardown();
    camGame.bgColor = 0xFF000000;
    dragLast?.put();
    super.destroy();
  }
}
#end
