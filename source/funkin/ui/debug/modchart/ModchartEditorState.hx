package funkin.ui.debug.modchart;

#if (FEATURE_HAXEUI && desktop)
import flixel.FlxCamera;
import flixel.input.keyboard.FlxKey;
import funkin.audio.FunkinSound;
import funkin.audio.VoicesGroup;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.play.song.Song;
import funkin.play.song.Song.SongDifficulty;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.DateUtil;
import funkin.util.FileUtil;
import funkin.util.HaxeUIFocusUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.Frame;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.core.Screen;
import haxe.ui.focus.FocusManager;
import luaslice.modchart.ModchartData;
import luaslice.modchart.ModchartData.ModchartEvent;
import luaslice.modchart.ModchartDocument;
import luaslice.modchart.ModchartLoader;
import luaslice.modchart.ModchartMod;
import luaslice.modchart.ModchartPlayfield;
import luaslice.modchart.ModchartTimeline;
import luaslice.modchart.ModchartTimelineView;

private enum DragMode
{
  Scrub;
  Move;
  Resize;
}

/**
 * Edits the modchart of a song while it plays.
 */
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/modchart-editor/main-view.xml'))
class ModchartEditorState extends UIState
{
  static final SIDEBAR_WIDTH:Int = 320;
  static final MENU_HEIGHT:Int = 35;
  static final BACKUPS_PATH:String = './backups/modcharts/';
  static final BACKUP_SECONDS:Float = 60;
  static final DEFAULT_SONG:String = 'bopeebo';

  /**
   * How far the mouse moves, in pixels, before a press becomes a drag.
   */
  static final DRAG_THRESHOLD:Float = 3;

  static final DOUBLE_CLICK_SECONDS:Float = 0.3;

  static final SNAP_NAMES:Array<String> = ['1 beat', '1/2 beat', '1/4 beat', '1/8 beat', '1/16 beat', 'Free'];
  static final SNAP_BEATS:Array<Float> = [1, 0.5, 0.25, 0.125, 0.0625, 0];

  static final STRUMLINE_NAMES:Array<String> = ['Both', 'Player', 'Opponent'];
  static final STRUMLINE_VALUES:Array<Int> = [ModchartData.BOTH, ModchartData.PLAYER, ModchartData.OPPONENT];

  static final LANE_NAMES:Array<String> = ['All lanes', 'Left (0)', 'Down (1)', 'Up (2)', 'Right (3)'];

  /**
   * In the order of `ModchartMod`.
   */
  static final MOD_HELP:Array<String> = [
    'Pixels to the right.',
    'Pixels down, also in downscroll.',
    'Depth in pixels. Positive is closer. Keep it below 800.',
    'Degrees clockwise.',
    '0.5 is 150% size, -0.5 is 50%.',
    '1 is invisible.',
    '1 moves the receptors across the screen and reverses the scroll.',
    '1 mirrors the strumline.',
    '1 swaps left with down and up with right.',
    'Sideways wave. 1 is full strength.',
    'Lanes bob up and down.',
    'Sideways kick on every beat.'
  ];

  static final CONTROLS:String = 'SPACE: play or pause.  LEFT / RIGHT: one beat (SHIFT: four).  HOME: back to the start.\n\n'
    + 'Click a block to select it, SHIFT-click to select more. Click again to pick a block hidden under it.\n'
    + 'Drag a block to move it, or its right end to change how long it takes.\n'
    + 'Double-click an empty place to add an event there. Right-click adds one too, or deletes a block.\n\n'
    + 'Drag the ruler to seek. Mouse wheel scrolls the timeline, CTRL + wheel zooms.\n\n'
    + 'Block colors: blue is both strumlines, green the player, red the opponent.';

  // From the XML.
  var menubar:MenuBar;
  var menuNew:MenuItem;
  var menuReload:MenuItem;
  var menuOpen:MenuItem;
  var menuSave:MenuItem;
  var menuSaveAs:MenuItem;
  var menuExit:MenuItem;
  var menuUndo:MenuItem;
  var menuRedo:MenuItem;
  var menuCopy:MenuItem;
  var menuPaste:MenuItem;
  var menuSelectAll:MenuItem;
  var menuDelete:MenuItem;
  var menuToggle:MenuItem;
  var menuHelp:MenuItem;
  var songDrop:DropDown;
  var variationDrop:DropDown;
  var difficultyDrop:DropDown;
  var loadButton:Button;
  var playButton:Button;
  var restartButton:Button;
  var snapDrop:DropDown;
  var positionLabel:Label;
  var eventFrame:Frame;
  var modDrop:DropDown;
  var beatStepper:NumberStepper;
  var durationStepper:NumberStepper;
  var valueStepper:NumberStepper;
  var easeDrop:DropDown;
  var strumlineDrop:DropDown;
  var laneDrop:DropDown;
  var addButton:Button;
  var deleteButton:Button;
  var modHelp:Label;
  var status:Label;

  var camGame:FunkinCamera;
  var camHUD:FlxCamera;
  var preview:ModchartEditorPreview;
  var timeline:ModchartEditorTimeline;

  var document:ModchartDocument = new ModchartDocument(Constants.DEFAULT_DIFFICULTY);
  var selection:Array<ModchartEvent> = [];
  var clipboard:Array<ModchartEvent> = [];

  /**
   * What the next new event looks like. Its beat is not used: new events go where they are put.
   */
  var template:ModchartEvent = {
    beat: 0,
    duration: 1,
    mod: ModchartMod.DRUNK,
    value: 1,
    ease: 'quadInOut',
    strumline: ModchartData.BOTH,
    lane: ModchartData.ALL_LANES
  };

  var songIds:Array<String> = [];
  var variations:Array<String> = [];
  var difficulties:Array<String> = [];
  var eases:Array<String> = [];

  var songId:String = '';
  var variation:String = Constants.DEFAULT_VARIATION;
  var difficulty:String = Constants.DEFAULT_DIFFICULTY;
  var chart:Null<SongDifficulty> = null;
  var vocals:Null<VoicesGroup> = null;

  /**
   * The position in the song, in the conductor's milliseconds.
   */
  var songTime:Float = 0;

  var playing:Bool = false;
  var audioStarted:Bool = false;

  /**
   * Where the open file is saved, or null until the user has chosen a place.
   */
  var filePath:Null<String> = null;

  var shownRevision:Int = -1;
  var shownDocument:Null<ModchartDocument> = null;
  var backedUpRevision:Int = 0;
  var backupTimer:Float = 0;
  var modalOpen:Bool = false;
  var leaving:Bool = false;

  /**
   * What the panel's widgets were last set to. HaxeUI reports changes made by code too, sometimes a
   * frame later, so only a widget that differs from this was changed by the user.
   */
  var shown:Null<ModchartEvent> = null;

  var refreshing:Bool = false;
  var shownBeatText:String = '';

  var drag:Null<DragMode> = null;
  var dragPrimary:Int = 0;
  var dragOriginals:Array<ModchartEvent> = [];
  var dragPressX:Float = 0;
  var dragMoved:Bool = false;
  var dragCycle:Array<ModchartEvent> = [];
  var dragCount:Int = 0;
  var lastClickTime:Float = 0;
  var lastClickX:Float = 0;
  var lastClickRow:Int = -1;

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    camGame = new FunkinCamera('modchartEditor');
    camGame.bgColor = 0xFF0C0C10;
    FlxG.cameras.reset(camGame);

    final timelineHeight:Float = ModchartEditorTimeline.RULER_HEIGHT + new ModchartTimelineView().height;
    final areaWidth:Float = FlxG.width - SIDEBAR_WIDTH;
    final areaHeight:Float = FlxG.height - MENU_HEIGHT - timelineHeight;
    // A little smaller than would fit, to leave room around the game's screen.
    final scale:Float = Math.min(areaWidth / FlxG.width, areaHeight / FlxG.height) * 0.94;

    preview = new ModchartEditorPreview(areaWidth / 2, MENU_HEIGHT + areaHeight / 2, scale);
    FlxG.cameras.add(preview.previewCamera, false);

    camHUD = new FlxCamera();
    camHUD.bgColor.alpha = 0;
    FlxG.cameras.add(camHUD, false);
    // HaxeUI puts its windows, menus and lists on the default camera, which therefore has to be the
    // one on top: anything else would be hidden behind the preview.
    FlxG.cameras.setDefaultDrawTarget(camGame, false);
    FlxG.cameras.setDefaultDrawTarget(camHUD, true);
    persistentUpdate = false;

    // Before `super.create()`, which adds the interface: it has to be drawn over both.
    add(preview);
    timeline = new ModchartEditorTimeline(0, FlxG.height - timelineHeight, areaWidth);
    timeline.cameras = [camHUD];
    add(timeline);

    super.create();
    funkin.ui.debug.EditorFeedback.setup(camHUD);

    root.scrollFactor.set();
    root.cameras = [camHUD];
    root.width = FlxG.width;
    root.height = FlxG.height;
    menubar.paddingLeft = Std.int(Math.max(FlxG.width / 2 - 130, funkin.ui.FullScreenScaleMode.gameNotchSize.x));
    Screen.instance.addComponent(root);
    Cursor.show();

    fillLists();
    wire();
    lime.app.Application.current.onExit.add(onApplicationExit);

    var first:String = songIds.indexOf(DEFAULT_SONG) >= 0 ? DEFAULT_SONG : (songIds[0] ?? '');
    songDrop.selectedIndex = songIds.indexOf(first);
    fillVariations(first);
    loadSong(first, selected(variationDrop, variations, Constants.DEFAULT_VARIATION), selected(difficultyDrop, difficulties, Constants.DEFAULT_DIFFICULTY));
  }

  // Setup

  function fillLists():Void
  {
    songIds = SongRegistry.instance.listEntryIds();
    songIds.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    fill(songDrop, songIds);
    fill(snapDrop, SNAP_NAMES);
    snapDrop.selectedIndex = 2;
    fill(modDrop, ModchartMod.NAMES);
    fill(strumlineDrop, STRUMLINE_NAMES);
    fill(laneDrop, LANE_NAMES);

    eases = ['linear'];
    for (name in ['sine', 'quad', 'cube', 'quart', 'quint', 'expo', 'circ', 'back', 'elastic', 'bounce', 'smoothStep', 'smootherStep'])
    {
      for (direction in ['In', 'Out', 'InOut'])
        eases.push(name + direction);
    }
    fill(easeDrop, eases);
  }

  static function fill(dropdown:DropDown, names:Array<String>):Void
  {
    dropdown.dataSource.clear();
    for (name in names)
      dropdown.dataSource.add({text: name, id: name});
  }

  static function selected(dropdown:DropDown, names:Array<String>, fallback:String):String
  {
    var id:Null<String> = dropdown.value?.id;
    return (id != null && names.indexOf(id) >= 0) ? id : (names[0] ?? fallback);
  }

  function fillVariations(id:String):Void
  {
    var song:Null<Song> = SongRegistry.instance.fetchEntry(id, {variation: Constants.DEFAULT_VARIATION});
    variations = song?.variations ?? [];
    variations.sort((a, b) -> a == Constants.DEFAULT_VARIATION ? -1 : (b == Constants.DEFAULT_VARIATION ? 1 : (a < b ? -1 : 1)));
    fill(variationDrop, variations);
    variationDrop.selectedIndex = 0;
    fillDifficulties(id, variations[0] ?? Constants.DEFAULT_VARIATION);
  }

  function fillDifficulties(id:String, chosenVariation:String):Void
  {
    var song:Null<Song> = SongRegistry.instance.fetchEntry(id, {variation: Constants.DEFAULT_VARIATION});
    difficulties = song?.listDifficulties(chosenVariation, null, true, true) ?? [];
    fill(difficultyDrop, difficulties);
    var normal:Int = difficulties.indexOf(Constants.DEFAULT_DIFFICULTY);
    difficultyDrop.selectedIndex = normal < 0 ? 0 : normal;
  }

  function wire():Void
  {
    menuNew.onClick = _ -> clearModchart();
    menuReload.onClick = _ -> confirmDiscard(loadFromGame);
    menuOpen.onClick = _ -> confirmDiscard(openFile);
    menuSave.onClick = _ -> save();
    menuSaveAs.onClick = _ -> saveAs();
    menuExit.onClick = _ -> confirmDiscard(leave);
    menuUndo.onClick = _ -> undo();
    menuRedo.onClick = _ -> redo();
    menuCopy.onClick = _ -> copySelection();
    menuPaste.onClick = _ -> paste();
    menuSelectAll.onClick = _ -> select(document.events.copy());
    menuDelete.onClick = _ -> deleteSelection();
    menuToggle.onClick = _ -> toggleModchart();
    menuHelp.onClick = _ -> showMessage('Modchart Editor Controls', CONTROLS);

    songDrop.onChange = _ ->
    {
      var id:String = selected(songDrop, songIds, songId);
      if (!refreshing && id != listedSong) fillVariations(listedSong = id);
    };
    variationDrop.onChange = _ ->
    {
      var chosen:String = selected(variationDrop, variations, Constants.DEFAULT_VARIATION);
      if (!refreshing) fillDifficulties(listedSong, chosen);
    };
    loadButton.onClick = _ ->
    {
      releaseFocus();
      var id:String = selected(songDrop, songIds, songId);
      var chosenVariation:String = selected(variationDrop, variations, Constants.DEFAULT_VARIATION);
      var chosenDifficulty:String = selected(difficultyDrop, difficulties, Constants.DEFAULT_DIFFICULTY);
      confirmDiscard(() -> loadSong(id, chosenVariation, chosenDifficulty));
    };

    playButton.onClick = _ ->
    {
      releaseFocus();
      togglePlayback();
    };
    restartButton.onClick = _ ->
    {
      releaseFocus();
      seekBeat(0);
    };
    addButton.onClick = _ ->
    {
      releaseFocus();
      addEvent(snapped(currentBeat()), template.mod);
    };
    deleteButton.onClick = _ ->
    {
      releaseFocus();
      deleteSelection();
    };

    for (widget in ([modDrop, beatStepper, durationStepper, valueStepper, easeDrop, strumlineDrop, laneDrop] : Array<haxe.ui.core.Component>))
      widget.onChange = _ -> onPanelChanged();
  }

  var listedSong:String = '';

  // Song and audio

  function loadSong(id:String, chosenVariation:String, chosenDifficulty:String):Void
  {
    var song:Null<Song> = SongRegistry.instance.fetchEntry(id, {variation: Constants.DEFAULT_VARIATION});
    var data:Null<SongDifficulty> = null;
    try
    {
      song?.cacheCharts(true);
      data = song?.getDifficulty(chosenDifficulty, chosenVariation);
    }
    catch (error:Dynamic)
    {
      trace('[MODCHART EDITOR] Could not read the chart of $id: $error');
    }
    if (data == null || data.notes == null)
    {
      setStatus('Could not load the chart of "$id" ($chosenVariation, $chosenDifficulty).');
      return;
    }

    stopAudio();
    songId = id;
    listedSong = id;
    variation = chosenVariation;
    difficulty = chosenDifficulty;
    chart = data;

    var instrumental:String = data.characters?.instrumental ?? '';
    var conductor:Conductor = Conductor.instance;
    conductor.forceBPM(null);
    conductor.instrumentalOffset = data.offsets?.getInstrumentalOffset(instrumental) ?? 0.0;
    conductor.formatOffset = Constants.EXT_SOUND == 'mp3' ? Constants.MP3_DELAY_MS : 0.0;
    conductor.mapTimeChanges(data.timeChanges);

    try
    {
      data.cacheInst(instrumental);
      data.cacheVocals();
      data.playInst(instrumental);
      FlxG.sound.music?.pause();
      vocals = data.buildVocals(instrumental);
      if (vocals != null)
      {
        add(vocals);
        vocals.pause();
      }
    }
    catch (error:Dynamic)
    {
      setStatus('Could not load the audio: $error');
    }

    preview.load(data);
    loadFromGame();
    seekBeat(0);
  }

  function stopAudio():Void
  {
    playing = false;
    audioStarted = false;
    FlxG.sound.music?.stop();
    if (vocals != null)
    {
      vocals.stop();
      remove(vocals);
      vocals.destroy();
      vocals = null;
    }
  }

  function togglePlayback():Void
  {
    if (playing) pausePlayback();
    else
    {
      if (songTime >= endTime() - 100) seek(timeOfBeat(0));
      playing = true;
      audioStarted = false;
      startAudioWhenDue();
    }
    playButton.text = playing ? 'Pause' : 'Play';
  }

  function pausePlayback():Void
  {
    playing = false;
    audioStarted = false;
    FlxG.sound.music?.pause();
    vocals?.pause();
    playButton.text = 'Play';
    refreshPanel();
  }

  /**
   * The countdown comes before the audio, so it may have to wait.
   */
  function startAudioWhenDue():Void
  {
    var position:Float = songTime - Conductor.instance.combinedOffset;
    if (!playing || audioStarted || position < 0 || FlxG.sound.music == null) return;

    FlxG.sound.music.play(true, position);
    vocals?.play(true, position);
    audioStarted = true;
  }

  function advance(elapsed:Float):Void
  {
    if (playing)
    {
      songTime += elapsed * 1000;
      var music = FlxG.sound.music;
      if (!audioStarted) startAudioWhenDue();
      else if (music != null && music.playing)
      {
        // Follow the audio smoothly: its reported position moves in coarse steps.
        var difference:Float = music.time + Conductor.instance.combinedOffset - songTime;
        songTime += Math.abs(difference) > 50 ? difference : difference * 0.1;
      }
      if (songTime >= endTime() || (audioStarted && music != null && !music.playing))
      {
        songTime = Math.min(songTime, endTime());
        pausePlayback();
      }
    }
    Conductor.instance.update(songTime, false);
  }

  function seek(time:Float):Void
  {
    songTime = Math.max(timeOfBeat(ModchartTimelineView.FIRST_BEAT / 2), Math.min(time, endTime()));
    if (playing)
    {
      FlxG.sound.music?.pause();
      vocals?.pause();
      audioStarted = false;
      startAudioWhenDue();
    }
    Conductor.instance.update(songTime, false);
    preview.seek();
  }

  function seekBeat(beat:Float):Void
  {
    seek(timeOfBeat(beat));
    timeline.view.follow(currentBeat());
    refreshPanel();
  }

  function endTime():Float
  {
    var length:Float = FlxG.sound.music?.length ?? 0.0;
    return length > 0 ? length : 600000;
  }

  function currentBeat():Float
  {
    return ModchartPlayfield.beatAt(Conductor.instance, songTime);
  }

  static function timeOfBeat(beat:Float):Float
  {
    var conductor:Conductor = Conductor.instance;
    var steps:Float = beat * Constants.STEPS_PER_BEAT;
    return steps >= 0 ? conductor.getStepTimeInMs(steps) : steps * (conductor.getStepTimeInMs(1) - conductor.getStepTimeInMs(0));
  }

  // The document

  function loadFromGame():Void
  {
    var loaded:Null<ModchartDocument> = null;
    var warnings:Array<String> = [];
    var problem:Null<String> = null;
    try
    {
      var contents:Null<String> = ModchartLoader.read(songId, variation);
      if (contents != null) loaded = ModchartDocument.load(contents, difficulty, warnings);
    }
    catch (error:Dynamic)
    {
      problem = Std.string(error);
    }

    useDocument(loaded ?? new ModchartDocument(difficulty), null);

    if (problem != null) showMessage('Could Not Read The Modchart', '$problem\n\nStarting with an empty one. The file was not changed.');
    else
    {
      reportWarnings(warnings);
      setStatus(loaded == null ? 'No modchart yet for this song.' : 'Loaded ${document.events.length} events from the game files.');
    }
  }

  function useDocument(value:ModchartDocument, path:Null<String>):Void
  {
    document = value;
    filePath = path;
    backedUpRevision = document.currentRevision;
    selection = [];
    refreshPanel();
  }

  function reportWarnings(warnings:Array<String>):Void
  {
    if (warnings.length == 0) return;
    var listed:Array<String> = warnings.slice(0, 8);
    if (warnings.length > listed.length) listed.push('...and ${warnings.length - listed.length} more.');
    showMessage('Some Entries Were Skipped', listed.join('\n') + '\n\nSaving would remove them from the file.');
  }

  function openFile():Void
  {
    FileUtil.browseForFile('Open Modchart', [FileUtil.FILE_FILTER_JSON], file ->
    {
      var warnings:Array<String> = [];
      try
      {
        useDocument(ModchartDocument.load(file.bytes.toString(), difficulty, warnings), file.fullPath);
        reportWarnings(warnings);
        setStatus('Opened ${file.fullPath}');
      }
      catch (error:Dynamic)
      {
        showMessage('Could Not Open The File', Std.string(error));
      }
    });
  }

  function save():Void
  {
    if (filePath == null) saveAs();
    else
      write(filePath);
  }

  function saveAs():Void
  {
    var target:ModchartDocument = document;
    FileUtil.browseForSaveFile('Save Modchart', [FileUtil.FILE_FILTER_JSON], path ->
    {
      // The song may have been changed while the dialog was open.
      if (target != document) return;
      write(StringTools.endsWith(path.toLowerCase(), '.json') ? path : '$path.json');
    }, null, ModchartLoader.fileName(songId, variation));
  }

  function write(path:String):Void
  {
    try
    {
      FileUtil.writeStringToPath(path, document.serialize(), Force);
      filePath = path;
      document.markSaved();
      setStatus('Saved to $path');
    }
    catch (error:Dynamic)
    {
      setStatus('Could not save: $error');
    }
  }

  /**
   * Keeps a copy of unsaved work in the backups folder, which "Open..." can read.
   */
  function writeBackup():Void
  {
    if (!document.isDirty || document.currentRevision == backedUpRevision) return;
    try
    {
      var name:String = haxe.io.Path.withoutExtension(ModchartLoader.fileName(songId, variation));
      FileUtil.createDirIfNotExists(BACKUPS_PATH);
      FileUtil.writeStringToPath('$BACKUPS_PATH$name-$difficulty-${DateUtil.generateTimestamp()}.json', document.serialize(), Force);
      backedUpRevision = document.currentRevision;
    }
    catch (error:Dynamic)
    {
      trace('[MODCHART EDITOR] Could not write a backup: $error');
    }
  }

  function onApplicationExit(_:Int):Void
  {
    writeBackup();
  }

  // Editing

  function snapStep():Float
  {
    var index:Int = SNAP_NAMES.indexOf(snapDrop.value?.id ?? '');
    return index < 0 ? 0.25 : SNAP_BEATS[index];
  }

  function snapped(beat:Float):Float
  {
    return ModchartTimelineView.snap(beat, snapStep());
  }

  function select(events:Array<ModchartEvent>):Void
  {
    document.endGesture();
    selection = events;
    refreshPanel();
  }

  function addEvent(beat:Float, mod:ModchartMod):Void
  {
    if (mod != template.mod) setTemplateMod(mod);
    var event:ModchartEvent = ModchartDocument.copyEvent(template);
    event.beat = beat;
    document.add([event]);
    select([event]);
    funkin.ui.debug.EditorFeedback.playSound('note-place');
  }

  function deleteSelection():Void
  {
    if (selection.length == 0) return;
    document.remove(selection);
    select([]);
    funkin.ui.debug.EditorFeedback.playSound('note-erase');
  }

  function clearModchart():Void
  {
    if (document.events.length == 0) return;
    document.remove(document.events.copy());
    select([]);
    setStatus('Cleared. Undo brings the events back.');
  }

  function copySelection():Void
  {
    if (selection.length == 0) return;
    clipboard = [for (event in selection) ModchartDocument.copyEvent(event)];
    setStatus('Copied ${clipboard.length} events.');
  }

  function paste():Void
  {
    if (clipboard.length == 0) return;
    var first:Float = clipboard[0].beat;
    for (event in clipboard)
      first = Math.min(first, event.beat);

    var offset:Float = snapped(currentBeat()) - first;
    var pasted:Array<ModchartEvent> = [];
    for (event in clipboard)
    {
      var copy:ModchartEvent = ModchartDocument.copyEvent(event);
      copy.beat += offset;
      pasted.push(copy);
    }
    document.add(pasted);
    select(pasted);
  }

  function undo():Void
  {
    if (document.undo()) keepSelection();
  }

  function redo():Void
  {
    if (document.redo()) keepSelection();
  }

  function keepSelection():Void
  {
    selection = [for (event in selection) if (document.events.indexOf(event) >= 0) event];
    refreshPanel();
  }

  function toggleModchart():Void
  {
    preview.showModchart = !preview.showModchart;
    setStatus(preview.showModchart ? 'Showing the modchart.' : 'Modchart hidden: this is the song without it.');
  }

  // The properties panel

  function setTemplateMod(mod:ModchartMod):Void
  {
    template.mod = mod;
    template.value = switch (mod)
    {
      case X, Y, Z: 100;
      case ANGLE: 360;
      case SCALE: 0.5;
      default: 1;
    }
    refreshPanel();
  }

  function refreshPanel():Void
  {
    var source:ModchartEvent = ModchartDocument.copyEvent(selection.length > 0 ? selection[0] : template);
    // With nothing selected, the beat box is the playhead.
    if (selection.length == 0) source.beat = Math.fround(currentBeat() * 10000) / 10000;

    if (eases.indexOf(source.ease) < 0)
    {
      eases.push(source.ease);
      easeDrop.dataSource.add({text: source.ease, id: source.ease});
    }

    refreshing = true;
    modDrop.selectedIndex = (source.mod : Int);
    beatStepper.pos = source.beat;
    durationStepper.pos = source.duration;
    valueStepper.step = switch (source.mod)
    {
      case X, Y, Z: 10;
      case ANGLE: 15;
      default: 0.1;
    }
    valueStepper.pos = source.value;
    easeDrop.selectedIndex = eases.indexOf(source.ease);
    strumlineDrop.selectedIndex = STRUMLINE_VALUES.indexOf(source.strumline);
    laneDrop.selectedIndex = source.lane + 1;
    refreshing = false;

    shown = source;
    modHelp.text = MOD_HELP[(source.mod : Int)];
    eventFrame.text = selection.length == 0 ? 'New Event' : (selection.length == 1 ? 'Selected Event' : '${selection.length} Events Selected');
  }

  function onPanelChanged():Void
  {
    if (refreshing || shown == null) return;

    var modIndex:Int = ModchartMod.NAMES.indexOf(modDrop.value?.id ?? '');
    if (modIndex >= 0 && modIndex != (shown.mod : Int))
    {
      var mod:ModchartMod = cast modIndex;
      if (selection.length == 0) setTemplateMod(mod);
      else
        editSelection('mod', event -> event.mod = mod);
      releaseFocus();
      return;
    }

    var beat:Float = beatStepper.pos;
    if (differs(beat, shown.beat))
    {
      var change:Float = beat - shown.beat;
      if (selection.length == 0) seek(timeOfBeat(beat));
      else
        editSelection('beat', event -> event.beat = Math.max(ModchartTimelineView.FIRST_BEAT, event.beat + change));
      shown.beat = beat;
    }

    var duration:Float = durationStepper.pos;
    if (differs(duration, shown.duration))
    {
      template.duration = duration;
      editSelection('duration', event -> event.duration = duration);
      shown.duration = duration;
    }

    var value:Float = valueStepper.pos;
    if (differs(value, shown.value))
    {
      template.value = value;
      editSelection('value', event -> event.value = value);
      shown.value = value;
    }

    var ease:String = easeDrop.value?.id ?? shown.ease;
    if (ease != shown.ease)
    {
      template.ease = ease;
      editSelection('ease', event -> event.ease = ease);
      shown.ease = ease;
      releaseFocus();
    }

    var strumlineIndex:Int = STRUMLINE_NAMES.indexOf(strumlineDrop.value?.id ?? '');
    if (strumlineIndex >= 0 && STRUMLINE_VALUES[strumlineIndex] != shown.strumline)
    {
      var strumline:Int = STRUMLINE_VALUES[strumlineIndex];
      template.strumline = strumline;
      editSelection('strumline', event -> event.strumline = strumline);
      shown.strumline = strumline;
      releaseFocus();
    }

    var laneIndex:Int = LANE_NAMES.indexOf(laneDrop.value?.id ?? '');
    if (laneIndex >= 0 && laneIndex - 1 != shown.lane)
    {
      var lane:Int = laneIndex - 1;
      template.lane = lane;
      editSelection('lane', event -> event.lane = lane);
      shown.lane = lane;
      releaseFocus();
    }
  }

  static function differs(first:Float, second:Float):Bool
  {
    return Math.abs(first - second) > 0.0005;
  }

  function editSelection(field:String, edit:ModchartEvent->Void):Void
  {
    if (selection.length == 0) return;
    var edited:Array<ModchartEvent> = [];
    for (event in selection)
    {
      var copy:ModchartEvent = ModchartDocument.copyEvent(event);
      edit(copy);
      edited.push(copy);
    }
    document.replace(selection, edited, 'panel-$field');
    selection = edited;
    if (field == 'mod') refreshPanel();
  }

  static function releaseFocus():Void
  {
    FocusManager.instance.focus = null;
  }

  // Input

  function handleMouse():Void
  {
    var mouseX:Float = FlxG.mouse.viewX;
    var mouseY:Float = FlxG.mouse.viewY;
    var view:ModchartTimelineView = timeline.view;

    // Clicking outside the panels takes the keyboard back from a text box.
    if (FlxG.mouse.justPressed && mouseX < FlxG.width - SIDEBAR_WIDTH && mouseY > MENU_HEIGHT) releaseFocus();

    if (drag != null)
    {
      updateDrag(mouseX);
      if (!FlxG.mouse.pressed) endDrag();
      return;
    }

    if (!timeline.contains(mouseX, mouseY)) return;

    if (FlxG.mouse.wheel != 0)
    {
      var direction:Int = FlxG.mouse.wheel > 0 ? 1 : -1;
      if (FlxG.keys.pressed.CONTROL) view.zoomAt(mouseX, direction > 0 ? 1.25 : 0.8);
      else
        view.scrollTo(view.scrollBeat - direction * 60 / view.pixelsPerBeat);
    }

    if (FlxG.mouse.justPressed && timeline.isOnRuler(mouseX, mouseY))
    {
      drag = Scrub;
      return;
    }

    var row:Int = view.rowAt(mouseY);
    if (row < 0 || mouseX < view.x) return;

    var hits = view.hitTest(document.events, mouseX, mouseY);

    if (FlxG.mouse.justPressedRight)
    {
      if (hits.length == 0) addEvent(snapped(view.xToBeat(mouseX)), cast row);
      else
      {
        if (selection.indexOf(hits[0].event) < 0) select([hits[0].event]);
        deleteSelection();
      }
      return;
    }

    if (!FlxG.mouse.justPressed) return;

    if (hits.length == 0)
    {
      var now:Float = haxe.Timer.stamp();
      if (row == lastClickRow && now - lastClickTime < DOUBLE_CLICK_SECONDS && Math.abs(mouseX - lastClickX) < 6)
      {
        lastClickRow = -1;
        addEvent(snapped(view.xToBeat(mouseX)), cast row);
        return;
      }
      lastClickRow = row;
      lastClickTime = now;
      lastClickX = mouseX;

      select([]);
      if (row != (template.mod : Int)) setTemplateMod(cast row);
      return;
    }

    pressBlock(hits, mouseX);
  }

  function pressBlock(hits:Array<luaslice.modchart.ModchartTimelineView.ModchartTimelineHit>, mouseX:Float):Void
  {
    // Keep an already selected block as the one pressed, so a hidden one can be dragged.
    var hit = hits[0];
    for (candidate in hits)
    {
      if (selection.indexOf(candidate.event) >= 0)
      {
        hit = candidate;
        break;
      }
    }

    dragCycle = [];
    if (FlxG.keys.pressed.SHIFT)
    {
      var next:Array<ModchartEvent> = selection.copy();
      if (!next.remove(hit.event)) next.push(hit.event);
      select(next);
      if (next.indexOf(hit.event) < 0) return;
    }
    else if (selection.indexOf(hit.event) < 0) select([hit.event]);
    else if (selection.length == 1 && hits.length > 1) dragCycle = [for (candidate in hits) candidate.event];

    drag = hit.onEnd ? Resize : Move;
    dragOriginals = selection.copy();
    dragPrimary = dragOriginals.indexOf(hit.event);
    dragPressX = mouseX;
    dragMoved = false;
    dragCount++;
  }

  function updateDrag(mouseX:Float):Void
  {
    var view:ModchartTimelineView = timeline.view;
    if (drag == Scrub)
    {
      var beat:Float = view.xToBeat(Math.max(view.x, Math.min(mouseX, view.x + view.width)));
      seek(timeOfBeat(FlxG.keys.pressed.ALT ? beat : snapped(beat)));
      refreshPanel();
      return;
    }

    if (Math.abs(mouseX - dragPressX) > DRAG_THRESHOLD) dragMoved = true;
    if (!dragMoved) return;

    var delta:Float = (mouseX - dragPressX) / view.pixelsPerBeat;
    var primary:ModchartEvent = dragOriginals[dragPrimary];
    var resizing:Bool = drag == Resize;

    // The pressed block lands on the grid, and the rest of the selection moves by as much.
    var from:Float = resizing ? primary.beat + primary.duration : primary.beat;
    var change:Float = snapped(from + delta) - from;

    var edited:Array<ModchartEvent> = [];
    var changed:Bool = false;
    for (index => original in dragOriginals)
    {
      var copy:ModchartEvent = ModchartDocument.copyEvent(original);
      if (resizing) copy.duration = Math.max(0, original.duration + change);
      else
        copy.beat = Math.max(ModchartTimelineView.FIRST_BEAT, original.beat + change);
      if (copy.beat != selection[index].beat || copy.duration != selection[index].duration) changed = true;
      edited.push(copy);
    }
    if (!changed) return;

    document.replace(selection, edited, 'drag-$dragCount');
    selection = edited;
    refreshPanel();
  }

  function endDrag():Void
  {
    // A click, not a drag, on stacked blocks goes to the next one.
    if (!dragMoved && dragCycle.length > 1 && selection.length == 1)
    {
      select([dragCycle[(dragCycle.indexOf(selection[0]) + 1) % dragCycle.length]]);
    }
    document.endGesture();
    drag = null;
  }

  function handleKeys():Void
  {
    if (HaxeUIFocusUtil.isFocused()) return;

    var keys = FlxG.keys.justPressed;
    var control:Bool = FlxG.keys.pressed.CONTROL;
    var shift:Bool = FlxG.keys.pressed.SHIFT;

    if (control)
    {
      if (keys.Z) shift ? redo() : undo();
      else if (keys.Y) redo();
      else if (keys.S) shift ? saveAs() : save();
      else if (keys.O) confirmDiscard(openFile);
      else if (keys.C) copySelection();
      else if (keys.V) paste();
      else if (keys.A) select(document.events.copy());
      return;
    }

    if (keys.SPACE) togglePlayback();
    else if (keys.LEFT) seekBeat(Math.fceil(currentBeat() - 0.001) - (shift ? 4 : 1));
    else if (keys.RIGHT) seekBeat(Math.ffloor(currentBeat() + 0.001) + (shift ? 4 : 1));
    else if (keys.HOME) seekBeat(0);
    else if (keys.DELETE || keys.BACKSPACE) deleteSelection();
    else if (keys.M) toggleModchart();
    else if (keys.ENTER) addEvent(snapped(currentBeat()), template.mod);
    else if (keys.ESCAPE)
    {
      if (selection.length > 0) select([]);
      else
        confirmDiscard(leave);
    }
  }

  // Dialogs and leaving

  function setStatus(text:String):Void
  {
    status.text = text;
    funkin.ui.debug.EditorFeedback.notify(text);
  }

  function showMessage(title:String, text:String):Void
  {
    modalOpen = true;
    Dialogs.messageBox(text, title, MessageBoxType.TYPE_INFO, true, _ -> modalOpen = false);
  }

  function confirmDiscard(then:Void->Void):Void
  {
    if (!document.isDirty)
    {
      then();
      return;
    }
    if (playing) pausePlayback();
    modalOpen = true;
    Dialogs.messageBox('You have unsaved changes.\n\nDiscard them? A copy stays in the backups folder.', 'Modchart Editor',
      MessageBoxType.TYPE_YESNO, true, result ->
    {
      modalOpen = false;
      if (result == DialogButton.YES)
      {
        writeBackup();
        then();
      }
    });
  }

  function leave():Void
  {
    if (leaving) return;
    leaving = true;
    stopAudio();
    Cursor.hide();
    camGame.bgColor = 0xFF000000;
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
  }

  override public function update(elapsed:Float):Void
  {
    if (leaving)
    {
      super.update(elapsed);
      return;
    }

    advance(elapsed);
    preview.pressHeldKeys();
    super.update(elapsed);
    preview.hitArrivedNotes(playing);

    funkin.ui.debug.EditorFeedback.clickSounds();
    if (!modalOpen)
    {
      handleMouse();
      handleKeys();
    }
    else if (drag != null) endDrag();
    if (leaving) return;

    // Every kind of edit, undo included, ends up here.
    if (document != shownDocument || document.currentRevision != shownRevision)
    {
      shownDocument = document;
      shownRevision = document.currentRevision;
      var warnings:Array<String> = [];
      preview.setTimeline(new ModchartTimeline(document.events, ModchartLoader.resolveEase, warnings));
      if (warnings.length > 0) status.text = warnings.join('\n');
    }

    var beat:Float = currentBeat();
    if (playing) timeline.view.follow(beat);
    timeline.refreshTimeline(document.events, selection, (selection.length > 0 ? selection[0].mod : template.mod : Int), beat);
    updatePositionLabel(beat);

    backupTimer += elapsed;
    if (backupTimer >= BACKUP_SECONDS)
    {
      backupTimer = 0;
      writeBackup();
    }
  }

  function updatePositionLabel(beat:Float):Void
  {
    var seconds:Int = Std.int(Math.max(0, songTime) / 1000);
    var file:String = filePath == null ? 'not saved to a file' : haxe.io.Path.withoutDirectory(filePath);
    var text:String = 'Beat ${Math.fround(beat * 100) / 100}   ${Std.int(seconds / 60)}:${StringTools.lpad(Std.string(seconds % 60), '0', 2)}\n'
      + '$file${document.isDirty ? ' *' : ''}${document.usesDifficultyOverride ? ' ($difficulty only)' : ''}';
    if (text == shownBeatText) return;
    shownBeatText = text;
    positionLabel.text = text;
  }

  override public function destroy():Void
  {
    writeBackup();
    lime.app.Application.current.onExit.remove(onApplicationExit);
    stopAudio();
    funkin.ui.debug.EditorFeedback.teardown();
    super.destroy();
  }
}
#end
