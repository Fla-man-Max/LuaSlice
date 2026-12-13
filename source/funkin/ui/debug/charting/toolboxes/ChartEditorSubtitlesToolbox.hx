package funkin.ui.debug.charting.toolboxes;

#if FEATURE_CHART_EDITOR
import funkin.util.SRTUtil.SubtitleEntry;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.events.UIEvent;

/**
 * The toolbox which lists the subtitles of the current variation and lets you change, add and remove them.
 * The changes show in the editor's subtitles right away and are kept while the editor is open.
 */
// @:nullSafety // TODO: Fix null safety when used with HaxeUI build macros.
@:access(funkin.ui.debug.charting.ChartEditorState)
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/chart-editor/toolboxes/subtitles.xml'))
class ChartEditorSubtitlesToolbox extends ChartEditorBaseToolbox
{
  static final NEW_SUBTITLE_LENGTH:Float = 3000;

  var inputSubtitle:DropDown;
  var inputSubtitleText:TextField;
  var inputStartTimeStamp:NumberStepper;
  var inputEndTimeStamp:NumberStepper;
  var createSubtitle:Button;
  var removeSubtitle:Button;

  /**
   * Set while the controls are being filled in, so that does not count as an edit.
   */
  var refreshing:Bool = false;

  private function new(chartEditorState2:ChartEditorState)
  {
    super(chartEditorState2);

    initialize();

    this.onDialogClosed = onClose;
  }

  function onClose(event:UIEvent):Void
  {
    chartEditorState.menubarItemToggleToolboxSubtitles.selected = false;
  }

  function initialize():Void
  {
    inputSubtitle.onChange = function(event:UIEvent)
    {
      if (refreshing) return;
      fillFields();
    };

    inputStartTimeStamp.onChange = function(event:UIEvent)
    {
      var entry:Null<SubtitleEntry> = selectedEntry();
      if (refreshing || entry == null) return;
      entry.start = inputStartTimeStamp.pos;
      sortAndSelect(entry);
    };

    inputEndTimeStamp.onChange = function(event:UIEvent)
    {
      var entry:Null<SubtitleEntry> = selectedEntry();
      if (refreshing || entry == null) return;
      entry.end = inputEndTimeStamp.pos;
      changed(inputSubtitle.selectedIndex);
    };

    inputSubtitleText.onChange = function(event:UIEvent)
    {
      var entry:Null<SubtitleEntry> = selectedEntry();
      if (refreshing || entry == null) return;
      entry.text = inputSubtitleText.text ?? '';
      changed(inputSubtitle.selectedIndex);
    };

    createSubtitle.onClick = function(_:UIEvent)
    {
      var start:Float = chartEditorState.scrollPositionInMs + chartEditorState.playheadPositionInMs;
      var entry:SubtitleEntry = new SubtitleEntry(0, start, start + NEW_SUBTITLE_LENGTH, 'Subtitle');
      entries().push(entry);
      sortAndSelect(entry);
      fillFields();
    };

    removeSubtitle.onClick = function(_:UIEvent)
    {
      var entry:Null<SubtitleEntry> = selectedEntry();
      if (entry == null) return;
      var index:Int = inputSubtitle.selectedIndex;
      entries().remove(entry);
      chartEditorState.currentSongSubtitles.renumber();
      changed(index);
      fillFields();
    };

    refresh();
  }

  function entries():Array<SubtitleEntry>
  {
    return chartEditorState.currentSongSubtitles.data;
  }

  function selectedEntry():Null<SubtitleEntry>
  {
    var index:Int = inputSubtitle.selectedIndex;
    var list:Array<SubtitleEntry> = entries();
    return index >= 0 && index < list.length ? list[index] : null;
  }

  function describe(entry:SubtitleEntry):String
  {
    return '${Std.int(entry.start)} ms --> ${Std.int(entry.end)} ms : ${entry.text}';
  }

  function fillDropdown(selectIndex:Int):Void
  {
    var list:Array<SubtitleEntry> = entries();
    refreshing = true;
    inputSubtitle.dataSource.clear();
    for (index in 0...list.length) inputSubtitle.dataSource.add({id: '$index', text: describe(list[index])});
    if (list.length > 0) inputSubtitle.selectedIndex = Std.int(Math.max(0, Math.min(selectIndex, list.length - 1)));
    refreshing = false;
  }

  function fillFields():Void
  {
    var entry:Null<SubtitleEntry> = selectedEntry();
    refreshing = true;
    inputSubtitleText.text = entry != null ? entry.text : '';
    inputStartTimeStamp.pos = entry != null ? entry.start : 0;
    inputEndTimeStamp.pos = entry != null ? entry.end : 0;
    inputSubtitleText.disabled = entry == null;
    inputStartTimeStamp.disabled = entry == null;
    inputEndTimeStamp.disabled = entry == null;
    removeSubtitle.disabled = entry == null;
    refreshing = false;
  }

  function sortAndSelect(entry:SubtitleEntry):Void
  {
    entries().sort(function(a:SubtitleEntry, b:SubtitleEntry):Int return a.start < b.start ? -1 : (a.start > b.start ? 1 : 0));
    chartEditorState.currentSongSubtitles.renumber();
    changed(entries().indexOf(entry));
  }

  function changed(selectIndex:Int):Void
  {
    chartEditorState.subtitles?.assignSubtitlesData(chartEditorState.currentSongSubtitles, chartEditorState.audioInstTrack);
    fillDropdown(selectIndex);
  }

  public override function refresh():Void
  {
    fillDropdown(inputSubtitle.selectedIndex);
    fillFields();
  }

  public static function build(chartEditorState:ChartEditorState):ChartEditorSubtitlesToolbox
  {
    return new ChartEditorSubtitlesToolbox(chartEditorState);
  }
}
#end
