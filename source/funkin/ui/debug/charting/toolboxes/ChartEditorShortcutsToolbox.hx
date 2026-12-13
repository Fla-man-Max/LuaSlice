package funkin.ui.debug.charting.toolboxes;

#if FEATURE_CHART_EDITOR
import flixel.FlxG;
import funkin.Conductor;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.ui.debug.charting.ChartEditorState;
import funkin.ui.debug.charting.commands.events.AddEventsCommand;
import funkin.ui.debug.charting.commands.items.CutItemsCommand;
import funkin.ui.debug.charting.commands.items.CopyItemsCommand;
import funkin.ui.debug.charting.commands.items.PasteItemsCommand;
import funkin.ui.debug.charting.selection.ChartEditorSelectableItems;
import funkin.data.song.SongDataUtils;
import funkin.ui.debug.charting.commands.notes.AddNotesCommand;
import funkin.ui.debug.charting.commands.notes.RemoveNotesCommand;
import funkin.ui.debug.charting.commands.notes.RemoveStackedNotesCommand;
import funkin.ui.debug.charting.commands.notes.FlipNotesCommand;
import funkin.ui.debug.charting.commands.notes.MirrorNotesCommand;
import funkin.ui.debug.charting.commands.notes.RandomizeNotesCommand;
import funkin.ui.debug.charting.commands.timing.ModifyTimeChangeCommand;
import funkin.ui.debug.charting.handlers.chart.ChartEditorDifficultyHandler;
import funkin.ui.debug.charting.handlers.ui.ChartEditorToolboxHandler;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.events.MouseEvent;
import haxe.ui.Toolkit;

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorShortcutsToolbox extends ChartEditorBaseToolbox
{
  public static inline final TOOLBOX_ID:String = 'luaslice-shortcuts';
  var navigation:HBox;
  var backButton:Button;
  var heading:Label;
  var scroller:ScrollView;
  var mainPage:VBox;
  var page:VBox;
  var pages:Array<{title:String, build:Void->Void}> = [];
  var mainScroll:Float = 0;

  public function new(state:ChartEditorState)
  {
    super(state);
    id = 'toolboxShortcuts';
    title = 'Shortcuts';
    destroyOnClose = false;
    width = Math.min(390, Screen.instance.width - 16);
    height = Math.min(570, Screen.instance.height - 56);
    left = Math.max(8, Screen.instance.width - width - 16);
    top = 36;

    navigation = new HBox();
    navigation.percentWidth = 100;
    backButton = new Button();
    backButton.text = 'Back';
    backButton.height = 42;
    backButton.onClick = _ -> back();
    navigation.addComponent(backButton);
    heading = new Label();
    heading.percentWidth = 100;
    heading.verticalAlign = 'center';
    navigation.addComponent(heading);
    addComponent(navigation);

    scroller = new ScrollView();
    scroller.percentWidth = 100;
    scroller.percentHeight = 100;
    scroller.percentContentWidth = 100;
    addComponent(scroller);
    mainPage = new VBox();
    mainPage.percentWidth = 100;
    mainPage.styleString = 'spacing: 6px; padding: 4px;';
    scroller.addComponent(mainPage);
    page = mainPage;
    buildMain();
    showMain();
    onDialogClosed = _ -> ChartEditorToolboxHandler.clearHaxeUIFocus();
  }

  public static function open(state:ChartEditorState):ChartEditorShortcutsToolbox
  {
    var window:ChartEditorShortcutsToolbox = cast state.activeToolboxes.get(TOOLBOX_ID);
    if (window == null)
    {
      window = new ChartEditorShortcutsToolbox(state);
      state.activeToolboxes.set(TOOLBOX_ID, window);
    }
    if (!Screen.instance.rootComponents.contains(window)) window.showDialog(false);
    window.fitToScreen();
    Screen.instance.moveComponentToFront(window);
    return window;
  }

  public static function handleBack(state:ChartEditorState):Bool
  {
    final window:ChartEditorShortcutsToolbox = cast state.activeToolboxes.get(TOOLBOX_ID);
    if (window == null || window.hidden || !Screen.instance.rootComponents.contains(window)) return false;
    window.fitToScreen();
    #if android
    if (!state.isHaxeUIDialogOpen && FlxG.android.justPressed.BACK)
    {
      window.back();
      return true;
    }
    #end
    return false;
  }

  function fitToScreen():Void
  {
    width = Math.min(390, Math.max(160, Screen.instance.width - 16));
    if (!minimized) height = Math.min(570, Math.max(120, Screen.instance.height - 56));
    left = Math.max(0, Math.min(left, Screen.instance.width - width));
    top = Math.max(28, Math.min(top, Screen.instance.height - Math.min(height, 80)));
  }

  function section(text:String):Void
  {
    final label = new Label();
    label.text = text;
    label.percentWidth = 100;
    label.styleString = 'font-bold: true; padding-top: 10px;';
    page.addComponent(label);
  }

  function action(id:String, label:String, run:Void->Void):Button
  {
    final button = new Button();
    button.id = 'shortcut-' + id;
    button.text = label;
    button.percentWidth = 100;
    button.height = 42;
    button.onClick = _ ->
    {
      ChartEditorToolboxHandler.clearHaxeUIFocus();
      try { run(); }
      catch (error) { chartEditorState.error('Shortcut Failed', Std.string(error)); }
    };
    page.addComponent(button);
    return button;
  }

  function invoke(component:Component):Void
  {
    if (!component.disabled) component.dispatch(new MouseEvent(MouseEvent.CLICK));
  }

  function showMain():Void
  {
    if (page != mainPage) scroller.removeComponent(page, true);
    page = mainPage;
    mainPage.hidden = false;
    mainPage.includeInLayout = true;
    pages = [];
    heading.text = 'Quick Access';
    backButton.hidden = true;
    backButton.includeInLayout = false;
    Toolkit.callLater(() -> if (page == mainPage) scroller.vscrollPos = mainScroll);
  }

  function openPage(title:String, build:Void->Void):Void
  {
    if (page == mainPage) mainScroll = scroller.vscrollPos;
    pages.push({title: title, build: build});
    renderPage(title, build);
  }

  function renderPage(title:String, build:Void->Void):Void
  {
    if (page != mainPage) scroller.removeComponent(page, true);
    mainPage.hidden = true;
    mainPage.includeInLayout = false;
    page = new VBox();
    page.percentWidth = 100;
    page.styleString = 'spacing: 6px; padding: 4px;';
    scroller.addComponent(page);
    heading.text = title;
    backButton.hidden = false;
    backButton.includeInLayout = true;
    scroller.vscrollPos = 0;
    build();
  }

  public function back():Void
  {
    if (pages.length == 0) { hideDialog(DialogButton.CANCEL); return; }
    pages.pop();
    if (pages.length == 0) showMain();
    else
    {
      final previous = pages[pages.length - 1];
      renderPage(previous.title, previous.build);
    }
  }

  function confirm(label:String, run:Void->Void):Void
  {
    final s = chartEditorState;
    final revision = s.saveRevision;
    final variation = s.selectedVariation;
    final difficulty = s.selectedDifficulty;
    final chart = s.currentSongChartData;
    openPage('Confirm', () ->
    {
      section(label + '? This can be undone.');
      action('confirm', 'Confirm', () ->
      {
        if (s.saveRevision != revision || s.selectedVariation != variation || s.selectedDifficulty != difficulty || s.currentSongChartData != chart)
        {
          showMain();
          s.error('Chart Changed', 'The chart changed while this confirmation was open. Choose the action again.');
          return;
        }
        run();
        showMain();
      });
      action('cancel', 'Cancel', back);
    });
  }

  function buildMain():Void
  {
    final s = chartEditorState;
    section('Quick Access');
    action('undo', 'Undo', s.undoLastCommand);
    action('redo', 'Redo', s.redoLastCommand);
    action('play', 'Play / Pause', s.toggleAudioPlayback);
    action('save', 'Save Chart', () -> invoke(s.menubarItemSaveChart));
    action('focus', 'Add Focus Camera Event', cameraPage);
    action('grid', 'Grid Appearance', gridPage);

    section('Note Actions');
    action('select-notes', 'Select All Notes', () -> invoke(s.menubarItemSelectAllNotes));
    action('select-events', 'Select All Events', () -> invoke(s.menubarItemSelectAllEvents));
    action('deselect', 'Deselect All', () -> invoke(s.menubarItemSelectNone));
    action('invert', 'Invert Selection', () -> invoke(s.menubarItemSelectInverse));
    action('delete-all', 'Delete All Notes', () -> confirm('Delete all notes in this difficulty', () -> s.performCommand(new RemoveNotesCommand(s.currentSongChartNoteData.copy()))));
    action('delete-selected', 'Delete Selected Notes', () ->
    {
      final notes = s.currentNoteSelection.copy();
      confirm('Delete selected notes', () -> s.performCommand(new RemoveNotesCommand(notes)));
    });
    action('delete-stacked', 'Delete Stacked Notes', () -> chooseScope('Delete Stacked Notes', notes -> s.performCommand(new RemoveStackedNotesCommand(notes)), true));
    action('flip-selected', 'Flip Selected Notes', () ->
    {
      final notes = s.currentNoteSelection.copy();
      confirm('Flip selected notes to the opposite side', () -> s.performCommand(new FlipNotesCommand(notes)));
    });
    action('flip-all', 'Flip All Notes', () -> confirm('Flip every note to the opposite side', () -> s.performCommand(new FlipNotesCommand(s.currentSongChartNoteData.copy()))));
    action('mirror', 'Mirror Notes', mirrorPage);
    action('randomize', 'Randomize Chart', () -> chooseScope('Randomize Chart', notes -> s.performCommand(new RandomizeNotesCommand(notes, 'Chosen')), true));
    action('copy', 'Copy Selected Notes', () ->
    {
      if (s.currentNoteSelection.length == 0) return;
      ChartEditorSelectableItems.lastCopied = null;
      SongDataUtils.writeItemsToClipboard(CopyItemsCommand.buildClipboard(s, s.currentNoteSelection, [], []));
      s.clipboardDirty = true;
    });
    action('cut', 'Cut Selected Notes', () ->
    {
      final notes = s.currentNoteSelection.copy();
      if (notes.length == 0) return;
      confirm('Cut selected notes', () -> s.performCommand(new CutItemsCommand(notes, [])));
    });
    action('paste', 'Paste Notes', () ->
    {
      final clipboard = SongDataUtils.readItemsFromClipboard();
      if (!clipboard.valid || clipboard.notes.length == 0) return;
      s.performCommand(new PasteItemsCommand(playhead(), {valid: true, notes: clipboard.notes, events: []}));
    });
    action('duplicate', 'Duplicate Selected Notes', duplicateNotes);

    section('Chart Settings');
    action('settings', 'Scroll Speed / BPM / Difficulty / Snapping', settingsPage);
    action('properties', 'Playtest Properties', () -> openPage('Playtest Properties', playtestPage));

    section('Navigation and Playback');
    action('restart', 'Restart Song Preview', () -> { s.stopAudioPlayback(); jumpTo(0); s.toggleAudioPlayback(); });
    action('previous', 'Previous Section', () -> jumpSection(-1));
    action('next', 'Next Section', () -> jumpSection(1));
    action('start', 'Jump to Song Start', () -> jumpTo(0));
    action('end', 'Jump to Song End', () -> jumpTo(s.songLengthInMs));
  }

  public function cameraPage():Void
  {
    openPage('Add Focus Camera Event', () ->
    {
      for (target in [{id: 'player', text: 'Player', value: 0}, {id: 'opponent', text: 'Opponent', value: 1}, {id: 'girlfriend', text: 'Girlfriend', value: 2}])
        action('focus-' + target.id, target.text, () ->
        {
          chartEditorState.performCommand(new AddEventsCommand([new SongEventData(playhead(), 'FocusCamera', {char: target.value, ease: 'CLASSIC'})]));
          showMain();
        });
    });
  }

  function gridPage():Void
  {
    openPage('Grid Appearance', () ->
    {
      action('grid-classic', 'Classic Grid', () -> { chartEditorState.setGridAppearance('classic'); showMain(); });
      action('grid-preview4', 'Preview 4 Grid', () -> { chartEditorState.setGridAppearance('preview4'); showMain(); });
    });
  }

  function chooseScope(title:String, run:Array<SongNoteData>->Void, destructive:Bool):Void
  {
    openPage(title, () ->
    {
      for (scope in ['Selected Notes', 'Current Section', 'Entire Difficulty'])
        action('scope-' + scope.split(' ').join('-').toLowerCase(), scope, () ->
        {
          final notes = scopedNotes(scope);
          if (notes.length == 0) { chartEditorState.error('No Notes', 'There are no notes in this selection.'); return; }
          if (destructive) confirm(title + ': ' + scope, () -> run(notes));
          else { run(notes); showMain(); }
        });
    });
  }

  function scopedNotes(scope:String):Array<SongNoteData>
  {
    final s = chartEditorState;
    if (scope == 'Selected Notes') return s.currentNoteSelection.copy();
    if (scope == 'Entire Difficulty') return s.currentSongChartNoteData.copy();
    final measure = Conductor.instance.getTimeInMeasures(playhead());
    final start = Conductor.instance.getMeasureTimeInMs(Math.floor(measure));
    final end = Conductor.instance.getMeasureTimeInMs(Math.floor(measure) + 1);
    return s.currentSongChartNoteData.filter(note -> note.time >= start && note.time < end);
  }

  function mirrorPage():Void
  {
    openPage('Mirror Notes', () ->
    {
      for (axis in ['Horizontal', 'Vertical', 'Both'])
        action('mirror-' + axis.toLowerCase(), axis, () -> chooseScope('Mirror ' + axis, notes ->
          chartEditorState.performCommand(new MirrorNotesCommand(notes, true, false, axis != 'Vertical', axis != 'Horizontal')), true));
    });
  }

  function duplicateNotes():Void
  {
    final source = chartEditorState.currentNoteSelection;
    if (source.length == 0) return;
    var first = source[0].time;
    for (note in source) first = Math.min(first, note.time);
    final offset = playhead() - first;
    final copies = source.map(note -> { final copy = note.clone(); copy.time += offset; return copy; });
    chartEditorState.performCommand(new AddNotesCommand(copies));
  }

  function playhead():Float
  {
    return chartEditorState.scrollPositionInMs + chartEditorState.playheadPositionInMs;
  }

  function jumpTo(time:Float):Void
  {
    chartEditorState.stopAudioPlayback();
    chartEditorState.playheadPositionInMs = 0;
    chartEditorState.scrollPositionInMs = Math.max(0, Math.min(time, chartEditorState.songLengthInMs));
    chartEditorState.moveSongToScrollPosition();
  }

  function jumpSection(direction:Int):Void
  {
    final measure = Math.floor(Conductor.instance.getTimeInMeasures(playhead()));
    jumpTo(Conductor.instance.getMeasureTimeInMs(Math.max(0, measure + direction)));
  }

  function numeric(label:String, value:Float, min:Float, max:Float, step:Float, apply:Float->Void):Void
  {
    section(label);
    final input = new NumberStepper();
    input.percentWidth = 100;
    input.height = 42;
    input.min = min;
    input.max = max;
    input.step = step;
    input.pos = value;
    page.addComponent(input);
    action('apply-' + label.split(' ').join('-').toLowerCase(), 'Apply ' + label, () ->
    {
      final value = input.pos;
      if (Math.isFinite(value) && value >= min && value <= max) apply(value);
    });
  }

  function cycle(label:String, value:Void->String, change:Int->Void):Void
  {
    section(label);
    final row = new HBox();
    row.percentWidth = 100;
    final previous = new Button();
    previous.text = '<';
    previous.height = 42;
    row.addComponent(previous);
    final current = new Label();
    current.text = value();
    current.percentWidth = 100;
    current.verticalAlign = 'center';
    row.addComponent(current);
    final next = new Button();
    next.text = '>';
    next.height = 42;
    row.addComponent(next);
    previous.onClick = _ -> { change(-1); current.text = value(); };
    next.onClick = _ -> { change(1); current.text = value(); };
    page.addComponent(row);
  }

  function settingsPage():Void
  {
    openPage('Chart Settings', buildSettingsPage);
  }

  function currentTimeChangeIndex():Int
  {
    var index = -1;
    final changes = chartEditorState.currentSongMetadata.timeChanges;
    for (i in 0...changes.length)
      if (index == -1 || changes[i].timeStamp <= playhead()) index = i;
    return index;
  }

  function buildSettingsPage():Void
  {
      final s = chartEditorState;
      numeric('Scroll Speed', s.currentSongChartScrollSpeed, 0.05, 100, 0.05, value ->
        ChartEditorDifficultyHandler.performDifficultyChange(s, 'Change Scroll Speed', () -> { s.currentSongChartScrollSpeed = value; return true; }));
      final index = currentTimeChangeIndex();
      final time = index < 0 ? null : s.currentSongMetadata.timeChanges[index];
      if (time != null) numeric('BPM', time.bpm, 1, 9999, 1, value ->
      {
        final currentIndex = currentTimeChangeIndex();
        if (currentIndex < 0) return;
        final current = s.currentSongMetadata.timeChanges[currentIndex];
        s.performCommand(new ModifyTimeChangeCommand(currentIndex, current.timeStamp, value, current.timeSignatureNum, current.timeSignatureDen));
      });
      cycle('Difficulty', () -> s.selectedDifficulty, direction ->
      {
        s.incrementDifficulty(direction);
        renderPage('Chart Settings', buildSettingsPage);
      });
      cycle('Note Snapping', () -> Std.string(ChartEditorState.SNAP_QUANTS[s.noteSnapQuantIndex]), direction ->
      {
        s.noteSnapQuantIndex = (s.noteSnapQuantIndex + direction + ChartEditorState.SNAP_QUANTS.length) % ChartEditorState.SNAP_QUANTS.length;
        s.queuePreferenceSave();
      });
      action('settings-grid', 'Grid Appearance', gridPage);
      action('settings-properties', 'Playtest Properties', () -> openPage('Playtest Properties', playtestPage));
  }

  function playtestPage():Void
  {
    final s = chartEditorState;
    for (setting in [
      {field: 'playtestStartTime', label: 'Start at Playhead'},
      {field: 'playtestPracticeMode', label: 'Practice Mode'},
      {field: 'playtestBotPlayMode', label: 'Botplay'},
      {field: 'playtestShowResults', label: 'Show Results'},
      {field: 'playtestAudioSettings', label: 'Use Editor Audio Settings'},
      {field: 'playtestSongScripts', label: 'Song Scripts'}
    ])
    {
      final enabled:Bool = Reflect.field(s, setting.field);
      action(setting.field, setting.label + ': ' + (enabled ? 'On' : 'Off'), () ->
      {
        Reflect.setField(s, setting.field, !enabled);
        s.queuePreferenceSave();
        renderPage('Playtest Properties', playtestPage);
      });
    }
    action('playtest', 'Playtest Chart', () -> s.testSongInPlayState(false));
    action('playtest-minimal', 'Playtest Chart (Minimal)', () -> s.testSongInPlayState(true));
  }
}
#end
