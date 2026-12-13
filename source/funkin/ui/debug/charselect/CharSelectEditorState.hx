package funkin.ui.debug.charselect;

#if (FEATURE_HAXEUI && (windows || android))
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import haxe.ui.components.CheckBox;
import openfl.display.BlendMode;
import funkin.input.Cursor;
import funkin.modding.compat.RegistryData;
import funkin.ui.charSelect.characters.CharSelectCharacter;
import funkin.ui.charSelect.characters.CharSelectCharacter.CharacterSelectType;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import haxe.Json;
import haxe.io.Bytes;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.Box;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.core.Screen;

@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/charselect-editor/main-view.xml'))
@:access(funkin.ui.charSelect.characters.CharSelectCharacter)
class CharSelectEditorState extends UIState
{
  static final REGISTRY_PATH:String = 'gameplay/playable-characters/';
  static final ANIMATIONS:Array<String> = ['idle', 'select', 'deselect', 'deselect-hold', 'slideIn', 'slideInPoint', 'slideOut', 'unlock', 'locked'];

  var menubar:MenuBar;
  var menuSave:MenuItem;
  var menuReload:MenuItem;
  var menuExit:MenuItem;
  var menuReset:MenuItem;
  var charPicker:DropDown;
  var animPicker:DropDown;
  var playAnim:Button;
  var showBg:CheckBox;
  var showFg:CheckBox;
  var playerX:NumberStepper;
  var playerY:NumberStepper;
  var gfX:NumberStepper;
  var gfY:NumberStepper;
  var previewArea:Box;
  var status:Label;
  var bottomBar:Box;

  var camGame:FunkinCamera;
  var previewCam:FlxCamera;
  var camHUD:FlxCamera;
  var gfSprite:Null<CharSelectCharacter>;
  var playerSprite:Null<CharSelectCharacter>;
  var currentId:String = '';
  var dirty:Bool = false;
  var refreshing:Bool = false;
  var lastPreviewRect:String = '';
  var backdrop:FlxGroup = new FlxGroup();
  var characterLayer:FlxGroup = new FlxGroup();
  var foreground:FlxGroup = new FlxGroup();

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

    var background:FlxSprite = new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, 0xFF2B2B33);
    background.cameras = [previewCam];
    add(background);

    buildScenery();
    add(backdrop);
    add(characterLayer);
    add(foreground);

    var vertical:FlxSprite = new FlxSprite(FlxG.width / 2 - 1, 0).makeGraphic(2, FlxG.height, 0x44FFFFFF);
    vertical.cameras = [previewCam];
    add(vertical);
    var horizontal:FlxSprite = new FlxSprite(0, FlxG.height / 2 - 1).makeGraphic(FlxG.width, 2, 0x44FFFFFF);
    horizontal.cameras = [previewCam];
    add(horizontal);

    var ids = PlayerRegistry.instance.listEntryIds();
    ids.sort(Reflect.compare);
    for (id in ids) charPicker.dataSource.add({text: id, id: id});

    wire();

    if (ids.length > 0)
    {
      var first:String = ids.contains('bf') ? 'bf' : ids[0];
      refreshing = true;
      charPicker.selectedIndex = ids.indexOf(first);
      refreshing = false;
      loadCharacter(first);
    }
    else
      setStatus('No playable characters were found.');
  }

  function wire():Void
  {
    menuSave.onClick = _ -> save();
    menuReload.onClick = _ -> confirmDiscard(() -> loadCharacter(currentId));
    menuExit.onClick = _ -> confirmDiscard(leave);
    menuReset.onClick = _ -> resetOffsets();
    playAnim.onClick = _ -> playSelectedAnimation();
    charPicker.onChange = _ ->
    {
      if (refreshing) return;
      var id = dropId(charPicker);
      if (id == '' || id == currentId) return;
      confirmDiscard(() -> loadCharacter(id), () ->
      {
        refreshing = true;
        for (index in 0...charPicker.dataSource.size)
        {
          if (charPicker.dataSource.get(index).id == currentId) charPicker.selectedIndex = index;
        }
        refreshing = false;
      });
    };
    playerX.onChange = _ -> applyOffsets();
    playerY.onChange = _ -> applyOffsets();
    gfX.onChange = _ -> applyOffsets();
    gfY.onChange = _ -> applyOffsets();
    showBg.onChange = _ -> backdrop.visible = showBg.selected;
    showFg.onChange = _ -> foreground.visible = showFg.selected;
  }

  function atlasSprite(x:Float, y:Float, path:String, loop:Bool = true):Null<FunkinSprite>
  {
    try
    {
      var sprite:FunkinSprite = new FunkinSprite(x, y).loadTextureAtlas(path, {applyStageMatrix: true});
      sprite.anim.addBySymbol('wholeTimeline', sprite.getDefaultSymbol(), sprite.library.frameRate, loop);
      sprite.animation.play('wholeTimeline');
      sprite.cameras = [previewCam];
      return sprite;
    }
    catch (error:Dynamic)
    {
      trace('Char Select Editor: could not load $path: $error');
      return null;
    }
  }

  function pictureSprite(x:Float, y:Float, path:String):Null<FunkinSprite>
  {
    try
    {
      var sprite:FunkinSprite = new FunkinSprite(x, y);
      sprite.loadGraphic(funkin.assets.Paths.image(path).toFlxGraphicAsset());
      sprite.cameras = [previewCam];
      return sprite;
    }
    catch (error:Dynamic)
    {
      trace('Char Select Editor: could not load $path: $error');
      return null;
    }
  }

  function buildScenery():Void
  {
    var cutout:Float = funkin.ui.charSelect.CharacterSelectState.CUTOUT_SIZE;
    var folder:String = 'ui/character-select/interface/';

    var pieces:Array<Null<FunkinSprite>> = [
      pictureSprite(cutout - 153, -140, folder + 'char-select-bg'),
      atlasSprite(cutout, 0, folder + 'crowd'),
      atlasSprite(cutout - 2, 1, folder + 'char-select-stage'),
      pictureSprite(cutout - 212, -99, folder + 'curtains'),
      pictureSprite(cutout + 800, 250, folder + 'char-light'),
      pictureSprite(cutout + 180, 240, folder + 'char-light')
    ];
    for (piece in pieces)
    {
      if (piece != null) backdrop.add(piece);
    }

    var speakers = atlasSprite(cutout - 10, 0, folder + 'speakers', false);
    if (speakers != null)
    {
      speakers.scale.set(1.05, 1.05);
      foreground.add(speakers);
    }
    var blur = pictureSprite(cutout - 125, 170, folder + 'foreground-blur');
    if (blur != null)
    {
      blur.blend = BlendMode.MULTIPLY;
      foreground.add(blur);
    }
  }

  static function dropId(d:DropDown):String
  {
    return d.value?.id ?? '';
  }

  function makeCharacter(playerId:String, type:CharacterSelectType):Null<CharSelectCharacter>
  {
    var data = CharSelectCharacter.getCharacterData(playerId, type);
    if (data == null) return null;

    var created:Null<CharSelectCharacter> = null;
    try
    {
      created = data.scriptClass != null ? CharSelectCharacter.scriptInit(data.scriptClass, playerId, 0, 0, type, data, false) : new CharSelectCharacter(playerId, 0, 0,
        type, data, false);
    }
    catch (error:Dynamic)
    {
      setStatus('Could not load the ${type == CharacterSelectType.GF ? 'girlfriend' : 'player'} of $playerId: $error');
    }
    if (created != null) created.cameras = [previewCam];
    return created;
  }

  function loadCharacter(id:String):Void
  {
    currentId = id;
    for (sprite in [gfSprite, playerSprite])
    {
      if (sprite == null) continue;
      characterLayer.remove(sprite, true);
      sprite.destroy();
    }

    gfSprite = makeCharacter(id, GF);
    playerSprite = makeCharacter(id, PLAYER);
    if (gfSprite != null) characterLayer.add(gfSprite);
    if (playerSprite != null) characterLayer.add(playerSprite);

    refreshing = true;
    playerX.pos = playerSprite?.globalOffsets[0] ?? 0;
    playerY.pos = playerSprite?.globalOffsets[1] ?? 0;
    gfX.pos = gfSprite?.globalOffsets[0] ?? 0;
    gfY.pos = gfSprite?.globalOffsets[1] ?? 0;
    refreshing = false;

    fillAnimations();
    dirty = false;
    if (playerSprite == null) setStatus('$id has no Character Select data, so there is nothing to show.');
    else
      setStatus('Loaded $id. Change the offsets on the right, then use File > Save As.');
  }

  function fillAnimations():Void
  {
    var names:Array<String> = [];
    for (name in ANIMATIONS)
    {
      if (playerSprite != null && playerSprite.hasAnimation(name)) names.push(name);
    }
    refreshing = true;
    animPicker.dataSource.clear();
    for (name in names) animPicker.dataSource.add({text: name, id: name});
    if (names.length > 0) animPicker.selectedIndex = Std.int(Math.max(0, names.indexOf('idle')));
    refreshing = false;
  }

  function playSelectedAnimation():Void
  {
    var name = dropId(animPicker);
    if (name == '') return;
    for (sprite in [playerSprite, gfSprite]) if (sprite != null && !sprite.exists) sprite.revive();
    if (playerSprite != null && playerSprite.hasAnimation(name)) playerSprite.playAnimation(name, true);
    if (gfSprite != null && gfSprite.hasAnimation(name)) gfSprite.playAnimation(name, true);
  }

  function applyOffsets():Void
  {
    if (refreshing) return;
    if (playerSprite != null) playerSprite.globalOffsets = [playerX.pos, playerY.pos];
    if (gfSprite != null) gfSprite.globalOffsets = [gfX.pos, gfY.pos];
    dirty = true;
    status.text = 'Unsaved changes';
  }

  function resetOffsets():Void
  {
    playerX.pos = 0;
    playerY.pos = 0;
    gfX.pos = 0;
    gfY.pos = 0;
    applyOffsets();
  }

  static function writeOffsets(node:Dynamic, offsets:Array<Float>):Void
  {
    var hasData:Bool = node.characterData != null;
    if (!hasData && offsets[0] == 0 && offsets[1] == 0) return;
    if (!hasData) node.characterData = {};
    if (node.characterData.assetPath == null && node.assetPath != null && node.assetPath != '') node.characterData.assetPath = node.assetPath;
    node.characterData.offsets = offsets;
  }

  function save():Void
  {
    if (playerSprite == null)
    {
      setStatus('There is nothing to save for this character.');
      return;
    }
    #if sys
    var json:Dynamic = Json.parse(RegistryData.loadEntryData(currentId, '', REGISTRY_PATH, true).contents);
    if (json.charSelect == null) json.charSelect = {};
    writeOffsets(json.charSelect, [playerX.pos, playerY.pos]);
    if (gfSprite != null)
    {
      if (json.charSelect.gf == null) json.charSelect.gf = {};
      writeOffsets(json.charSelect.gf, [gfX.pos, gfY.pos]);
    }
    var bytes = Bytes.ofString(Json.stringify(json, null, '  '));
    var id:String = currentId;
    FileUtil.saveFile('Save playable character', bytes, null, path ->
    {
      dirty = false;
      setStatus('Saved to $path. Put it at <mod>/$REGISTRY_PATH$id/$id.json to use it in game.');
    }, () -> setStatus('Save cancelled.'), '$id.json', e -> setStatus('Save failed: $e'));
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
    Dialogs.messageBox('You have unsaved changes.\n\nDiscard them?', 'Char Select Editor', MessageBoxType.TYPE_YESNO, true, result ->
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

    if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justPressed.BACK #end) confirmDiscard(leave);
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) save();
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
    super.destroy();
  }
}
#end
