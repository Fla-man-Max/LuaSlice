package funkin.ui.debug.notestyle;

#if (FEATURE_HAXEUI && (windows || android))
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.input.keyboard.FlxKey;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.util.FlxTimer;
import funkin.data.song.SongData.SongNoteData;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.compat.RegistryData;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.notes.SustainTrail;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.ui.debug.notestyle.NoteStyleFiles;
import funkin.ui.options.OptionsState;
import funkin.ui.transition.Transition;
import haxe.Json;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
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
import haxe.ui.focus.FocusManager;

typedef StepGroup =
{
  var section:String;
  var scale:Null<NumberStepper>;
  var x:NumberStepper;
  var y:NumberStepper;
}

@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/notestyle-editor/main-view.xml'))
@:access(funkin.play.notes.notestyle.NoteStyle)
class NoteStyleEditorState extends UIState
{
  static final REGISTRY_PATH:String = 'gameplay/notestyles/';
  static final PRESS_KEYS:Array<FlxKey> = [FlxKey.D, FlxKey.F, FlxKey.J, FlxKey.K];
  static final HISTORY_LIMIT:Int = 100;

  var menubar:MenuBar;
  var menuSave:MenuItem;
  var menuReload:MenuItem;
  var menuExit:MenuItem;
  var menuUndo:MenuItem;
  var menuRedo:MenuItem;
  var stylePicker:DropDown;
  var destPicker:DropDown;
  var playerPicker:DropDown;
  var opponentPicker:DropDown;
  var nameField:TextField;
  var btnSave:Button;
  var btnSplash:Button;
  var btnCover:Button;
  var strumScale:NumberStepper;
  var strumX:NumberStepper;
  var strumY:NumberStepper;
  var splashScale:NumberStepper;
  var splashX:NumberStepper;
  var splashY:NumberStepper;
  var coverX:NumberStepper;
  var coverY:NumberStepper;
  var coverEndX:NumberStepper;
  var coverEndY:NumberStepper;
  var previewArea:Box;
  var status:Label;
  var bottomBar:Box;

  var camGame:FunkinCamera;
  var previewCam:FlxCamera;
  var camHUD:FlxCamera;
  var strumline:Null<Strumline>;
  var hint:Null<FlxText>;
  var mouseArrow:Int = -1;
  var groups:Array<StepGroup> = [];
  var destinations:Array<NoteStyleDestination> = [];
  var style:Null<NoteStyle>;
  var raw:Dynamic = null;
  var currentId:String = '';
  var dirty:Bool = false;
  var refreshing:Bool = false;
  var lastPreviewRect:String = '';
  var history:Array<String> = [];
  var historyIndex:Int = -1;
  var coverHolds:Array<SustainTrail> = [];

  override public function create():Void
  {
    FlxG.sound.music?.stop();
    camGame = new FunkinCamera();
    camGame.bgColor = 0xFF181919;
    previewCam = new FlxCamera(0, 0, 640, 360);
    previewCam.bgColor = 0xFF2B2B33;
    camHUD = new FlxCamera();
    camHUD.bgColor.alpha = 0;
    FlxG.cameras.reset(camGame);
    FlxG.cameras.add(previewCam, true);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.setDefaultDrawTarget(camGame, false);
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

    groups = [
      {section: 'noteStrumline', scale: strumScale, x: strumX, y: strumY},
      {section: 'noteSplash', scale: splashScale, x: splashX, y: splashY},
      {section: 'holdNoteCover', scale: null, x: coverX, y: coverY}
    ];

    hint = new FlxText(0, 24, FlxG.width, 'Hover here and press D F J K, or click an arrow.');
    hint.setFormat(funkin.assets.Paths.font('ui/fonts/Inconsolata Bold', 'ttf'), 26, 0xFFD2D2D8, FlxTextAlign.CENTER);
    add(hint);

    var ids:Array<String> = NoteStyleFiles.listStyleIds();
    for (id in ids) stylePicker.dataSource.add({text: id, id: id});
    for (picker in [playerPicker, opponentPicker])
    {
      picker.dataSource.add({text: '(same style)', id: ''});
      for (id in ids) picker.dataSource.add({text: id, id: id});
    }

    wire();

    if (ids.length > 0)
    {
      var first:String = ids.contains('funkin') ? 'funkin' : ids[0];
      refreshing = true;
      stylePicker.selectedIndex = ids.indexOf(first);
      refreshing = false;
      loadStyle(first);
    }
    else
      setStatus('No note styles were found.');
  }

  function wire():Void
  {
    menuSave.onClick = _ -> save();
    menuReload.onClick = _ -> confirmDiscard(() -> loadStyle(currentId));
    menuExit.onClick = _ -> confirmDiscard(leave);
    menuUndo.onClick = _ -> undo();
    menuRedo.onClick = _ -> redo();
    btnSave.onClick = _ -> save();
    btnSplash.onClick = _ -> playSplashes();
    btnCover.onClick = _ -> playCovers();
    playerPicker.onChange = _ -> applySide('playerStyle', playerPicker);
    opponentPicker.onChange = _ -> applySide('opponentStyle', opponentPicker);

    stylePicker.onChange = _ ->
    {
      if (refreshing) return;
      var id:String = dropId(stylePicker);
      if (id == '' || id == currentId) return;
      confirmDiscard(() -> loadStyle(id), () ->
      {
        refreshing = true;
        for (index in 0...stylePicker.dataSource.size)
        {
          if (stylePicker.dataSource.get(index).id == currentId) stylePicker.selectedIndex = index;
        }
        refreshing = false;
      });
    };

    for (group in groups)
    {
      if (group.scale != null) group.scale.onChange = _ -> applyEdits();
      group.x.onChange = _ -> applyEdits();
      group.y.onChange = _ -> applyEdits();
    }
    coverEndX.onChange = _ -> applyEdits();
    coverEndY.onChange = _ -> applyEdits();
  }

  static function dropId(d:DropDown):String
  {
    return d.value?.id ?? '';
  }

  function section(name:String):Dynamic
  {
    if (raw == null) return null;
    var assets:Dynamic = Reflect.field(raw, 'assets');
    if (assets == null) return null;
    return Reflect.field(assets, name);
  }

  function typedSection(name:String):Dynamic
  {
    if (style == null || style._data.assets == null) return null;
    return Reflect.field(style._data.assets, name);
  }

  function loadStyle(id:String):Void
  {
    try
    {
      var file = RegistryData.loadEntryData(id, '', REGISTRY_PATH, true);
      raw = Json.parse(file.contents);
      style = new NoteStyle(id);
    }
    catch (error:Dynamic)
    {
      setStatus('Could not load $id: $error');
      return;
    }

    currentId = id;
    history = [];
    historyIndex = -1;
    snapshot();

    destinations = NoteStyleFiles.destinations();
    var wanted:String = NoteStyleFiles.modWithStyle(id) ?? NoteStyleFiles.myModRoot();
    refreshing = true;
    destPicker.dataSource.clear();
    var selectedIndex:Int = 0;
    for (index in 0...destinations.length)
    {
      destPicker.dataSource.add({text: destinations[index].label, id: Std.string(index)});
      if (destinations[index].root == wanted) selectedIndex = index;
    }
    destPicker.selectedIndex = selectedIndex;
    nameField.text = id;
    refreshing = false;

    fillControls();
    buildPreview();
    dirty = false;
    setStatus('Loaded $id. Change the numbers on the right, then use File > Save.');
  }

  function fillControls():Void
  {
    if (style == null) return;
    refreshing = true;

    setGroup(0, style.getStrumlineScale(), style.getStrumlineOffsets());
    setGroup(1, style.getSplashScale(), style.getSplashOffsets());
    setGroup(2, 1.0, style.getHoldCoverOffsets());

    var cover:Dynamic = section('holdNoteCover');
    var coverEditable:Bool = cover != null && Reflect.field(cover, 'data') != null;
    var endOffsets:Array<Float> = style.getHoldCoverEndOffsets();
    coverEndX.pos = endOffsets[0];
    coverEndY.pos = endOffsets[1];
    coverEndX.disabled = !coverEditable;
    coverEndY.disabled = !coverEditable;

    selectSide(playerPicker, Reflect.field(raw, 'playerStyle'));
    selectSide(opponentPicker, Reflect.field(raw, 'opponentStyle'));

    refreshing = false;
  }

  function selectSide(picker:DropDown, value:Null<String>):Void
  {
    var wanted:String = value ?? '';
    var found:Int = 0;
    for (index in 0...picker.dataSource.size)
    {
      if (picker.dataSource.get(index).id == wanted) found = index;
    }
    picker.selectedIndex = found;
  }

  function applySide(field:String, picker:DropDown):Void
  {
    if (refreshing || style == null) return;
    var id:String = dropId(picker);
    if (id == '' || id == currentId)
    {
      Reflect.deleteField(raw, field);
      Reflect.setField(style._data, field, null);
    }
    else
    {
      Reflect.setField(raw, field, id);
      Reflect.setField(style._data, field, id);
    }
    markChanged();
  }

  function setGroup(index:Int, scale:Float, offsets:Array<Float>):Void
  {
    var group:StepGroup = groups[index];
    var editable:Bool = section(group.section) != null;
    if (group.scale != null)
    {
      group.scale.pos = scale;
      group.scale.disabled = !editable;
    }
    group.x.pos = offsets[0];
    group.y.pos = offsets[1];
    group.x.disabled = !editable;
    group.y.disabled = !editable;
  }

  function applyEdits():Void
  {
    if (refreshing || style == null) return;

    for (group in groups)
    {
      var rawSection:Dynamic = section(group.section);
      if (rawSection == null) continue;
      var typed:Dynamic = typedSection(group.section);
      Reflect.setField(rawSection, 'offsets', [group.x.pos, group.y.pos]);
      if (typed != null) Reflect.setField(typed, 'offsets', [group.x.pos, group.y.pos]);
      if (group.scale != null)
      {
        Reflect.setField(rawSection, 'scale', group.scale.pos);
        if (typed != null) Reflect.setField(typed, 'scale', group.scale.pos);
      }
    }

    var coverRaw:Dynamic = section('holdNoteCover');
    if (coverRaw != null && Reflect.field(coverRaw, 'data') != null)
    {
      Reflect.setField(Reflect.field(coverRaw, 'data'), 'endOffsets', [coverEndX.pos, coverEndY.pos]);
      var coverTyped:Dynamic = typedSection('holdNoteCover');
      if (coverTyped != null && Reflect.field(coverTyped, 'data') != null) Reflect.setField(Reflect.field(coverTyped, 'data'), 'endOffsets', [coverEndX.pos, coverEndY.pos]);
    }

    markChanged();
    buildPreview();
  }

  function markChanged():Void
  {
    dirty = true;
    snapshot();
    status.text = 'Unsaved changes';
  }

  function snapshot():Void
  {
    var text:String = Json.stringify(raw);
    if (historyIndex >= 0 && history[historyIndex] == text) return;
    history = history.slice(0, historyIndex + 1);
    history.push(text);
    historyIndex = history.length - 1;
    if (history.length > HISTORY_LIMIT)
    {
      history.shift();
      historyIndex--;
    }
  }

  function undo():Void
  {
    if (historyIndex > 0) restore(historyIndex - 1);
  }

  function redo():Void
  {
    if (historyIndex < history.length - 1) restore(historyIndex + 1);
  }

  function restore(index:Int):Void
  {
    raw = Json.parse(history[index]);
    historyIndex = index;
    for (group in groups)
    {
      var rawSection:Dynamic = section(group.section);
      var typed:Dynamic = typedSection(group.section);
      if (rawSection == null || typed == null) continue;
      Reflect.setField(typed, 'offsets', Reflect.field(rawSection, 'offsets'));
      Reflect.setField(typed, 'scale', Reflect.field(rawSection, 'scale') ?? 1.0);
    }
    var coverRaw:Dynamic = section('holdNoteCover');
    var coverTyped:Dynamic = typedSection('holdNoteCover');
    if (coverRaw != null && coverTyped != null && Reflect.field(coverRaw, 'data') != null && Reflect.field(coverTyped, 'data') != null)
    {
      Reflect.setField(Reflect.field(coverTyped, 'data'), 'endOffsets', Reflect.field(Reflect.field(coverRaw, 'data'), 'endOffsets'));
    }
    Reflect.setField(style._data, 'playerStyle', Reflect.field(raw, 'playerStyle'));
    Reflect.setField(style._data, 'opponentStyle', Reflect.field(raw, 'opponentStyle'));
    fillControls();
    buildPreview();
    dirty = true;
    status.text = 'Unsaved changes';
  }

  function clearPreview():Void
  {
    for (hold in coverHolds)
    {
      if (hold != null) hold.kill();
    }
    coverHolds = [];
    if (strumline != null)
    {
      remove(strumline, true);
      strumline.destroy();
      strumline = null;
    }
  }

  function buildPreview():Void
  {
    if (style == null) return;
    clearPreview();
    try
    {
      strumline = new Strumline(style, true);
      strumline.x = (FlxG.width - Strumline.NOTE_SPACING * 4) / 2;
      strumline.y = 300;
      add(strumline);
    }
    catch (error:Dynamic)
    {
      setStatus('Could not draw the preview: $error');
    }
  }

  function playSplashes():Void
  {
    if (strumline == null) return;
    for (direction in 0...4)
    {
      strumline.playConfirm(direction);
      strumline.playNoteSplash(direction);
    }
  }

  function playCovers():Void
  {
    if (strumline == null) return;
    for (hold in coverHolds)
    {
      if (hold != null) hold.kill();
    }
    coverHolds = [];
    for (direction in 0...4)
    {
      var hold:SustainTrail = strumline.buildHoldNoteSprite(new SongNoteData(0, direction, 600));
      if (hold == null) continue;
      coverHolds.push(hold);
      strumline.playNoteHoldCover(hold);
      strumline.playConfirm(direction);
    }
    var current:Strumline = strumline;
    var holds:Array<SustainTrail> = coverHolds;
    new FlxTimer().start(1.3, _ ->
    {
      if (strumline != current) return;
      for (hold in holds)
      {
        if (hold != null && hold.cover != null) hold.cover.playEnd();
      }
      for (direction in 0...4) current.playStatic(direction);
    });
  }

  function save():Void
  {
    if (style == null || raw == null)
    {
      setStatus('There is nothing to save.');
      return;
    }
    var destination:Null<NoteStyleDestination> = destinations[Std.parseInt(destPicker.value?.id ?? '0') ?? 0];
    if (destination == null)
    {
      setStatus('Pick where to save first.');
      return;
    }
    var id:String = NoteStyleFiles.cleanId(nameField.text);
    if (id == '')
    {
      setStatus('Type a style id first (letters, numbers, - and _).');
      return;
    }

    var write = function():Void
    {
      var problem:Null<String> = NoteStyleFiles.write(destination.root, id, raw);
      if (problem != null)
      {
        setStatus('Save failed: $problem');
        return;
      }
      dirty = false;
      var path:String = NoteStyleFiles.filePath(destination.root, id);
      if (destination.root == NoteStyleFiles.myModRoot()) setStatus('Saved to $path. Turn on "${NoteStyleFiles.MY_MOD}" in the Mod Menu to use it in game.');
      else
        setStatus('Saved to $path.');
    };

    if (!destination.isMod)
    {
      Dialogs.messageBox('This writes into the game assets folder:\n${NoteStyleFiles.filePath(destination.root, id)}\n\nA normal build can copy over it again. Continue?',
        'Note Style Editor', MessageBoxType.TYPE_YESNO, true, result ->
        {
          if (result == DialogButton.YES) write();
        });
    }
    else
      write();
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
    Dialogs.messageBox('You have unsaved changes.\n\nDiscard them?', 'Note Style Editor', MessageBoxType.TYPE_YESNO, true, result ->
    {
      if (result == DialogButton.YES) then();
      else if (otherwise != null) otherwise();
    });
  }

  function leave():Void
  {
    camGame.bgColor = 0xFF000000;
    Cursor.hide();
    OptionsState.requestedPage = funkin.ui.options.OptionsState.OptionsMenuPageName.Colors;
    Transition.switchState(() -> new OptionsState(), {
      transition: None,
      assetQuery: Transition.NO_ASSETS,
      shouldPurgeCache: false
    });
  }

  function typingInField():Bool
  {
    return Std.isOfType(FocusManager.instance.focus, TextField);
  }

  function updateKeys():Void
  {
    if (strumline == null) return;
    var typing:Bool = typingInField();
    for (direction in 0...4)
    {
      var key:FlxKey = PRESS_KEYS[direction];
      if (!typing && FlxG.keys.anyJustPressed([key])) pressArrow(direction, key);
      else if (FlxG.keys.anyJustReleased([key])) releaseArrow(direction, key);
    }

    if (pointerInPreview() && funkin.util.TouchUtil.justPressed)
    {
      var point:FlxPoint = funkin.util.TouchUtil.touch.getWorldPosition(previewCam);
      for (direction in 0...4)
      {
        if (strumline.getByDirection(direction).overlapsPoint(point))
        {
          mouseArrow = direction;
          pressArrow(direction, -1);
          break;
        }
      }
      point.put();
    }
    if (mouseArrow >= 0 && funkin.util.TouchUtil.justReleased)
    {
      releaseArrow(mouseArrow, -1);
      mouseArrow = -1;
    }
  }

  function pointerInPreview():Bool
  {
    var pointer = funkin.util.TouchUtil.touch;
    if (pointer == null) return false;
    return pointer.viewX >= previewArea.screenLeft
      && pointer.viewX <= previewArea.screenLeft + previewArea.width
      && pointer.viewY >= previewArea.screenTop
      && pointer.viewY <= previewArea.screenTop + previewArea.height;
  }

  function pressArrow(direction:Int, keyCode:Int):Void
  {
    if (strumline == null) return;
    strumline.pressKey(direction, keyCode);
    strumline.playConfirm(direction);
    strumline.playNoteSplash(direction);
  }

  function releaseArrow(direction:Int, keyCode:Int):Void
  {
    if (strumline == null) return;
    strumline.releaseKey(direction, keyCode);
    if (!strumline.isKeyHeld(direction) && !strumline.getByDirection(direction).isPlayingConfirm()) strumline.playStatic(direction);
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
    updateKeys();

    if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justPressed.BACK #end) confirmDiscard(leave);
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) save();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Z) undo();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Y) redo();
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
