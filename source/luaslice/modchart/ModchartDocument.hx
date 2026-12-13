package luaslice.modchart;

import luaslice.modchart.ModchartData.ModchartEvent;

private typedef Snapshot =
{
  var events:Array<ModchartEvent>;
  var revision:Int;
}

/**
 * A modchart file being edited: its events, undo history and unsaved state.
 *
 * Events are never changed in place. To edit one, pass a changed copy to `replace`; this is what lets
 * the history keep plain lists of events.
 */
class ModchartDocument
{
  static inline var MAXIMUM_HISTORY:Int = 200;

  /**
   * The events being edited, sorted by beat. On one beat, instant changes come first, so that
   * "jump, then ease from there" works whatever order they were made in. Do not modify this list.
   */
  public var events(default, null):Array<ModchartEvent> = [];

  public var difficulty(default, null):String;

  /**
   * Whether the file gives this difficulty its own events, which are then the ones edited.
   */
  public var usesDifficultyOverride(default, null):Bool = false;

  /**
   * The file as loaded. Everything that is not being edited is written back from here.
   */
  var root:Dynamic = {};

  var undoStack:Array<Snapshot> = [];
  var redoStack:Array<Snapshot> = [];
  var revision:Int = 0;
  var lastRevision:Int = 0;
  var savedRevision:Int = 0;
  var mergeKey:Null<String> = null;

  public var isDirty(get, never):Bool;

  function get_isDirty():Bool
  {
    return revision != savedRevision;
  }

  /**
   * Changes whenever the events do, also through undo and redo.
   */
  public var currentRevision(get, never):Int;

  function get_currentRevision():Int
  {
    return revision;
  }

  public var canUndo(get, never):Bool;

  function get_canUndo():Bool
  {
    return undoStack.length > 0;
  }

  public var canRedo(get, never):Bool;

  function get_canRedo():Bool
  {
    return redoStack.length > 0;
  }

  public function new(difficulty:String)
  {
    this.difficulty = difficulty;
  }

  /**
   * @param warnings Receives a message for everything that was left out. Saving the document would
   * remove those entries from the file.
   * @throws String When the file as a whole cannot be used.
   */
  public static function load(contents:String, difficulty:String, warnings:Array<String>):ModchartDocument
  {
    var parsed:Array<ModchartEvent> = ModchartData.parse(contents, difficulty, warnings);
    var document = new ModchartDocument(difficulty);
    document.root = haxe.Json.parse(contents);

    var difficulties:Dynamic = Reflect.field(document.root, 'difficulties');
    var own:Dynamic = difficulties == null ? null : Reflect.field(difficulties, difficulty);
    document.usesDifficultyOverride = own != null && Type.typeof(own) == TObject;

    document.events = sort(parsed);
    return document;
  }

  public static function copyEvent(event:ModchartEvent):ModchartEvent
  {
    return {
      beat: event.beat,
      duration: event.duration,
      mod: event.mod,
      value: event.value,
      ease: event.ease,
      strumline: event.strumline,
      lane: event.lane
    };
  }

  public function add(added:Array<ModchartEvent>):Void
  {
    change([], added);
  }

  public function remove(removed:Array<ModchartEvent>):Void
  {
    change(removed, []);
  }

  /**
   * @param key Changes in a row with the same key, such as the steps of one drag, undo together.
   * `endGesture` closes the group.
   */
  public function replace(removed:Array<ModchartEvent>, added:Array<ModchartEvent>, ?key:String):Void
  {
    change(removed, added, key);
  }

  public function endGesture():Void
  {
    mergeKey = null;
  }

  public function undo():Bool
  {
    return travel(undoStack, redoStack);
  }

  public function redo():Bool
  {
    return travel(redoStack, undoStack);
  }

  public function markSaved():Void
  {
    savedRevision = revision;
    mergeKey = null;
  }

  function change(removed:Array<ModchartEvent>, added:Array<ModchartEvent>, ?key:String):Void
  {
    if (removed.length == 0 && added.length == 0) return;

    if (key == null || key != mergeKey)
    {
      undoStack.push({events: events, revision: revision});
      if (undoStack.length > MAXIMUM_HISTORY) undoStack.shift();
    }
    mergeKey = key;
    redoStack.resize(0);

    var next:Array<ModchartEvent> = [for (event in events) if (removed.indexOf(event) < 0) event];
    for (event in added)
      next.push(event);
    events = sort(next);
    revision = ++lastRevision;
  }

  function travel(from:Array<Snapshot>, to:Array<Snapshot>):Bool
  {
    var snapshot:Null<Snapshot> = from.pop();
    if (snapshot == null) return false;

    to.push({events: events, revision: revision});
    events = snapshot.events;
    revision = snapshot.revision;
    mergeKey = null;
    return true;
  }

  static function sort(list:Array<ModchartEvent>):Array<ModchartEvent>
  {
    var result:Array<ModchartEvent> = list.copy();
    haxe.ds.ArraySort.sort(result, compare);
    return result;
  }

  static function compare(first:ModchartEvent, second:ModchartEvent):Int
  {
    if (first.beat != second.beat) return first.beat < second.beat ? -1 : 1;
    var firstEases:Int = first.duration > 0 ? 1 : 0;
    var secondEases:Int = second.duration > 0 ? 1 : 0;
    return firstEases - secondEases;
  }

  /**
   * @return The whole file as JSON, one event per line.
   */
  public function serialize():String
  {
    var fields:Array<String> = ['  "version": ' + quote(Reflect.field(root, 'version') ?? ModchartData.VERSION)];

    for (name in sortedFields(root))
    {
      if (name == 'version' || name == 'events' || name == 'difficulties') continue;
      fields.push('  ${quote(name)}: ${haxe.Json.stringify(Reflect.field(root, name))}');
    }

    var edited:Array<Dynamic> = [for (event in events) toJson(event)];
    var shared:Null<Array<Dynamic>> = usesDifficultyOverride ? Reflect.field(root, 'events') : edited;
    fields.push('  "events": ' + writeEvents(shared ?? [], '  '));

    var difficulties:Dynamic = Reflect.field(root, 'difficulties');
    if (difficulties != null)
    {
      var entries:Array<String> = [];
      for (name in sortedFields(difficulties))
      {
        var entry:Dynamic = Reflect.field(difficulties, name);
        var list:Dynamic = (usesDifficultyOverride && name == difficulty) ? edited : Reflect.field(entry, 'events');
        if (Std.isOfType(list, Array)) entries.push('    ${quote(name)}: {\n      "events": ' + writeEvents(list, '      ') + '\n    }');
        else
          entries.push('    ${quote(name)}: ${haxe.Json.stringify(entry)}');
      }
      fields.push('  "difficulties": {\n' + entries.join(',\n') + '\n  }');
    }

    return '{\n' + fields.join(',\n') + '\n}\n';
  }

  static function writeEvents(list:Array<Dynamic>, indent:String):String
  {
    if (list.length == 0) return '[]';
    var lines:Array<String> = [for (entry in list) '$indent  ' + writeEvent(entry)];
    return '[\n' + lines.join(',\n') + '\n$indent]';
  }

  static final FIELD_ORDER:Array<String> = ['beat', 'duration', 'mod', 'value', 'ease', 'strumline', 'lane'];

  static function writeEvent(entry:Dynamic):String
  {
    if (entry == null || Type.typeof(entry) != TObject) return haxe.Json.stringify(entry);

    var names:Array<String> = [for (name in FIELD_ORDER) if (Reflect.hasField(entry, name)) name];
    for (name in sortedFields(entry))
      if (FIELD_ORDER.indexOf(name) < 0) names.push(name);

    var parts:Array<String> = [for (name in names) '${quote(name)}: ${haxe.Json.stringify(Reflect.field(entry, name))}'];
    return '{ ' + parts.join(', ') + ' }';
  }

  /**
   * Leaves out everything that is at its default.
   */
  static function toJson(event:ModchartEvent):Dynamic
  {
    var result:Dynamic = {beat: round(event.beat), mod: ModchartMod.NAMES[(event.mod : Int)], value: round(event.value)};
    if (event.duration > 0)
    {
      Reflect.setField(result, 'duration', round(event.duration));
      if (event.ease != 'linear') Reflect.setField(result, 'ease', event.ease);
    }
    if (event.strumline != ModchartData.BOTH) Reflect.setField(result, 'strumline', event.strumline == ModchartData.PLAYER ? 'player' : 'opponent');
    if (event.lane != ModchartData.ALL_LANES) Reflect.setField(result, 'lane', event.lane);
    return result;
  }

  static function round(value:Float):Float
  {
    return Math.fround(value * 10000) / 10000;
  }

  static function sortedFields(value:Dynamic):Array<String>
  {
    var names:Array<String> = Reflect.fields(value);
    names.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return names;
  }

  static inline function quote(text:String):String
  {
    return haxe.Json.stringify(text);
  }
}
