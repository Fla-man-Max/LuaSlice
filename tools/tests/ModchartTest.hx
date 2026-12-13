import luaslice.modchart.ModchartData;
import luaslice.modchart.ModchartData.ModchartEvent;
import luaslice.modchart.ModchartDocument;
import luaslice.modchart.ModchartTimelineView;
import luaslice.modchart.ModchartHoldMesh;
import luaslice.modchart.ModchartHoldMesh.ModchartHoldPoint;
import luaslice.modchart.ModchartHoldMesh.ModchartHoldShape;
import luaslice.modchart.ModchartModifiers;
import luaslice.modchart.ModchartModifiers.ModchartFrame;
import luaslice.modchart.ModchartModifiers.ModchartGeometry;
import luaslice.modchart.ModchartModifiers.ModchartTransform;
import luaslice.modchart.ModchartTimeline;

class ModchartTest
{
  static var checks:Int = 0;

  static function main():Void
  {
    parsing();
    timeline();
    modifiers();
    holdMesh();
    document();
    timelineView();
    Sys.println('PASS: $checks modchart checks (parsing, difficulty overrides, seeking, interruptions, lane targets, modifiers, perspective, bent holds, editing, saving and the timeline)');
  }

  static function document():Void
  {
    final fresh = new ModchartDocument('normal');
    check(!fresh.isDirty && !fresh.canUndo && !fresh.canRedo && !fresh.undo(), 'a new document is clean');

    final first = event(4, 2, X, 10);
    final jump = event(4, 0, X, 50);
    final early = event(1, 0, Y, 3);
    fresh.add([first]);
    fresh.add([jump, early]);
    check(fresh.events[0] == early && fresh.events[1] == jump && fresh.events[2] == first, 'sorted by beat, instant first');
    check(fresh.isDirty && fresh.canUndo, 'adding marks it unsaved');

    fresh.undo();
    check(fresh.events.length == 1 && fresh.canRedo, 'undo');
    fresh.redo();
    check(fresh.events.length == 3, 'redo');
    fresh.undo();
    fresh.undo();
    check(fresh.events.length == 0 && !fresh.isDirty, 'undoing everything is clean again');
    fresh.add([first]);
    check(!fresh.canRedo, 'a new change drops the redo history');

    // One drag is one undo step.
    var dragged = first;
    for (step in 1...6)
    {
      final next = ModchartDocument.copyEvent(dragged);
      next.beat = 4 + step;
      fresh.replace([dragged], [next], 'drag');
      dragged = next;
    }
    check(first.beat == 4, 'events are never changed in place');
    fresh.undo();
    check(fresh.events[0] == first, 'a whole drag undoes at once');
    fresh.redo();
    check(fresh.events[0].beat == 9, 'and redoes at once');
    fresh.endGesture();
    final after = ModchartDocument.copyEvent(fresh.events[0]);
    after.beat = 20;
    fresh.replace([fresh.events[0]], [after], 'drag');
    fresh.undo();
    check(fresh.events[0].beat == 9, 'the next drag is its own step');

    fresh.markSaved();
    check(!fresh.isDirty, 'saved');
    fresh.undo();
    check(fresh.isDirty, 'undoing past a save is unsaved');
    fresh.redo();
    check(!fresh.isDirty, 'and back is clean');

    final source = '{"version": "1.0.0", "generatedBy": "me", "events": [
      {"beat": 8, "mod": "drunk", "value": 1, "duration": 2, "ease": "sineInOut", "strumline": "player", "lane": 2},
      {"beat": 0, "mod": "x", "value": 0.1}
    ], "difficulties": {"hard": {"events": [{"beat": 3, "mod": "flip", "value": 1, "note": "keep me"}]}}}';

    final shared = ModchartDocument.load(source, 'normal', []);
    check(!shared.usesDifficultyOverride && shared.events.length == 2 && !shared.isDirty, 'loading the shared events');
    final text = shared.serialize();
    final reread = ModchartData.parse(text, 'normal', []);
    check(reread.length == 2 && reread[1].ease == 'sineInOut' && reread[1].strumline == ModchartData.PLAYER && reread[1].lane == 2, 'saving keeps every field');
    near(reread[0].value, 0.1, 'and numbers');
    check(ModchartData.parse(text, 'hard', [])[0].mod == FLIP, 'and the other difficulty');
    check(text.indexOf('"generatedBy": "me"') >= 0 && text.indexOf('keep me') >= 0, 'and fields it does not know');
    check(text.indexOf('{ "beat": 0, "mod": "x", "value": 0.1 }') >= 0, 'one event per line, without defaults');
    check(ModchartDocument.load(text, 'normal', []).serialize() == text, 'saving twice gives the same file');

    final hard = ModchartDocument.load(source, 'hard', []);
    check(hard.usesDifficultyOverride && hard.events.length == 1, 'loading a difficulty');
    hard.add([event(5, 0, Z, 100)]);
    final hardText = hard.serialize();
    check(ModchartData.parse(hardText, 'hard', []).length == 2, 'edits go to that difficulty');
    check(ModchartData.parse(hardText, 'normal', []).length == 2, 'and the shared events stay');

    final empty = new ModchartDocument('normal');
    check(ModchartData.parse(empty.serialize(), 'normal', []).length == 0, 'an empty document is a valid file');
  }

  static function timelineView():Void
  {
    final view = new ModchartTimelineView();
    view.x = 100;
    view.y = 500;
    view.width = 800;
    view.rowHeight = 20;
    view.pixelsPerBeat = 50;
    view.scrollBeat = 0;

    near(view.beatToX(4), 300, 'beat to pixel');
    near(view.xToBeat(300), 4, 'pixel to beat');
    check(view.rowAt(499) == -1 && view.rowAt(500) == 0 && view.rowAt(521) == 1 && view.rowAt(500 + view.height) == -1, 'rows');
    near(ModchartTimelineView.snap(3.13, 0.25), 3.25, 'snap');
    near(ModchartTimelineView.snap(-0.9, 0.5), -1, 'snap before the song');
    near(ModchartTimelineView.snap(3.13, 0), 3.13, 'no snap');

    final eased = event(4, 2, Y, 1);
    final instant = event(4, 0, Y, 2);
    final events = [eased, instant, event(4, 0, X, 1)];
    var hits = view.hitTest(events, 302, 530);
    check(hits.length == 2 && hits[0].event == instant && hits[1].event == eased, 'overlapping blocks are all found, the top one first');
    hits = view.hitTest(events, 397, 530);
    check(hits.length == 1 && hits[0].onEnd, 'the end of a block resizes it');
    check(!view.hitTest(events, 350, 530)[0].onEnd, 'the middle moves it');
    check(view.hitTest(events, 450, 530).length == 0 && view.hitTest(events, 302, 570).length == 0, 'empty places');

    view.zoomAt(300, 2);
    near(view.pixelsPerBeat, 100, 'zoom');
    near(view.xToBeat(300), 4, 'the beat under the mouse stays');
    view.zoomAt(300, 1000);
    near(view.pixelsPerBeat, ModchartTimelineView.MAXIMUM_ZOOM, 'zoom limit');
    view.scrollTo(-100);
    near(view.scrollBeat, ModchartTimelineView.FIRST_BEAT, 'scroll limit');

    view.pixelsPerBeat = 50;
    view.scrollBeat = 0;
    view.follow(8);
    near(view.scrollBeat, 0, 'a visible playhead does not scroll');
    view.follow(30);
    near(view.scrollBeat, 26.8, 'a playhead that left turns the page');
  }

  static function holdMesh():Void
  {
    final mesh = new ModchartHoldMesh();
    final shape = new ModchartHoldShape();
    shape.length = 200;
    shape.textureHeight = 100;
    shape.endOffset = 0.5;
    shape.bottomClip = 0.9;
    shape.bodyU = 0.25;
    shape.columnWidth = 0.125;

    // A straight downward path has to match what `SustainTrail.updateClipping` draws.
    final straight = (along:Float, point:ModchartHoldPoint) ->
    {
      point.x = 100;
      point.y = 50 + along;
      point.width = 20;
    };
    mesh.build(shape, straight);

    // 150 pixels of body in 7 pieces, then 90 of end cap in 4.
    check(mesh.vertices.length == (8 + 5) * 4, 'rows, got ${mesh.vertices.length / 4}');
    check(mesh.uvs.length == mesh.vertices.length, 'one texture coordinate per vertex');
    check(mesh.indices.length == (7 + 4) * 6, 'two triangles per piece');
    for (index in mesh.indices)
      if (index < 0 || index >= mesh.vertices.length / 2) throw 'Failed: index $index out of range';

    vertex(mesh, 0, 90, 50, 0.25, -1.5, 'head of the body, left');
    vertex(mesh, 1, 110, 50, 0.375, -1.5, 'head of the body, right');
    vertex(mesh, 14, 90, 200, 0.25, 0, 'end of the body');
    vertex(mesh, 16, 90, 200, 0.375, 0, 'start of the end cap');
    vertex(mesh, 25, 110, 290, 0.5, 0.9, 'tip of the end cap');
    check(mesh.minX == 90 && mesh.maxX == 110 && mesh.minY == 50 && mesh.maxY == 290, 'bounds');

    shape.length = 30;
    mesh.build(shape, straight);
    vertex(mesh, 0, 90, 50, 0.375, 0.2, 'a short hold is only the bottom of the cap');
    check(Math.abs(mesh.maxY - (50 + 70)) < 0.0001, 'and ends at the same overhang');

    shape.length = 200;
    shape.visibleFrom = 40;
    shape.visibleTo = 100;
    mesh.build(shape, straight);
    vertex(mesh, 0, 90, 90, 0.25, -1.1, 'only the visible stretch is built, with the same texture mapping');
    check(Math.abs(mesh.maxY - 150) < 0.0001, 'and stops at its end');

    shape.visibleFrom = 500;
    shape.visibleTo = 600;
    mesh.build(shape, straight);
    check(mesh.isEmpty, 'nothing in view, nothing to draw');

    shape.visibleFrom = Math.NEGATIVE_INFINITY;
    shape.visibleTo = Math.POSITIVE_INFINITY;
    mesh.build(shape, (along, point) ->
    {
      point.x = 100 + along;
      point.y = 500 - along;
      point.width = 20;
    });
    vertex(mesh, 0, 90, 500, 0.25, -1.5, 'a path going up keeps the left edge on the left');
    check(mesh.minY == 260 && mesh.maxX == 350, 'bounds follow the curve');

    shape.length = 100000;
    mesh.build(shape, straight);
    check(mesh.vertices.length <= (129 + 5) * 4, 'an endless hold stays cheap');

    shape.length = 0;
    mesh.build(shape, straight);
    check(mesh.isEmpty, 'no length, no mesh');
  }

  static function vertex(mesh:ModchartHoldMesh, index:Int, x:Float, y:Float, u:Float, v:Float, label:String):Void
  {
    near(mesh.vertices[index * 2], x, '$label x');
    near(mesh.vertices[index * 2 + 1], y, '$label y');
    near(mesh.uvs[index * 2], u, '$label u');
    near(mesh.uvs[index * 2 + 1], v, '$label v');
  }

  static function parsing():Void
  {
    final warnings:Array<String> = [];
    final events = ModchartData.parse('{"version": "1.0.0", "events": [
      {"beat": 1, "mod": "drunk", "value": 1},
      {"beat": 2, "mod": "nope", "value": 1},
      {"beat": "3", "mod": "x", "value": 1},
      {"beat": 4, "mod": "x", "value": 1, "lane": 4},
      {"beat": 5, "mod": "x", "value": 1, "lane": 1.5},
      {"beat": 6, "mod": "x", "value": 1, "strumline": "dad"},
      {"beat": 7, "mod": "x", "value": 1, "duration": -2},
      5
    ], "difficulties": {"hard": {"events": [{"beat": 0, "mod": "flip", "value": 1}]}}}', 'normal', warnings);
    check(events.length == 2, 'only the valid events survive');
    check(events[0].ease == 'linear' && events[0].strumline == ModchartData.BOTH && events[0].lane == ModchartData.ALL_LANES, 'defaults');
    check(events[1].duration == 0, 'a bad duration becomes 0');
    check(warnings.length == 7, 'every problem is reported, got ${warnings.length}');

    final hard = ModchartData.parse('{"version": "1.2.0", "events": [], "difficulties": {"hard": {"events": [{"beat": 0, "mod": "flip", "value": 1}]}}}',
      'hard', []);
    check(hard.length == 1 && hard[0].mod == FLIP, 'a difficulty replaces the shared events');

    throws(() -> ModchartData.parse('{"version": "2.0.0", "events": []}', 'normal', []), 'a newer major version is refused');
    throws(() -> ModchartData.parse('{"events": []}', 'normal', []), 'the version is required');
    throws(() -> ModchartData.parse('[]', 'normal', []), 'the root must be an object');
    throws(() -> ModchartData.parse('{"version": "1.0.0", "events": {}}', 'normal', []), 'events must be a list');
  }

  static function timeline():Void
  {
    // Deliberately out of order.
    final line = build([
      event(8, 0, X, 0),
      event(4, 4, X, 100),
      event(16, 0, Y, 50, ModchartData.OPPONENT, 2),
      event(20, 0, Z, 1),
      event(20, 4, Z, 0),
      event(30, 8, ANGLE, 80),
      event(34, 4, ANGLE, 0),
      event(-4, 2, DRUNK, 1)
    ]);
    near(line.valueAt(X, 0, 0, 0), 0, 'before the first event');
    near(line.valueAt(X, 0, 0, 6), 50, 'halfway');
    near(line.valueAt(X, 0, 0, 7.999), 99.975, 'almost done');
    near(line.valueAt(X, 0, 0, 8), 0, 'the next event takes over');
    near(line.valueAt(X, 0, 0, 5), 25, 'seeking backwards needs no replay');
    near(line.valueAt(X, 1, 3, 6), 50, 'both strumlines and every lane by default');

    near(line.valueAt(Y, ModchartData.OPPONENT, 2, 17), 50, 'targeted lane');
    near(line.valueAt(Y, ModchartData.OPPONENT, 1, 17), 0, 'other lane');
    near(line.valueAt(Y, ModchartData.PLAYER, 2, 17), 0, 'other strumline');

    near(line.valueAt(Z, 0, 0, 20), 1, 'jump, then ease from there');
    near(line.valueAt(Z, 0, 0, 22), 0.5, 'jump, then ease from there, halfway');

    near(line.valueAt(ANGLE, 0, 0, 34), 40, 'an interrupted ease keeps its value');
    near(line.valueAt(ANGLE, 0, 0, 36), 20, 'and the new one starts from it');

    near(line.valueAt(DRUNK, 0, 0, -3), 0.5, 'countdown beats');

    final warnings:Array<String> = [];
    final curved = new ModchartTimeline([event(0, 2, X, 10, ModchartData.BOTH, ModchartData.ALL_LANES, 'square'),
      event(0, 2, Y, 10, ModchartData.BOTH, ModchartData.ALL_LANES, 'missing')], name -> name == 'square' ? (t -> t * t) : null, warnings);
    near(curved.valueAt(X, 0, 0, 1), 2.5, 'the easing function is used');
    near(curved.valueAt(Y, 0, 0, 1), 5, 'an unknown ease is linear');
    check(warnings.length == 1, 'and is reported once');
    check(build([]).isEmpty && !curved.isEmpty, 'isEmpty');
  }

  static function modifiers():Void
  {
    final geometry = new ModchartGeometry();
    geometry.laneCenterX = [700, 812, 924, 1036];
    geometry.laneCenterY = [100, 100, 100, 100];
    final out = new ModchartTransform();

    var frame = sample([]);
    ModchartModifiers.apply(out, frame, geometry, 2, 300);
    check(out.x == 0 && out.y == 0 && out.z == 0 && out.angle == 0 && out.scale == 1 && out.alpha == 1, 'an idle modchart changes nothing');

    frame = sample([event(0, 0, FLIP, 1)]);
    ModchartModifiers.apply(out, frame, geometry, 0, 0);
    near(out.x, 336, 'flip moves the first lane to the last');

    frame = sample([event(0, 0, INVERT, 1)]);
    ModchartModifiers.apply(out, frame, geometry, 1, 0);
    near(out.x, -112, 'invert swaps neighbours');

    frame = sample([event(0, 0, REVERSE, 1)]);
    ModchartModifiers.apply(out, frame, geometry, 0, 0);
    near(100 + out.y, 620, 'reverse mirrors the receptor');
    ModchartModifiers.apply(out, frame, geometry, 0, 200);
    near(100 + 200 + out.y, 420, 'and notes come from above it');

    geometry.downscroll = true;
    geometry.laneCenterY = [620, 620, 620, 620];
    ModchartModifiers.apply(out, frame, geometry, 0, 200);
    near(620 - 200 + out.y, 300, 'reverse also works in downscroll');
    geometry.downscroll = false;
    geometry.laneCenterY = [100, 100, 100, 100];

    frame = sample([event(0, 0, SCALE, -3), event(0, 0, STEALTH, 0.25)]);
    ModchartModifiers.apply(out, frame, geometry, 0, 0);
    check(out.scale == 0, 'scale never goes negative');
    near(out.alpha, 0.75, 'stealth');

    near(ModchartModifiers.beatPulse(0), 1, 'beat peaks on the beat');
    near(ModchartModifiers.beatPulse(1), -1, 'and alternates');
    near(ModchartModifiers.beatPulse(-1), -1, 'also during the countdown');
    near(ModchartModifiers.beatPulse(0.5), 0, 'and rests between beats');

    frame = sample([event(0, 0, Z, 500)]);
    ModchartModifiers.apply(out, frame, geometry, 0, 0);
    ModchartModifiers.project(out, geometry, 700, 100);
    near(out.scale, 2, 'closer is bigger');
    near(700 + out.x, 760, 'away from the middle, horizontally');
    near(100 + out.y, -160, 'and vertically');
    near(out.depth, 500, 'the depth is kept for draw order');
    check(!frame.isIdle(0), 'an animated lane is not idle');
    check(sample([event(0, 0, X, 5, ModchartData.BOTH, 2)]).isIdle(1), 'an untouched lane is idle');

    frame = sample([event(0, 0, Z, 5000)]);
    ModchartModifiers.apply(out, frame, geometry, 0, 0);
    ModchartModifiers.project(out, geometry, 700, 100);
    near(out.scale, 10, 'passing the viewer stays finite');
  }

  static function sample(events:Array<ModchartEvent>):ModchartFrame
  {
    final frame = new ModchartFrame();
    frame.sample(build(events), 0, 0);
    return frame;
  }

  static function build(events:Array<ModchartEvent>):ModchartTimeline
  {
    return new ModchartTimeline(events, _ -> null);
  }

  static function event(beat:Float, duration:Float, mod:luaslice.modchart.ModchartMod, value:Float, strumline:Int = -1, lane:Int = -1,
      ease:String = 'linear'):ModchartEvent
  {
    return {
      beat: beat,
      duration: duration,
      mod: mod,
      value: value,
      ease: ease,
      strumline: strumline,
      lane: lane
    };
  }

  static function check(passed:Bool, label:String):Void
  {
    checks++;
    if (!passed) throw 'Failed: $label';
  }

  static function near(actual:Float, expected:Float, label:String):Void
  {
    check(Math.abs(actual - expected) < 0.0001, '$label (expected $expected, got $actual)');
  }

  static function throws(action:Void->Void, label:String):Void
  {
    var failed = false;
    try
      action()
    catch (_:Dynamic)
      failed = true;
    check(failed, label);
  }
}
