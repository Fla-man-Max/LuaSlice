package funkin.ui.debug.dialogue;

#if (FEATURE_HAXEUI && (windows || android))
import flixel.FlxCamera;
import funkin.data.dialogue.ConversationRegistry;
import funkin.data.dialogue.DialogueBoxRegistry;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.compat.RegistryData;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.cutscene.dialogue.Conversation;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import haxe.Json;
import haxe.io.Bytes;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextArea;
import haxe.ui.components.TextField;
import haxe.ui.containers.Box;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Screen;

@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/dialogue-editor/main-view.xml'))
class DialogueEditorState extends UIState
{
  static final CONVERSATION_PATH:String = 'gameplay/dialogue/conversations/';
  static final MAX_UNDO:Int = 100;

  var menubar:MenuBar;
  var menuNew:MenuItem;
  var menuSave:MenuItem;
  var menuExit:MenuItem;
  var menuUndo:MenuItem;
  var menuRedo:MenuItem;
  var menuAddLine:MenuItem;
  var menuDupLine:MenuItem;
  var menuDelLine:MenuItem;
  var menuUpLine:MenuItem;
  var menuDownLine:MenuItem;
  var menuValidate:MenuItem;
  var menuPreview:MenuItem;
  var mainArea:HBox;
  var lineListBox:VBox;
  var speakerDrop:DropDown;
  var speakerAnim:DropDown;
  var boxDrop:DropDown;
  var boxAnim:DropDown;
  var lineText:TextArea;
  var speedStepper:NumberStepper;
  var soundsField:TextField;
  var autoAdvance:CheckBox;
  var loadPicker:DropDown;
  var loadButton:Button;
  var convId:TextField;
  var backdropColor:TextField;
  var backdropFade:NumberStepper;
  var musicAsset:TextField;
  var previewBar:HBox;
  var advanceButton:Button;
  var stopButton:Button;
  var status:Label;
  var bottomBar:Box;

  var camGame:FunkinCamera;
  var camHUD:FlxCamera;
  var data:Dynamic = null;
  var id:String = '';
  var dirty:Bool = false;
  var selected:Int = 0;
  var undoStack:Array<String> = [];
  var redoStack:Array<String> = [];
  var lastEditKey:String = '';
  var refreshing:Bool = false;
  var conversation:Null<Conversation>;

  override public function create():Void
  {
    FlxG.sound.music?.stop();
    camGame = new FunkinCamera();
    camGame.bgColor = 0xFF181919;
    camHUD = new FlxCamera();
    camHUD.bgColor.alpha = 0;
    FlxG.cameras.reset(camGame);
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

    var ids = ConversationRegistry.instance.listEntryIds();
    ids.sort(Reflect.compare);
    for (conv in ids) loadPicker.dataSource.add({text: conv, id: conv});

    wire();
    newConversation();
    setStatus('Pick a conversation in the Conversation panel (Open, then Load Selected), or edit the new one.');
  }

  function wire():Void
  {
    menuNew.onClick = _ -> confirmDiscard(newConversation);
    menuSave.onClick = _ -> save();
    menuExit.onClick = _ -> confirmDiscard(leave);
    menuUndo.onClick = _ -> undo();
    menuRedo.onClick = _ -> redo();
    menuAddLine.onClick = _ -> addEntry();
    menuDupLine.onClick = _ -> duplicateEntry();
    menuDelLine.onClick = _ -> deleteEntry();
    menuUpLine.onClick = _ -> moveEntry(-1);
    menuDownLine.onClick = _ -> moveEntry(1);
    menuValidate.onClick = _ -> report(validate());
    menuPreview.onClick = _ -> startPreview();
    loadButton.onClick = _ -> confirmDiscard(() -> load(dropId(loadPicker)));
    advanceButton.onClick = _ -> conversation?.advanceConversation();
    stopButton.onClick = _ -> stopPreview();

    speakerDrop.onChange = _ ->
    {
      change('speaker$selected', entry().speaker, dropId(speakerDrop), v -> entry().speaker = v);
      if (!refreshing) fillAnimations();
    };
    boxDrop.onChange = _ ->
    {
      change('box$selected', entry().box, dropId(boxDrop), v -> entry().box = v);
      if (!refreshing) fillAnimations();
    };
    speakerAnim.onChange = _ -> change('sanim$selected', entry().speakerAnimation ?? '', dropId(speakerAnim), v -> entry().speakerAnimation = v);
    boxAnim.onChange = _ -> change('banim$selected', entry().boxAnimation ?? '', dropId(boxAnim), v -> entry().boxAnimation = v);
    lineText.onChange = _ ->
    {
      var lines = lineText.text.split('\n').filter(s -> s != '');
      change('text$selected', textOf(entry()), lines.join('\n'), _ -> entry().text = lines);
    };
    speedStepper.onChange = _ ->
    {
      var v:Float = speedStepper.pos;
      change('speed$selected', entry().speed ?? 1.0, v, _ -> entry().speed = v);
    };
    soundsField.onChange = _ ->
    {
      var list = soundsField.text.split(',').map(s -> StringTools.trim(s)).filter(s -> s != '');
      change('sounds$selected', soundsOf(entry()), list.join(','), _ ->
      {
        if (list.length > 0) entry().sounds = list;
        else Reflect.deleteField(entry(), 'sounds');
      });
    };
    autoAdvance.onChange = _ -> change('', entry().autoAdvance == true, autoAdvance.selected, v -> entry().autoAdvance = v);
    convId.onChange = _ -> change('id', id, convId.text, v -> id = v);
    backdropColor.onChange = _ -> change('bcolor', data.backdrop.color ?? '', backdropColor.text, v -> data.backdrop.color = v);
    backdropFade.onChange = _ ->
    {
      var v:Float = backdropFade.pos;
      change('bfade', data.backdrop.fadeTime ?? 0.0, v, _ -> data.backdrop.fadeTime = v);
    };
    musicAsset.onChange = _ -> change('music', data.music?.asset ?? '', musicAsset.text, v ->
    {
      if (v == '') Reflect.deleteField(data, 'music');
      else if (data.music == null) data.music = {asset: v, fadeTime: 0.0, looped: true};
      else data.music.asset = v;
    });
  }

  function change(key:String, current:Dynamic, value:Dynamic, apply:Dynamic->Void):Void
  {
    if (refreshing || data == null || current == value) return;
    snapshot(key);
    apply(value);
    updateListLabel();
  }

  static function dropId(d:DropDown):String
  {
    return d.value?.id ?? '';
  }

  static function textOf(e:Dynamic):String
  {
    return (e.text is Array) ? (e.text : Array<Dynamic>).join('\n') : '';
  }

  static function soundsOf(e:Dynamic):String
  {
    return (e.sounds is Array) ? (e.sounds : Array<Dynamic>).join(',') : '';
  }

  function entries():Array<Dynamic>
  {
    return data.dialogue;
  }

  function entry():Dynamic
  {
    return entries()[selected] ?? {};
  }

  function newConversation():Void
  {
    id = 'new-conversation';
    data = {
      version: '1.0.0',
      backdrop: {type: 'solid', color: '#BFB3DFD8', fadeTime: 0.0},
      outro: {type: 'fade', fadeTime: 1.0},
      dialogue: [newEntry()]
    };
    selected = 0;
    resetHistory();
    refreshAll();
  }

  static function newEntry():Dynamic
  {
    return {
      speaker: '',
      speakerAnimation: '',
      box: '',
      boxAnimation: '',
      text: ['...']
    };
  }

  function load(convName:String):Void
  {
    if (convName == '') return setStatus('Choose a conversation first.');
    try
    {
      var contents = RegistryData.loadEntryData(convName, '', CONVERSATION_PATH, true).contents;
      var parsed:Dynamic = Json.parse(contents);
      if (!(parsed.dialogue is Array) || (parsed.dialogue : Array<Dynamic>).length == 0) throw 'missing "dialogue" lines';
      if (parsed.backdrop == null) parsed.backdrop = {type: 'solid', color: '#00000000', fadeTime: 0.0};
      data = parsed;
      id = convName;
      selected = 0;
      resetHistory();
      refreshAll();
      setStatus('Loaded $convName.');
    }
    catch (e)
    {
      setStatus('Could not load $convName: $e');
    }
  }

  function save():Void
  {
    var problems = validate();
    if (problems.length > 0)
    {
      report(problems);
      return;
    }
    #if sys
    var bytes = Bytes.ofString(Json.stringify(data, null, '  '));
    FileUtil.saveFile('Save conversation', bytes, null, path ->
    {
      dirty = false;
      setStatus('Saved to $path. Put it at <mod>/$CONVERSATION_PATH$id/$id.json to use it in game.');
    }, () -> setStatus('Save cancelled.'), '$id.json', e -> setStatus('Save failed: $e'));
    #else
    setStatus('Saving is not supported on this platform.');
    #end
  }

  function validate():Array<String>
  {
    var problems:Array<String> = [];
    var list = entries();
    if (list.length == 0) problems.push('The conversation has no lines.');
    for (i => e in list)
    {
      var n = i + 1;
      if (!SpeakerRegistry.instance.hasEntry(e.speaker)) problems.push('Line $n: unknown speaker "${e.speaker}".');
      if (!DialogueBoxRegistry.instance.hasEntry(e.box)) problems.push('Line $n: unknown dialogue box "${e.box}".');
      if (!(e.text is Array) || (e.text : Array<Dynamic>).length == 0) problems.push('Line $n: no text.');
    }
    if (problems.length == 0)
    {
      try
      {
        if (ConversationRegistry.instance.parseEntryDataRaw(Json.stringify(data), id) == null) problems.push('The engine rejected this data (see log).');
      }
      catch (e)
      {
        problems.push('Parse error: $e');
      }
    }
    return problems;
  }

  function report(problems:Array<String>):Void
  {
    setStatus(problems.length == 0 ? 'Valid.' : problems[0] + (problems.length > 1 ? ' (+${problems.length - 1} more)' : ''));
  }

  function resetHistory():Void
  {
    undoStack = [];
    redoStack = [];
    lastEditKey = '';
    dirty = false;
  }

  function snapshot(key:String):Void
  {
    if (key != '' && key == lastEditKey) return;
    lastEditKey = key;
    undoStack.push(Json.stringify(data));
    if (undoStack.length > MAX_UNDO) undoStack.shift();
    redoStack = [];
    dirty = true;
  }

  function undo():Void
  {
    if (undoStack.length == 0) return;
    redoStack.push(Json.stringify(data));
    data = Json.parse(undoStack.pop());
    afterHistory();
  }

  function redo():Void
  {
    if (redoStack.length == 0) return;
    undoStack.push(Json.stringify(data));
    data = Json.parse(redoStack.pop());
    afterHistory();
  }

  function afterHistory():Void
  {
    lastEditKey = '';
    dirty = true;
    selected = Std.int(Math.max(0, Math.min(selected, entries().length - 1)));
    refreshAll();
  }

  function addEntry():Void
  {
    snapshot('');
    entries().insert(selected + 1, newEntry());
    selected++;
    refreshAll();
  }

  function duplicateEntry():Void
  {
    snapshot('');
    entries().insert(selected + 1, Json.parse(Json.stringify(entry())));
    selected++;
    refreshAll();
  }

  function deleteEntry():Void
  {
    if (entries().length <= 1) return setStatus('A conversation needs at least one line.');
    snapshot('');
    entries().splice(selected, 1);
    selected = Std.int(Math.min(selected, entries().length - 1));
    refreshAll();
  }

  function moveEntry(dir:Int):Void
  {
    var to = selected + dir;
    if (to < 0 || to >= entries().length) return;
    snapshot('');
    var e = entries().splice(selected, 1)[0];
    entries().insert(to, e);
    selected = to;
    refreshAll();
  }

  function lineTitle(i:Int):String
  {
    var e = entries()[i];
    var first:String = (e.text is Array && (e.text : Array<Dynamic>).length > 0) ? Std.string(e.text[0]) : '';
    return '${i + 1}. ${e.speaker}: ${first.length > 22 ? first.substr(0, 22) + '...' : first}';
  }

  function refreshAll():Void
  {
    refreshing = true;
    lineListBox.removeAllComponents();
    for (i in 0...entries().length)
    {
      var b = new Button();
      b.text = lineTitle(i);
      b.percentWidth = 100;
      b.toggle = true;
      b.selected = i == selected;
      var index = i;
      b.onClick = _ ->
      {
        selected = index;
        lastEditKey = '';
        refreshAll();
      };
      lineListBox.addComponent(b);
    }

    var e = entry();
    var speakers = SpeakerRegistry.instance.listEntryIds();
    var boxes = DialogueBoxRegistry.instance.listEntryIds();
    speakers.sort(Reflect.compare);
    boxes.sort(Reflect.compare);
    fillDropdown(speakerDrop, speakers, e.speaker ?? '');
    fillDropdown(boxDrop, boxes, e.box ?? '');
    fillAnimations();
    lineText.text = textOf(e);
    speedStepper.pos = e.speed ?? 1.0;
    soundsField.text = soundsOf(e);
    autoAdvance.selected = e.autoAdvance == true;
    convId.text = id;
    backdropColor.text = data.backdrop.color ?? '';
    backdropFade.pos = data.backdrop.fadeTime ?? 0.0;
    musicAsset.text = data.music?.asset ?? '';
    refreshing = false;
  }

  function fillAnimations():Void
  {
    var e = entry();
    var was = refreshing;
    refreshing = true;
    fillDropdown(speakerAnim, [''].concat(animationNames('gameplay/dialogue/speakers/', e.speaker ?? '')), e.speakerAnimation ?? '');
    fillDropdown(boxAnim, [''].concat(animationNames('gameplay/dialogue/boxes/', e.box ?? '')), e.boxAnimation ?? '');
    refreshing = was;
  }

  static function animationNames(registryPath:String, entryId:String):Array<String>
  {
    if (entryId == '') return [];
    try
    {
      var json:Dynamic = Json.parse(RegistryData.loadEntryData(entryId, '', registryPath, true).contents);
      return [for (a in (json.animations : Array<Dynamic>)) Std.string(a.name)];
    }
    catch (e)
    {
      return [];
    }
  }

  static function fillDropdown(d:DropDown, values:Array<String>, current:String):Void
  {
    var all = values.contains(current) ? values : [current].concat(values);
    d.dataSource.clear();
    for (v in all) d.dataSource.add({text: v == '' ? '(none)' : v, id: v});
    d.selectedIndex = all.indexOf(current);
  }

  function updateListLabel():Void
  {
    var b:Null<Button> = cast lineListBox.getComponentAt(selected);
    if (b != null) b.text = lineTitle(selected);
  }

  function setStatus(text:String):Void
  {
    funkin.ui.debug.EditorFeedback.notify(text);
    status.text = dirty ? 'Unsaved changes' : '';
  }

  function startPreview():Void
  {
    if (conversation != null) return;
    var problems = validate();
    if (problems.length > 0) return report(problems);
    var baseId = ConversationRegistry.instance.listEntryIds()[0];
    if (baseId == null) return setStatus('No registered conversation to build the preview from.');
    try
    {
      var parsed = ConversationRegistry.instance.parseEntryDataRaw(Json.stringify(data), id);
      conversation = new Conversation(baseId);
      Reflect.setField(conversation, "_data", parsed);
    }
    catch (e)
    {
      conversation = null;
      return setStatus('Could not create the preview: $e');
    }
    if (!conversation.alive) conversation.revive();
    conversation.zIndex = 1000;
    add(conversation);
    var event:ScriptEvent = ScriptEvent.get(CREATE, false);
    ScriptEventDispatcher.callEvent(conversation, event);
    event.finish();
    conversation.storyOnly = false;
    conversation.allowInCharting = true;
    conversation.startCutscene();
    mainArea.hidden = true;
    previewBar.hidden = false;
    bottomBar.hidden = true;
    setStatus('Previewing your current edits.');
  }

  function stopPreview():Void
  {
    if (conversation == null) return;
    conversation.kill();
    remove(conversation);
    conversation = null;
    FlxG.sound.music?.stop();
    mainArea.hidden = false;
    previewBar.hidden = true;
    bottomBar.hidden = false;
  }

  function confirmDiscard(then:Void->Void):Void
  {
    if (!dirty)
    {
      then();
      return;
    }
    Dialogs.messageBox('You have unsaved changes.\n\nDiscard them?', 'Dialogue Editor', MessageBoxType.TYPE_YESNO, true, result ->
    {
      if (result == DialogButton.YES) then();
    });
  }

  function leave():Void
  {
    camGame.bgColor = 0xFF000000;
    stopPreview();
    Cursor.hide();
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
  }

  override public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    if (conversation != null) ScriptEventDispatcher.callEvent(conversation, event);
    super.dispatchEvent(event, finish);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    funkin.ui.debug.EditorFeedback.clickSounds();
    if (conversation != null && FlxG.keys.justPressed.ENTER) conversation.advanceConversation();
    if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justPressed.BACK #end)
    {
      if (conversation != null) stopPreview();
      else confirmDiscard(leave);
    }
    if (conversation == null && FlxG.keys.pressed.CONTROL)
    {
      if (FlxG.keys.justPressed.Z) undo();
      else if (FlxG.keys.justPressed.Y) redo();
      else if (FlxG.keys.justPressed.S) save();
      else if (FlxG.keys.justPressed.N) confirmDiscard(newConversation);
    }
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (root == null) return;
    root.width = FlxG.width;
    root.height = FlxG.height;
  }

  override public function destroy():Void
  {
    stopPreview();
    funkin.ui.debug.EditorFeedback.teardown();
    camGame.bgColor = 0xFF000000;
    super.destroy();
  }
}
#end
