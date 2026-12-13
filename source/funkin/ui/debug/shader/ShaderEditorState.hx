package funkin.ui.debug.shader;

#if (FEATURE_HAXEUI && (windows || android))
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.util.FlxSpriteUtil;
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEvent.UpdateScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.stage.Stage;
import funkin.ui.debug.shader.toolboxes.ShaderCodeToolbox;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import haxe.Json;
import haxe.io.Bytes;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.Box;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuCheckBox;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.core.Screen;
import openfl.filters.ShaderFilter;

typedef UniformInfo =
{
  var name:String;
  var type:String;
  var values:Array<Float>;
  var defaults:Array<Float>;
  var lo:Float;
  var hi:Float;
}

typedef KeyFrame =
{
  var t:Float;
  var v:Float;
  var ease:String;
}

typedef Track =
{
  var uniform:String;
  var keys:Array<KeyFrame>;
}

typedef SliderRef =
{
  var slider:HorizontalSlider;
  var value:Label;
}

@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/shader-editor/main-view.xml'))
class ShaderEditorState extends UIState
{
  static final UNIFORM_LINE:EReg = ~/^uniform\s+(?:(?:lowp|mediump|highp)\s+)?(float|int|bool|vec2|vec3|vec4)\s+([A-Za-z_][A-Za-z0-9_]*)\s*;\s*(?:\/\/(.*))?$/;
  static final DEFAULT_META:EReg = ~/default\s+((?:-?[0-9]*\.?[0-9]+\s*)+)/;
  static final RANGE_META:EReg = ~/range\s+(-?[0-9]*\.?[0-9]+)\s+(-?[0-9]*\.?[0-9]+)/;
  static final TIME_NAMES:Array<String> = ['iTime', 'time', 'uTime', 'u_time', 'iGlobalTime'];
  static final BEAT_NAMES:Array<String> = ['iBeat', 'uBeat', 'u_beat'];
  static final STEP_NAMES:Array<String> = ['iStep', 'uStep', 'u_step'];
  static final BPM_NAMES:Array<String> = ['iBPM', 'uBPM', 'u_bpm'];
  static final RESOLUTION_NAMES:Array<String> = ['iResolution', 'resolution', 'uResolution', 'u_resolution'];
  static final TARGETS:Array<String> = ['Whole screen', 'Boyfriend', 'Opponent', 'Girlfriend', 'All characters'];
  static final CURVE_EASE:String = 'sineInOut';
  static final CURVE_LEFT:Float = 44;
  static final CURVE_RIGHT:Float = 14;
  static final CURVE_TOP:Float = 28;
  static final CURVE_BOTTOM:Float = 24;
  static final BLANK_SHADER:String = '#pragma header\n\nuniform float amount; // default 1 range 0 2\n\nvoid main()\n{\n  vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);\n  gl_FragColor = vec4(color.rgb * amount, color.a);\n}\n';

  var menubar:MenuBar;
  var menuSavePreset:MenuItem;
  var menuLoadPreset:MenuItem;
  var menuExport:MenuItem;
  var menuExit:MenuItem;
  var menuReset:MenuItem;
  var menuShowCode:MenuCheckBox;
  var effectList:VBox;
  var shaderPicker:DropDown;
  var loadShader:Button;
  var previewArea:Box;
  var curveArea:Box;
  var targetDrop:DropDown;
  var uniformBox:VBox;
  var resetValues:Button;
  var stageDrop:DropDown;
  var bfDrop:DropDown;
  var dadDrop:DropDown;
  var gfDrop:DropDown;
  var loadScene:Button;
  var focusBf:Button;
  var focusDad:Button;
  var focusGf:Button;
  var focusStage:Button;
  var playingCheck:CheckBox;
  var loopCheck:CheckBox;
  var restartButton:Button;
  var bpmStepper:NumberStepper;
  var beatsStepper:NumberStepper;
  var curveTarget:DropDown;
  var clearCurve:Button;
  var shaderName:TextField;
  var exportButton:Button;
  var status:Label;

  var codeBox:ShaderCodeToolbox;
  var fragText:haxe.ui.components.TextArea;
  var vertText:haxe.ui.components.TextArea;
  var diagnostics:haxe.ui.components.TextArea;

  var camGame:FunkinCamera;
  var previewCam:FlxCamera;
  var curveCam:FlxCamera;
  var camHUD:FlxCamera;
  var stage:Null<Stage>;
  var curveSprite:FlxSprite;
  var playhead:FlxSprite;
  var curveTitle:FlxText;
  var activeShader:Null<FlxRuntimeShader>;
  var uniforms:Array<UniformInfo> = [];
  var tracks:Array<Track> = [];
  var keptValues:Map<String, Array<Float>> = [];
  var sliders:Map<String, SliderRef> = [];
  var autoTime:Array<String> = [];
  var autoBeat:Array<String> = [];
  var autoStep:Array<String> = [];
  var autoBpm:Array<String> = [];
  var autoResolution:Array<UniformInfo> = [];
  var timeValue:Float = 0;
  var dirty:Bool = false;
  var loading:Bool = false;
  var updatingUI:Bool = false;
  var zoomInButton:Button;
  var zoomOutButton:Button;
  var codeChanged:Bool = false;
  var codeIdle:Float = 0;
  var lastPreviewRect:String = '';
  var lastCurveRect:String = '';
  var curveDirty:Bool = true;
  var curveMin:Float = 0;
  var curveMax:Float = 1;
  var dragKey:Null<KeyFrame> = null;
  var currentEffect:String = '';
  var lastSignature:String = '';
  var lastCurveTargets:String = '';
  var baseZoom:Float = 1;
  var lastMouseX:Float = 0;
  var lastMouseY:Float = 0;
  var panning:Bool = false;

  override public function create():Void
  {
    FlxG.sound.music?.stop();
    camGame = new FunkinCamera();
    camGame.bgColor = 0xFF181919;
    previewCam = new FlxCamera(0, 0, 640, 360);
    previewCam.bgColor = 0xFF000000;
    curveCam = new FlxCamera(0, 0, 640, 200);
    curveCam.visible = false;
    curveCam.bgColor = 0xFF1B1B1D;
    camHUD = new FlxCamera();
    camHUD.bgColor.alpha = 0;
    FlxG.cameras.reset(camGame);
    FlxG.cameras.add(previewCam, false);
    FlxG.cameras.add(curveCam, false);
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
    menubar.paddingLeft = Std.int(Math.max(FlxG.width / 2 - 70, funkin.ui.FullScreenScaleMode.gameNotchSize.x));
    Screen.instance.addComponent(root);
    Cursor.show();

    curveSprite = new FlxSprite(0, 0);
    curveSprite.makeGraphic(640, 200, 0x00000000, true);
    curveSprite.cameras = [curveCam];
    add(curveSprite);
    playhead = new FlxSprite(0, 0);
    playhead.makeGraphic(2, 10, 0xFFFFFFFF, true);
    playhead.cameras = [curveCam];
    add(playhead);
    curveTitle = new FlxText(10, 4, 600, '', 14);
    curveTitle.font = funkin.assets.Paths.font('ui/fonts/Inconsolata Bold', 'ttf');
    curveTitle.cameras = [curveCam];
    add(curveTitle);

    codeBox = new ShaderCodeToolbox();
    fragText = codeBox.fragText;
    vertText = codeBox.vertText;
    diagnostics = codeBox.diagnostics;
    codeBox.left = 300;
    codeBox.top = 60;

    buildEffectList();
    fillDropdown(targetDrop, TARGETS);
    fillDropdown(stageDrop, sortedIds(StageRegistry.instance.listEntryIds()));
    var characters = sortedIds(CharacterRegistry.instance.listEntryIds());
    fillDropdown(bfDrop, characters);
    fillDropdown(dadDrop, characters);
    fillDropdown(gfDrop, characters);
    selectIfPresent(stageDrop, 'mainStage');
    selectIfPresent(bfDrop, 'bf');
    selectIfPresent(dadDrop, 'dad');
    selectIfPresent(gfDrop, 'gf');
    fillShaderPicker();
    wire();
    loadEffect(ShaderTemplates.NAMES[0]);
    loadSceneFromPickers();

    menuShowCode.onChange = _ -> codeBox.toggle(menuShowCode.selected);
    codeBox.onDialogClosed = _ ->
    {
      codeBox.dialogVisible = false;
      menuShowCode.selected = false;
    };
  }

  static function sortedIds(ids:Array<String>):Array<String>
  {
    var result = ids.copy();
    result.sort(Reflect.compare);
    return result;
  }

  static function fillDropdown(d:DropDown, values:Array<String>):Void
  {
    d.dataSource.clear();
    for (v in values) d.dataSource.add({text: v, id: v});
    d.selectedIndex = values.length > 0 ? 0 : -1;
  }

  static function selectIfPresent(d:DropDown, id:String):Void
  {
    for (i in 0...d.dataSource.size)
      if (d.dataSource.get(i)?.id == id)
      {
        d.selectedIndex = i;
        return;
      }
  }

  static function dropId(d:DropDown):String
  {
    return d.value?.id ?? '';
  }

  static function friendly(name:String):String
  {
    var spaced = StringTools.replace(~/([a-z0-9])([A-Z])/g.replace(name, "$1 $2"), '_', ' ');
    return spaced.charAt(0).toUpperCase() + spaced.substr(1);
  }

  function buildEffectList():Void
  {
    effectList.removeAllComponents();
    var custom = new Button();
    custom.text = '+ New Custom Shader';
    custom.percentWidth = 100;
    custom.onClick = _ -> confirmDiscard(() -> loadSource('Custom', BLANK_SHADER, ''));
    effectList.addComponent(custom);
    for (name in ShaderTemplates.NAMES)
    {
      var button = new Button();
      button.text = name;
      button.percentWidth = 100;
      button.onClick = _ -> confirmDiscard(() -> loadEffect(name));
      effectList.addComponent(button);
    }
  }

  function wire():Void
  {
    menuSavePreset.onClick = _ -> savePreset();
    menuLoadPreset.onClick = _ -> loadPreset();
    menuExport.onClick = _ -> exportProject();
    menuExit.onClick = _ -> confirmDiscard(leave);
    menuReset.onClick = _ -> resetUniforms();
    loadShader.onClick = _ -> confirmDiscard(() -> loadRegistered(dropId(shaderPicker)));
    zoomInButton.onClick = _ -> zoomAt(previewCam.x + previewCam.width / 2, previewCam.y + previewCam.height / 2, 1.25);
    zoomOutButton.onClick = _ -> zoomAt(previewCam.x + previewCam.width / 2, previewCam.y + previewCam.height / 2, 0.8);
    resetValues.onClick = _ -> resetUniforms();
    exportButton.onClick = _ -> exportProject();
    restartButton.onClick = _ -> timeValue = 0;
    loadScene.onClick = _ -> loadSceneFromPickers();
    focusBf.onClick = _ -> focusOn(stage?.getBoyfriend());
    focusDad.onClick = _ -> focusOn(stage?.getDad());
    focusGf.onClick = _ -> focusOn(stage?.getGirlfriend());
    focusStage.onClick = _ ->
    {
      previewCam.zoom = baseZoom * 0.6;
      var anchor = stage?.getGirlfriend() ?? stage?.getBoyfriend();
      if (anchor != null) previewCam.focusOn(anchor.cameraFocusPoint);
    };
    targetDrop.onChange = _ -> applyShader();
    curveTarget.onChange = _ -> curveDirty = true;
    beatsStepper.onChange = _ -> curveDirty = true;
    clearCurve.onClick = _ ->
    {
      var target = dropId(curveTarget);
      tracks = tracks.filter(t -> t.uniform != target);
      dirty = true;
      curveDirty = true;
    };
    fragText.onChange = _ -> codeEdited();
    vertText.onChange = _ -> codeEdited();
  }

  function codeEdited():Void
  {
    if (loading) return;
    dirty = true;
    codeChanged = true;
    codeIdle = 0;
  }

  function loadEffect(name:String):Void
  {
    var source = ShaderTemplates.fragment(name);
    if (source == null) return setStatus('Choose an effect first.');
    currentEffect = name;
    loadSource(ShaderTemplates.fileName(name), source, '');
    setStatus('Loaded effect "$name".');
  }

  function loadSource(name:String, frag:String, vert:String):Void
  {
    loading = true;
    fragText.text = frag;
    vertText.text = vert;
    shaderName.text = name == 'Custom' ? 'my-shader' : name;
    loading = false;
    keptValues = [];
    tracks = [];
    lastSignature = '';
    codeChanged = false;
    compile();
    curveDirty = true;
    dirty = false;
  }

  function fillShaderPicker():Void
  {
    var paths:Array<String> = [];
    for (asset in openfl.utils.Assets.list())
    {
      var normalized = StringTools.replace(asset, '\\', '/');
      if (StringTools.endsWith(normalized, '.frag')) paths.push(normalized);
    }
    #if sys
    if (sys.FileSystem.exists('mods/shaders') && sys.FileSystem.isDirectory('mods/shaders'))
    {
      for (file in sys.FileSystem.readDirectory('mods/shaders'))
        if (StringTools.endsWith(file, '.frag')) paths.push('mods/shaders/$file');
    }
    #end
    fillDropdown(shaderPicker, sortedIds(paths));
  }

  function readText(path:String):Null<String>
  {
    #if sys
    if (StringTools.startsWith(path, 'mods/')) return sys.FileSystem.exists(path) ? sys.io.File.getContent(path) : null;
    #end
    return openfl.utils.Assets.exists(path) ? openfl.utils.Assets.getText(path) : null;
  }

  function loadRegistered(path:String):Void
  {
    if (path == '') return setStatus('Choose a game shader first.');
    var frag = readText(path);
    if (frag == null) return setStatus('Could not read $path.');
    var vert = readText(StringTools.replace(path, '.frag', '.vert')) ?? '';
    var base = path.split('/').pop() ?? path;
    loadSource(StringTools.replace(base, '.frag', ''), frag, vert);
    setStatus('Loaded $path.');
  }

  function tryCompile(frag:String, vert:String):{shader:Null<FlxRuntimeShader>, error:String}
  {
    var s:FlxRuntimeShader;
    try
    {
      s = new FlxRuntimeShader(frag, vert == '' ? null : vert);
    }
    catch (e)
    {
      return {shader: null, error: Std.string(e)};
    }
    var context = FlxG.stage.context3D;
    if (context == null || context.isBGFX) return {shader: s, error: ''};
    try
    {
      @:privateAccess s.__context = context;
      @:privateAccess s.__initGL();
    }
    catch (e)
    {
      return {shader: null, error: Std.string(e)};
    }
    return {shader: s, error: ''};
  }

  function compile():Void
  {
    var result = tryCompile(fragText.text, vertText.text);
    if (result.shader == null)
    {
      activeShader = null;
      clearTargets();
      var message = cleanError(result.error, fragText.text);
      diagnostics.text = message;
      setStatus('Shader error, the effect is off until it is fixed: ' + message.split('\n')[0]);
      return;
    }
    diagnostics.text = 'Compiled without errors.';
    activeShader = result.shader;
    discoverUniforms();
    applyShader();
    setStatus('Ready.');
  }

  static function cleanError(raw:String, userSource:String):String
  {
    var lines = raw.split('\n');
    var userLines = [for (l in userSource.split('\n')) StringTools.trim(l)];
    var codeLine:EReg = ~/^\s*(\d+)\s*\|\s?(.*)$/;
    var results:Array<String> = [];
    for (i in 0...lines.length - 1)
    {
      if (!codeLine.match(lines[i])) continue;
      var text = StringTools.trim(codeLine.matched(2));
      var detail = StringTools.trim(StringTools.replace(lines[i + 1], '|', ''));
      if (detail.toLowerCase().indexOf('error') < 0) continue;
      var userIndex = text == '' ? -1 : userLines.indexOf(text);
      results.push((userIndex >= 0 ? 'Line ${userIndex + 1}: ' : '') + detail + (text != '' ? '   ->   ' + text : ''));
    }
    if (results.length > 0) return results.join('\n');
    var kept = [for (l in lines) if (StringTools.trim(l) != '' && l.toLowerCase().indexOf('warning') < 0) StringTools.trim(l)];
    return kept.length > 0 ? kept.join('\n') : raw;
  }

  static function stripBlockComments(source:String):String
  {
    return ~/\/\*[\s\S]*?\*\//g.replace(source, '');
  }

  function discoverUniforms():Void
  {
    for (u in uniforms) keptValues.set(u.name + ':' + u.type, u.values.copy());
    uniforms = [];
    autoTime = [];
    autoBeat = [];
    autoStep = [];
    autoBpm = [];
    autoResolution = [];
    var source = stripBlockComments(fragText.text) + '\n' + stripBlockComments(vertText.text);
    var seen:Map<String, Bool> = [];
    for (rawLine in source.split('\n'))
    {
      var line = StringTools.trim(rawLine);
      if (!UNIFORM_LINE.match(line)) continue;
      var type = UNIFORM_LINE.matched(1);
      var name = UNIFORM_LINE.matched(2);
      var meta = UNIFORM_LINE.matched(3) ?? '';
      if (seen.exists(name) || name == 'bitmap' || StringTools.startsWith(name, 'openfl_')) continue;
      seen.set(name, true);
      if (type == 'float' && TIME_NAMES.contains(name))
      {
        autoTime.push(name);
        continue;
      }
      if (type == 'float' && BEAT_NAMES.contains(name))
      {
        autoBeat.push(name);
        continue;
      }
      if (type == 'float' && STEP_NAMES.contains(name))
      {
        autoStep.push(name);
        continue;
      }
      if (type == 'float' && BPM_NAMES.contains(name))
      {
        autoBpm.push(name);
        continue;
      }
      if ((type == 'vec2' || type == 'vec3') && RESOLUTION_NAMES.contains(name))
      {
        autoResolution.push({name: name, type: type, values: [], defaults: [], lo: 0, hi: 0});
        continue;
      }
      var count = switch (type)
      {
        case 'vec2': 2;
        case 'vec3': 3;
        case 'vec4': 4;
        default: 1;
      };
      var isColor = name.toLowerCase().indexOf('color') >= 0 || name.toLowerCase().indexOf('tint') >= 0;
      var lo:Float = type == 'bool' ? 0 : (isColor ? 0 : 0);
      var hi:Float = type == 'bool' ? 1 : (isColor ? 1 : 4);
      if (RANGE_META.match(meta))
      {
        lo = Std.parseFloat(RANGE_META.matched(1));
        hi = Std.parseFloat(RANGE_META.matched(2));
      }
      var defaults:Array<Float> = [for (_ in 0...count) type == 'bool' ? 0.0 : (isColor ? 1.0 : 1.0)];
      if (DEFAULT_META.match(meta))
      {
        var parsed = [for (part in StringTools.trim(DEFAULT_META.matched(1)).split(' ')) if (part != '') Std.parseFloat(part)];
        for (i in 0...count) defaults[i] = parsed[i < parsed.length ? i : parsed.length - 1];
      }
      var initial = keptValues.get(name + ':' + type) ?? defaults.copy();
      uniforms.push({name: name, type: type, values: initial, defaults: defaults, lo: lo, hi: hi});
    }
    var signature = [for (u in uniforms) '${u.name}:${u.type}:${u.lo}:${u.hi}'].join(',');
    if (signature != lastSignature)
    {
      lastSignature = signature;
      buildUniformControls();
    }
    for (u in uniforms) applyUniform(u);
    fillCurveTargets();
  }

  function buildUniformControls():Void
  {
    uniformBox.removeAllComponents();
    sliders = [];
    if (uniforms.length == 0)
    {
      var none = new Label();
      none.text = 'This shader has no settings.';
      uniformBox.addComponent(none);
    }
    for (u in uniforms)
    {
      var title = new Label();
      title.text = friendly(u.name);
      uniformBox.addComponent(title);
      if (u.type == 'bool')
      {
        var box = new CheckBox();
        box.text = 'On';
        box.selected = u.values[0] != 0;
        box.onChange = _ ->
        {
          u.values[0] = box.selected ? 1 : 0;
          applyUniform(u);
        };
        uniformBox.addComponent(box);
        continue;
      }
      if (u.type == 'int')
      {
        var stepper = new NumberStepper();
        stepper.min = u.lo;
        stepper.max = Math.max(u.hi, 100);
        stepper.step = 1;
        stepper.precision = 0;
        stepper.pos = u.values[0];
        stepper.onChange = _ ->
        {
          u.values[0] = stepper.pos;
          applyUniform(u);
        };
        uniformBox.addComponent(stepper);
        continue;
      }
      var lowerName:String = u.name.toLowerCase();
      if (u.values.length >= 3 && u.hi <= 1 && u.lo >= 0 && (lowerName.indexOf('color') >= 0 || lowerName.indexOf('tint') >= 0))
      {
        var picker = new haxe.ui.components.popups.ColorPickerPopup();
        picker.percentWidth = 100;
        picker.selectedItem = (Std.int(u.values[0] * 255) << 16) | (Std.int(u.values[1] * 255) << 8) | Std.int(u.values[2] * 255);
        picker.onChange = _ ->
        {
          if (updatingUI) return;
          var color:Int = picker.selectedItem;
          var parts:Array<Float> = [((color >> 16) & 0xFF) / 255, ((color >> 8) & 0xFF) / 255, (color & 0xFF) / 255];
          updatingUI = true;
          for (i in 0...3)
          {
            u.values[i] = parts[i];
            var entry = sliders.get(targetName(u, i));
            if (entry != null)
            {
              entry.slider.pos = parts[i];
              entry.value.text = Std.string(Math.round(parts[i] * 100) / 100);
            }
          }
          updatingUI = false;
          applyUniform(u);
        };
        uniformBox.addComponent(picker);
        continue;
      }
      var labels = u.values.length > 1 ? (u.hi <= 1 && u.lo >= 0 && (lowerName.indexOf('color') >= 0 || lowerName.indexOf('tint') >= 0) ? ['R', 'G', 'B', 'A'] : ['X', 'Y', 'Z', 'W']) : [''];
      for (i in 0...u.values.length)
      {
        var row = new HBox();
        var label = new Label();
        label.text = labels[i];
        label.width = 18;
        label.verticalAlign = 'center';
        row.addComponent(label);
        var slider = new HorizontalSlider();
        slider.min = u.lo;
        slider.max = u.hi;
        slider.step = (u.hi - u.lo) / 200;
        slider.precision = 3;
        slider.pos = u.values[i];
        slider.width = 190;
        row.addComponent(slider);
        var value = new Label();
        value.text = Std.string(Math.round(u.values[i] * 100) / 100);
        value.width = 44;
        value.verticalAlign = 'center';
        row.addComponent(value);
        var index = i;
        slider.onChange = _ ->
        {
          value.text = Std.string(Math.round(slider.pos * 100) / 100);
          if (updatingUI) return;
          u.values[index] = slider.pos;
          applyUniform(u);
        };
        sliders.set(targetName(u, i), {slider: slider, value: value});
        uniformBox.addComponent(row);
      }
    }
  }

  static function targetName(u:UniformInfo, index:Int):String
  {
    return u.values.length == 1 ? u.name : '${u.name}[$index]';
  }

  function applyUniform(u:UniformInfo):Void
  {
    if (activeShader == null) return;
    switch (u.type)
    {
      case 'float':
        activeShader.setFloat(u.name, u.values[0]);
      case 'int':
        activeShader.setInt(u.name, Std.int(u.values[0]));
      case 'bool':
        activeShader.setBool(u.name, u.values[0] != 0);
      default:
        activeShader.setFloatArray(u.name, u.values);
    }
  }

  function resetUniforms():Void
  {
    keptValues = [];
    for (u in uniforms) u.values = u.defaults.copy();
    buildUniformControls();
    for (u in uniforms) applyUniform(u);
    setStatus('Values reset.');
  }

  function loadSceneFromPickers():Void
  {
    clearTargets();
    destroyStage();
    var candidate:Null<Stage> = null;
    try
    {
      candidate = StageRegistry.instance.createDiagnosticPreview(dropId(stageDrop));
      if (candidate == null) throw 'Stage is not registered: ${dropId(stageDrop)}';
      candidate.cameras = [previewCam];
      sendEvent(candidate, CREATE);
      var ids = [dropId(bfDrop), dropId(dadDrop), dropId(gfDrop)];
      for (i in 0...ids.length)
      {
        if (ids[i] == '') continue;
        var character = CharacterRegistry.instance.fetchEntry(ids[i]);
        if (character == null) throw 'Character is not registered: ${ids[i]}';
        var role:CharacterType = switch (i)
        {
          case 0: BF;
          case 1: DAD;
          default: GF;
        };
        candidate.addCharacter(character, role);
        sendEvent(character, CREATE);
      }
      candidate.refresh();
    }
    catch (error:Dynamic)
    {
      if (candidate != null) destroyStageObject(candidate);
      setStatus('Could not load the scene: $error');
      return;
    }
    stage = candidate;
    add(stage);
    lastPreviewRect = '';
    applyShader();
    setStatus('Scene loaded.');
  }

  static function sendEvent(target:funkin.modding.IScriptedClass, type:funkin.modding.events.ScriptEventType):Void
  {
    var event = ScriptEvent.get(type);
    try ScriptEventDispatcher.callEvent(target, event) catch (error:Dynamic)
    {
      event.finish();
      throw error;
    }
    event.finish();
  }

  static function destroyStageObject(value:Stage):Void
  {
    try sendEvent(value, DESTROY) catch (error:Dynamic) trace('[Shader Editor] Stage cleanup: $error');
    value.destroy();
  }

  function destroyStage():Void
  {
    if (stage == null) return;
    var old = stage;
    stage = null;
    remove(old, true);
    destroyStageObject(old);
  }

  function targetCharacters():Array<BaseCharacter>
  {
    var result:Array<BaseCharacter> = [];
    var bf = stage?.getBoyfriend();
    var dad = stage?.getDad();
    var gf = stage?.getGirlfriend();
    switch (dropId(targetDrop))
    {
      case 'Boyfriend':
        if (bf != null) result.push(bf);
      case 'Opponent':
        if (dad != null) result.push(dad);
      case 'Girlfriend':
        if (gf != null) result.push(gf);
      case 'All characters':
        for (c in [bf, dad, gf]) if (c != null) result.push(c);
      default:
    }
    return result;
  }

  var screenShaderBackup:Map<flixel.FlxSprite, Null<flixel.system.FlxAssets.FlxShader>> = [];

  function clearTargets():Void
  {
    previewCam.filters = [];
    for (sprite => original in screenShaderBackup) if (sprite != null && sprite.exists) sprite.shader = original;
    screenShaderBackup.clear();
    for (c in [stage?.getBoyfriend(), stage?.getDad(), stage?.getGirlfriend()]) if (c != null) c.shader = null;
  }

  function applyShader():Void
  {
    clearTargets();
    if (activeShader == null) return;
    if (dropId(targetDrop) == 'Whole screen')
    {
      if (stage != null) stage.forEach(sprite ->
      {
        if (!screenShaderBackup.exists(sprite)) screenShaderBackup.set(sprite, sprite.shader);
        sprite.shader = activeShader;
      }, true);
    }
    else
      for (c in targetCharacters()) c.shader = activeShader;
  }

  function updateCameraRects():Void
  {
    var pw = Std.int(previewArea.width);
    var ph = Std.int(previewArea.height);
    var preview = '${previewArea.screenLeft},${previewArea.screenTop},$pw,$ph';
    if (pw > 20 && ph > 20 && preview != lastPreviewRect)
    {
      lastPreviewRect = preview;
      previewCam.x = previewArea.screenLeft;
      previewCam.y = previewArea.screenTop;
      previewCam.setSize(pw, ph);
      if (stage != null)
      {
        baseZoom = stage.camZoom * pw / FlxG.width;
        previewCam.zoom = baseZoom;
        var bf = stage.getBoyfriend();
        if (bf != null) previewCam.focusOn(bf.cameraFocusPoint);
      }
    }
    var cw = pw;
    var cx = previewArea.screenLeft;
    var cy = previewArea.screenTop + ph;
    var ch = Std.int(FlxG.height - cy - 8);
    var curve = '$cx,$cy,$cw,$ch';
    if (cw > 40 && ch > 40 && curve != lastCurveRect)
    {
      lastCurveRect = curve;
      curveCam.x = cx;
      curveCam.y = cy;
      curveCam.setSize(cw, ch);
      curveSprite.makeGraphic(cw, ch, 0x00000000, true);
      curveDirty = true;
    }
  }

  function focusOn(character:Null<BaseCharacter>):Void
  {
    if (character == null) return setStatus('That character is not in the scene.');
    previewCam.zoom = baseZoom * 1.15;
    previewCam.focusOn(character.cameraFocusPoint);
  }

  function overPreview():Bool
  {
    var pointer = funkin.util.TouchUtil.touch;
    if (pointer == null) return false;
    var x = pointer.viewX;
    var y = pointer.viewY;
    return x >= previewCam.x && y >= previewCam.y && x < previewCam.x + previewCam.width && y < previewCam.y + previewCam.height && !overCodeBox();
  }

  function overCodeBox():Bool
  {
    if (!codeBox.dialogVisible) return false;
    var x = FlxG.mouse.screenX;
    var y = FlxG.mouse.screenY;
    return x >= codeBox.screenLeft && y >= codeBox.screenTop && x < codeBox.screenLeft + codeBox.width && y < codeBox.screenTop + codeBox.height;
  }

  var lastPinch:Float = 0;

  function zoomAt(screenX:Float, screenY:Float, factor:Float):Void
  {
    var beforeX:Float = previewCam.viewLeft + (screenX - previewCam.x) / previewCam.zoom;
    var beforeY:Float = previewCam.viewTop + (screenY - previewCam.y) / previewCam.zoom;
    previewCam.zoom = Math.max(0.1, Math.min(6, previewCam.zoom * factor));
    var afterX:Float = previewCam.viewLeft + (screenX - previewCam.x) / previewCam.zoom;
    var afterY:Float = previewCam.viewTop + (screenY - previewCam.y) / previewCam.zoom;
    previewCam.scroll.x += beforeX - afterX;
    previewCam.scroll.y += beforeY - afterY;
  }

  function updatePreviewMouse():Void
  {
    if (stage == null) return;
    #if FLX_TOUCH
    if (FlxG.touches.list.length >= 2)
    {
      var a = FlxG.touches.list[0];
      var b = FlxG.touches.list[1];
      var distance:Float = Math.sqrt(Math.pow(a.viewX - b.viewX, 2) + Math.pow(a.viewY - b.viewY, 2));
      if (lastPinch > 0 && distance > 0) zoomAt((a.viewX + b.viewX) / 2, (a.viewY + b.viewY) / 2, distance / lastPinch);
      lastPinch = distance;
      panning = false;
      return;
    }
    lastPinch = 0;
    #end
    if (overPreview() && FlxG.mouse.wheel != 0) zoomAt(FlxG.mouse.screenX, FlxG.mouse.screenY, FlxG.mouse.wheel > 0 ? 1.1 : 1 / 1.1);
    var pointer = funkin.util.TouchUtil.touch;
    if (pointer == null) return;
    if (funkin.util.TouchUtil.justReleased || !funkin.util.TouchUtil.pressed) panning = false;
    if (funkin.util.TouchUtil.justPressed && overPreview())
    {
      panning = true;
      lastMouseX = pointer.viewX;
      lastMouseY = pointer.viewY;
    }
    if (panning && funkin.util.TouchUtil.pressed)
    {
      previewCam.scroll.x -= (pointer.viewX - lastMouseX) / previewCam.zoom;
      previewCam.scroll.y -= (pointer.viewY - lastMouseY) / previewCam.zoom;
      lastMouseX = pointer.viewX;
      lastMouseY = pointer.viewY;
    }
  }

  function fillCurveTargets():Void
  {
    var targets:Array<String> = [];
    for (u in uniforms)
    {
      if (u.type == 'bool') continue;
      for (i in 0...u.values.length) targets.push(targetName(u, i));
    }
    var joined = targets.join(',');
    curveDirty = true;
    if (joined == lastCurveTargets) return;
    lastCurveTargets = joined;
    var previous = dropId(curveTarget);
    fillDropdown(curveTarget, targets);
    var index = targets.indexOf(previous);
    if (index >= 0) curveTarget.selectedIndex = index;
    curveDirty = true;
  }

  function trackFor(name:String, create:Bool):Null<Track>
  {
    for (t in tracks) if (t.uniform == name) return t;
    if (!create) return null;
    var track:Track = {uniform: name, keys: []};
    tracks.push(track);
    return track;
  }

  function sample(track:Track, t:Float):Float
  {
    var keys = track.keys;
    if (t <= keys[0].t) return keys[0].v;
    if (t >= keys[keys.length - 1].t) return keys[keys.length - 1].v;
    for (i in 0...keys.length - 1)
    {
      var a = keys[i];
      var b = keys[i + 1];
      if (t < a.t || t >= b.t) continue;
      var progress = (t - a.t) / (b.t - a.t);
      return a.v + (b.v - a.v) * FlxEase.sineInOut(progress);
    }
    return keys[keys.length - 1].v;
  }

  function uniformFor(target:String):Null<UniformInfo>
  {
    var bracket = target.indexOf('[');
    var base = bracket < 0 ? target : target.substr(0, bracket);
    for (u in uniforms) if (u.name == base) return u;
    return null;
  }

  function setTarget(target:String, value:Float):Void
  {
    var u = uniformFor(target);
    if (u == null) return;
    var bracket = target.indexOf('[');
    var index = bracket < 0 ? 0 : (Std.parseInt(target.substring(bracket + 1, target.length - 1)) ?? 0);
    if (index >= u.values.length) return;
    u.values[index] = value;
    applyUniform(u);
    var ref = sliders.get(target);
    if (ref != null)
    {
      updatingUI = true;
      ref.slider.pos = value;
      updatingUI = false;
    }
  }

  function runAnimation():Void
  {
    var bpm:Float = bpmStepper.pos;
    var beats = timeValue * bpm / 60;
    var length:Float = beatsStepper.pos;
    beats = loopCheck.selected && length > 0 ? beats % length : Math.min(beats, length);
    for (track in tracks) if (track.keys.length > 0) setTarget(track.uniform, sample(track, beats));
    playhead.x = CURVE_LEFT + beats / length * (curveCam.width - CURVE_LEFT - CURVE_RIGHT) - 1;
  }

  function beatToX(beat:Float):Float
  {
    return CURVE_LEFT + beat / Math.max(beatsStepper.pos, 1) * (curveCam.width - CURVE_LEFT - CURVE_RIGHT);
  }

  function valueToY(value:Float):Float
  {
    var height = curveCam.height - CURVE_TOP - CURVE_BOTTOM;
    return curveCam.height - CURVE_BOTTOM - (value - curveMin) / Math.max(curveMax - curveMin, 0.0001) * height;
  }

  function xToBeat(x:Float):Float
  {
    var beats:Float = beatsStepper.pos;
    var beat = (x - CURVE_LEFT) / (curveCam.width - CURVE_LEFT - CURVE_RIGHT) * beats;
    return Math.max(0, Math.min(beats, Math.round(beat * 4) / 4));
  }

  function yToValue(y:Float):Float
  {
    var height = curveCam.height - CURVE_TOP - CURVE_BOTTOM;
    var value = curveMin + (curveCam.height - CURVE_BOTTOM - y) / height * (curveMax - curveMin);
    return Math.max(curveMin, Math.min(curveMax, value));
  }

  function redrawCurve():Void
  {
    curveDirty = false;
    var target = dropId(curveTarget);
    var u = uniformFor(target);
    curveMin = u?.lo ?? 0;
    curveMax = u?.hi ?? 1;
    FlxSpriteUtil.fill(curveSprite, 0xFF1B1B1D);
    var beats:Float = beatsStepper.pos;
    for (b in 0...Std.int(beats) + 1)
      FlxSpriteUtil.drawLine(curveSprite, beatToX(b), CURVE_TOP, beatToX(b), curveCam.height - CURVE_BOTTOM, {thickness: b % 4 == 0 ? 2 : 1, color: 0xFF3A3A3F});
    for (i in 0...3)
    {
      var y = valueToY(curveMin + (curveMax - curveMin) * i / 2);
      FlxSpriteUtil.drawLine(curveSprite, CURVE_LEFT, y, curveCam.width - CURVE_RIGHT, y, {thickness: 1, color: 0xFF3A3A3F});
    }
    var track = trackFor(target, false);
    var keys:Array<KeyFrame> = track?.keys ?? [];
    if (keys.length > 0 && track != null)
    {
      var previousX:Float = beatToX(0);
      var previousY:Float = valueToY(sample(track, 0));
      var step = 4;
      var x:Float = previousX + step;
      while (x <= curveCam.width - CURVE_RIGHT)
      {
        var y = valueToY(sample(track, xToBeatRaw(x)));
        FlxSpriteUtil.drawLine(curveSprite, previousX, previousY, x, y, {thickness: 3, color: 0xFFFFC857});
        previousX = x;
        previousY = y;
        x += step;
      }
      for (k in keys) FlxSpriteUtil.drawCircle(curveSprite, beatToX(k.t), valueToY(k.v), 6, 0xFFFFFFFF);
    }
    curveTitle.text = target == '' ? 'Pick a setting under "Animate A Setting".' : 'Animating: ${friendly(target)}   (value ${Math.round(curveMin * 100) / 100} to ${Math.round(curveMax * 100) / 100}, over ${Std.int(beats)} beats)';
  }

  function xToBeatRaw(x:Float):Float
  {
    return (x - CURVE_LEFT) / (curveCam.width - CURVE_LEFT - CURVE_RIGHT) * beatsStepper.pos;
  }

  function nearestKey(keys:Array<KeyFrame>, mx:Float, my:Float):Null<KeyFrame>
  {
    for (k in keys)
    {
      var dx = beatToX(k.t) - mx;
      var dy = valueToY(k.v) - my;
      if (dx * dx + dy * dy <= 144) return k;
    }
    return null;
  }

  function updateCurveMouse():Void
  {
    var target = dropId(curveTarget);
    if (target == '') return;
    var mx = FlxG.mouse.screenX - curveCam.x;
    var my = FlxG.mouse.screenY - curveCam.y;
    var inside = mx >= CURVE_LEFT - 8 && my >= 0 && mx < curveCam.width && my < curveCam.height;
    if (FlxG.mouse.justReleased) dragKey = null;
    if (dragKey != null && FlxG.mouse.pressed)
    {
      var track = trackFor(target, true);
      dragKey.t = xToBeat(mx);
      dragKey.v = yToValue(my);
      track?.keys.sort((a, b) -> a.t < b.t ? -1 : (a.t > b.t ? 1 : 0));
      dirty = true;
      curveDirty = true;
      return;
    }
    if (!inside || overCodeBox()) return;
    if (FlxG.mouse.justPressed)
    {
      var track = trackFor(target, true);
      if (track == null) return;
      var hit = nearestKey(track.keys, mx, my);
      if (hit == null)
      {
        hit = {t: xToBeat(mx), v: yToValue(my), ease: CURVE_EASE};
        track.keys.push(hit);
        track.keys.sort((a, b) -> a.t < b.t ? -1 : (a.t > b.t ? 1 : 0));
      }
      dragKey = hit;
      dirty = true;
      curveDirty = true;
    }
    else if (FlxG.mouse.justPressedRight)
    {
      var track = trackFor(target, false);
      if (track == null) return;
      var hit = nearestKey(track.keys, mx, my);
      if (hit != null)
      {
        track.keys.remove(hit);
        dirty = true;
        curveDirty = true;
      }
    }
  }

  function exportName():String
  {
    var cleaned = ~/[^A-Za-z0-9_\-]/g.replace(StringTools.trim(shaderName.text), '-');
    return cleaned == '' ? 'my-shader' : cleaned;
  }

  function animationData():Dynamic
  {
    return {
      unit: 'Beats',
      duration: beatsStepper.pos,
      bpm: bpmStepper.pos,
      loop: loopCheck.selected,
      tracks: [for (t in tracks) {uniform: t.uniform, keys: [for (k in t.keys) {t: k.t, v: k.v, ease: k.ease}]}]
    };
  }

  function presetData():Dynamic
  {
    return {
      version: '1.0.0',
      shader: exportName(),
      uniforms: [for (u in uniforms) {name: u.name, type: u.type, value: u.values.copy()}],
      animation: animationData()
    };
  }

  function savePreset():Void
  {
    #if sys
    FileUtil.saveFile('Save preset', Bytes.ofString(Json.stringify(presetData(), null, '  ')), null, path -> setStatus('Saved preset to $path.'),
      () -> setStatus('Save cancelled.'), '${exportName()}.shaderpreset.json', e -> setStatus('Save failed: $e'));
    #else
    setStatus('Saving is not supported on this platform.');
    #end
  }

  function loadPreset():Void
  {
    #if sys
    FileUtil.browseForFile('Load preset', null, file ->
    {
      try
      {
        applyPreset(Json.parse(file.bytes.toString()));
      }
      catch (e)
      {
        setStatus('Could not read the preset: $e');
      }
    }, () -> setStatus('Load cancelled.'), null, e -> setStatus('Load failed: $e'));
    #else
    setStatus('Loading is not supported on this platform.');
    #end
  }

  function applyPreset(preset:Dynamic):Void
  {
    var matched = 0;
    for (saved in (preset.uniforms : Array<Dynamic>))
    {
      for (u in uniforms)
      {
        if (u.name != saved.name || u.type != saved.type) continue;
        var values:Array<Dynamic> = saved.value;
        for (i in 0...Std.int(Math.min(values.length, u.values.length))) u.values[i] = values[i];
        applyUniform(u);
        matched++;
      }
    }
    var anim:Dynamic = preset.animation;
    if (anim != null)
    {
      bpmStepper.pos = anim.bpm ?? 120.0;
      beatsStepper.pos = anim.duration ?? 8.0;
      loopCheck.selected = anim.loop != false;
      tracks = [for (t in (anim.tracks : Array<Dynamic>)) {uniform: t.uniform, keys: [for (k in (t.keys : Array<Dynamic>)) {t: k.t, v: k.v, ease: k.ease ?? CURVE_EASE}]}];
    }
    buildUniformControls();
    curveDirty = true;
    dirty = true;
    setStatus('Preset applied: $matched setting(s) matched.');
  }

  function saveSource(kind:String, text:String, fileName:String):Void
  {
    if (text == '') return setStatus('The $kind shader is empty.');
    #if sys
    FileUtil.saveFile('Save $kind shader', Bytes.ofString(text), null, path ->
    {
      dirty = false;
      setStatus('Saved $path.');
    }, () -> setStatus('Save cancelled.'), fileName, e -> setStatus('Save failed: $e'));
    #else
    setStatus('Saving is not supported on this platform.');
    #end
  }

  static function jsonValue(u:UniformInfo):Dynamic
  {
    if (u.type == 'bool') return u.values[0] != 0;
    if (u.values.length == 1) return u.values[0];
    return u.values;
  }

  static function luaValue(u:UniformInfo):String
  {
    return switch (u.type)
    {
      case 'bool': u.values[0] != 0 ? 'true' : 'false';
      case 'int': Std.string(Std.int(u.values[0]));
      case 'float': Std.string(u.values[0]);
      default: '{' + u.values.map(v -> Std.string(v)).join(', ') + '}';
    };
  }

  static function luaSetter(u:UniformInfo):String
  {
    return switch (u.type)
    {
      case 'bool': 'setShaderBool';
      case 'int': 'setShaderInt';
      case 'float': 'setShaderFloat';
      default: 'setShaderFloatArray';
    };
  }

  function seconds(beats:Float):Float
  {
    return beats * 60 / Math.max(bpmStepper.pos, 1);
  }

  function nativeTags():Array<String>
  {
    return switch (dropId(targetDrop))
    {
      case 'Boyfriend': ['boyfriend'];
      case 'Opponent': ['dad'];
      case 'Girlfriend': ['girlfriend'];
      case 'All characters': ['boyfriend', 'dad', 'girlfriend'];
      default: [];
    };
  }

  function psychTags():Array<String>
  {
    return switch (dropId(targetDrop))
    {
      case 'Boyfriend': ['boyfriend'];
      case 'Opponent': ['dad'];
      case 'Girlfriend': ['gf'];
      case 'All characters': ['boyfriend', 'dad', 'gf'];
      default: ['camGame'];
    };
  }

  function nativeApplyLines(name:String):Array<String>
  {
    var tags = nativeTags();
    if (tags.length == 0) return ["setLuaCameraShader('" + name + "', 'game')"];
    return [for (t in tags) "setShaderOnSprite('" + t + "', '" + name + "')"];
  }

  function nativeRemoveLines(name:String):Array<String>
  {
    var tags = nativeTags();
    if (tags.length == 0) return ["removeLuaCameraShader('game')"];
    return [for (t in tags) "removeLuaShader('" + t + "')"];
  }

  function targetLabel():String
  {
    return switch (dropId(targetDrop))
    {
      case 'Boyfriend': 'the boyfriend';
      case 'Opponent': 'the opponent';
      case 'Girlfriend': 'the girlfriend';
      case 'All characters': 'all characters';
      default: 'the whole screen';
    };
  }

  function nativeLua(name:String, hasVertex:Bool):String
  {
    var lines = ['function onCreate()'];
    var vertexArg = hasVertex ? ", 'mods/shaders/" + name + ".vert'" : '';
    lines.push("    if not shader.make('" + name + "', 'mods/shaders/" + name + ".frag'" + vertexArg + ') then return end');
    for (u in uniforms) lines.push('    ' + luaSetter(u) + "('" + name + "', '" + u.name + "', " + luaValue(u) + ')');
    for (l in nativeApplyLines(name)) lines.push('    ' + l);
    lines.push('end');
    var segments:Array<String> = [];
    for (track in tracks)
    {
      if (track.uniform.indexOf('[') >= 0) continue;
      for (i in 0...track.keys.length - 1)
      {
        var a = track.keys[i];
        var b = track.keys[i + 1];
        var delay = seconds(a.t);
        var length = seconds(b.t) - delay;
        segments.push("    timer.after(" + delay + ', function() shader.tween(\'' + name + "', '" + track.uniform + "', " + a.v + ', ' + b.v + ', ' + length + ", '"
          + a.ease + "', '" + name + '_' + track.uniform + '_' + i + "') end)");
      }
    }
    if (segments.length > 0)
    {
      lines.push('');
      lines.push('function playShaderAnimation()');
      for (s in segments) lines.push(s);
      lines.push('end');
      lines.push('');
      lines.push('function onSongStart()');
      lines.push('    playShaderAnimation()');
      if (loopCheck.selected) lines.push('    timer.every(' + seconds(beatsStepper.pos) + ', playShaderAnimation)');
      lines.push('end');
    }
    return lines.join('\n') + '\n';
  }

  function psychLua(name:String):String
  {
    var lines = ['function onCreate()'];
    lines.push("    initLuaShader('" + name + "')");
    var tags = psychTags();
    for (t in tags)
    {
      lines.push("    setSpriteShader('" + t + "', '" + name + "')");
      for (u in uniforms) lines.push('    ' + luaSetter(u) + "('" + t + "', '" + u.name + "', " + luaValue(u) + ')');
    }
    var bpm:Float = bpmStepper.pos;
    for (t in tags) for (n in autoBpm) lines.push("    setShaderFloat('" + t + "', '" + n + "', " + bpm + ')');
    lines.push('end');
    var animated = [for (t in tracks) if (t.keys.length > 1 && t.uniform.indexOf('[') < 0) t];
    var auto:Array<String> = [];
    for (t in tags)
    {
      for (n in autoTime) auto.push("    setShaderFloat('" + t + "', '" + n + "', seconds)");
      for (n in autoBeat) auto.push("    setShaderFloat('" + t + "', '" + n + "', seconds * " + bpm + ' / 60)');
      for (n in autoStep) auto.push("    setShaderFloat('" + t + "', '" + n + "', seconds * " + bpm + ' / 15)');
    }
    if (animated.length > 0 || auto.length > 0)
    {
      lines.push('');
      if (animated.length > 0)
      {
        lines.push('local keys = {');
        for (t in animated)
        {
          var points = [for (k in t.keys) '{' + seconds(k.t) + ', ' + k.v + '}'];
          lines.push("    ['" + t.uniform + "'] = {" + points.join(', ') + '},');
        }
        lines.push('}');
        lines.push('local duration = ' + seconds(beatsStepper.pos));
        lines.push('');
      }
      lines.push('function onUpdate(elapsed)');
      lines.push('    local seconds = getSongPosition() / 1000');
      for (a in auto) lines.push(a);
    }
    if (animated.length > 0)
    {
      lines.push('    local time = seconds');
      if (loopCheck.selected) lines.push('    time = time % duration');
      lines.push('    for property, points in pairs(keys) do');
      lines.push('        local value = points[#points][2]');
      lines.push('        if time <= points[1][1] then');
      lines.push('            value = points[1][2]');
      lines.push('        else');
      lines.push('            for i = 1, #points - 1 do');
      lines.push('                local a, b = points[i], points[i + 1]');
      lines.push('                if time >= a[1] and time < b[1] then');
      lines.push('                    value = a[2] + (b[2] - a[2]) * (time - a[1]) / (b[1] - a[1])');
      lines.push('                    break');
      lines.push('                end');
      lines.push('            end');
      lines.push('        end');
      lines.push('        for _, tag in ipairs({' + [for (t in tags) "'" + t + "'"].join(', ') + '}) do');
      lines.push('            setShaderFloat(tag, property, value)');
      lines.push('        end');
      lines.push('    end');
    }
    if (animated.length > 0 || auto.length > 0) lines.push('end');
    return lines.join('\n') + '\n';
  }

  function readmeText(name:String, hasVertex:Bool):String
  {
    var vertexArg = hasVertex ? ', "mods/shaders/' + name + '.vert"' : '';
    var make = '        if not shader.make("' + name + '", "mods/shaders/' + name + '.frag"' + vertexArg + ') then return end';
    var settings = [for (u in uniforms) '        ' + luaSetter(u) + '("' + name + '", "' + u.name + '", ' + luaValue(u) + ')'];
    var apply = [make].concat(settings).concat([for (l in nativeApplyLines(name)) '        ' + l.split("'").join('"')]).join('\n');
    var removeLines = [for (l in nativeRemoveLines(name)) l.split("'").join('"')];
    var target = targetLabel();
    var strength:Null<UniformInfo> = null;
    for (u in uniforms) if (strength == null && u.type == 'float') strength = u;
    var strengthName = strength == null ? 'amount' : strength.name;
    var strengthFrom:Float = strength == null ? 1 : strength.values[0];
    var strengthTo:Float = strength == null ? 2 : (strengthFrom != 0 && strengthFrom * 2 <= strength.hi ? strengthFrom * 2 : strength.hi);
    var lines = [
      '# $name',
      '',
      'Shader "$name", exported from the LuaSlice Shader Editor.',
      '',
      '## Files',
      '',
      '- `shaders/$name.frag` (and `shaders/$name.vert` if it has one): the shader itself.',
      '- `scripts/$name.lua`: a ready LuaSlice script that turns the shader on for the whole song. Target: $target.',
      '- `scripts/$name.luap`: the same idea written for the Psych Engine shader functions. Target: $target.',
      '- `$name.shader.json` and `$name.shaderpreset.json`: your settings. The preset loads back with File > Load Preset.',
      '',
      '## Setup',
      '',
      'Copy the files in `shaders` into `mods/shaders`. The examples below use `mods/shaders/$name.frag`.',
      '',
      '## Example 1: load it into a song',
      '',
      'Copy `scripts/$name.lua` into `mods/<your mod>/gameplay/songs/<song id>/`. The shader is on from the start of that song and only in that song.',
      '',
      '## Example 2: load it on a step',
      '',
      'Four steps make a beat and sixteen steps make a section. This turns the shader on at step 64.',
      '',
      '```lua',
      'local on = false',
      '',
      'function onStepHit(step)',
      '    step = step or curStep',
      '    if step == 64 and not on then',
      '        on = true',
      apply,
      '    end',
      'end',
      '```',
      '',
      '## Example 3: load it on a step and change its intensity',
      '',
      'The shader turns on at step 64 with its saved settings. At step 128 the setting "$strengthName" changes from $strengthFrom to $strengthTo, so the effect gets stronger.',
      '',
      '```lua',
      'local on = false',
      '',
      'function onStepHit(step)',
      '    step = step or curStep',
      '    if step == 64 and not on then',
      '        on = true',
      apply,
      '    elseif step == 128 and on then',
      '        setShaderFloat("$name", "$strengthName", $strengthTo)',
      '    end',
      'end',
      '```',
      '',
      '## Example 4: load it on a step and turn it off on another step',
      '',
      'This turns the shader on at step 64 and off again at step 128.',
      '',
      '```lua',
      'local on = false',
      '',
      'function onStepHit(step)',
      '    step = step or curStep',
      '    if step == 64 and not on then',
      '        on = true',
      apply,
      '    elseif step == 128 and on then',
      '        on = false',
      [for (l in removeLines) '        ' + l].join('\n'),
      '        destroyShader("$name")',
      '    end',
      'end',
      '',
      'function onDestroy()',
      '    if on then',
      [for (l in removeLines) '        ' + l].join('\n'),
      '        destroyShader("$name")',
      '    end',
      'end',
      '```',
      '',
      '## Notes',
      '',
      '- Keyframes of vector settings are not exported to the LuaSlice script, because `shader.tween` only animates single numbers.',
      '- The examples above put the shader on $target. To change that, export again with another Target.',
      '- The Psych script uses `initLuaShader`, `setSpriteShader` and `setShaderFloat` on $target. Its animation is linear and follows the song position.',
      '- Every function used here is described in `LuaSlice Lua API.md`.'
    ];
    return lines.join('\n') + '\n';
  }

  function exportProject():Void
  {
    try
    {
      buildExport();
    }
    catch (error:Dynamic)
    {
      setStatus('Export failed: ' + Std.string(error));
    }
  }

  function buildExport():Void
  {
    if (activeShader == null || codeChanged) compile();
    if (activeShader == null) return setStatus('Fix the shader code before exporting.');
    var name = exportName();
    var hasVertex = vertText.text != '';
    var entries = [FileUtil.makeZIPEntry('shaders/$name.frag', fragText.text)];
    if (hasVertex) entries.push(FileUtil.makeZIPEntry('shaders/$name.vert', vertText.text));
    var config = {
      version: '1.0.0',
      name: name,
      fragment: '$name.frag',
      vertex: hasVertex ? '$name.vert' : null,
      uniforms: [for (u in uniforms) {name: u.name, type: u.type, value: jsonValue(u)}],
      animation: animationData()
    };
    entries.push(FileUtil.makeZIPEntry('$name.shader.json', Json.stringify(config, null, '  ')));
    entries.push(FileUtil.makeZIPEntry('$name.shaderpreset.json', Json.stringify(presetData(), null, '  ')));
    entries.push(FileUtil.makeZIPEntry('scripts/$name.lua', nativeLua(name, hasVertex)));
    entries.push(FileUtil.makeZIPEntry('scripts/$name.luap', psychLua(name)));
    entries.push(FileUtil.makeZIPEntry('README.md', readmeText(name, hasVertex)));
    #if sys
    FileUtil.saveFilesAsZIP(entries, paths ->
    {
      dirty = false;
      setStatus('Exported ${entries.length} files.');
    }, () -> setStatus('Export cancelled.'), '$name.zip');
    #else
    setStatus('Exporting is not supported on this platform.');
    #end
  }

  function setStatus(text:String):Void
  {
    funkin.ui.debug.EditorFeedback.notify(text);
    status.text = dirty ? 'Unsaved changes' : '';
  }

  function confirmDiscard(then:Void->Void):Void
  {
    if (!dirty)
    {
      then();
      return;
    }
    Dialogs.messageBox('You have unsaved changes.\n\nDiscard them?', 'Shader Editor', MessageBoxType.TYPE_YESNO, true, result ->
    {
      if (result == DialogButton.YES) then();
    });
  }

  function leave():Void
  {
    camGame.bgColor = 0xFF000000;
    previewCam.filters = [];
    Cursor.hide();
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    funkin.ui.debug.EditorFeedback.clickSounds();
    updateCameraRects();
    if (stage != null)
    {
      var event = UpdateScriptEvent.get(elapsed);
      ScriptEventDispatcher.callEvent(stage, event);
      stage.dispatchToCharacters(event);
      event.finish();
    }
    if (codeChanged)
    {
      codeIdle += elapsed;
      if (codeIdle > 1.2)
      {
        codeChanged = false;
        compile();
      }
    }
    if (activeShader != null)
    {
      if (playingCheck.selected) timeValue += elapsed;
      var bpm:Float = bpmStepper.pos;
      for (name in autoTime) activeShader.setFloat(name, timeValue);
      for (name in autoBeat) activeShader.setFloat(name, timeValue * bpm / 60);
      for (name in autoStep) activeShader.setFloat(name, timeValue * bpm / 15);
      for (name in autoBpm) activeShader.setFloat(name, bpm);
      for (r in autoResolution) activeShader.setFloatArray(r.name, r.type == 'vec3' ? [previewCam.width, previewCam.height, 1.0] : [previewCam.width, previewCam.height]);
      if (playingCheck.selected) runAnimation();
    }
    if (curveDirty) redrawCurve();
    updatePreviewMouse();
    if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justPressed.BACK #end) confirmDiscard(leave);
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) exportProject();
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (root == null) return;
    root.width = FlxG.width;
    root.height = FlxG.height;
    lastPreviewRect = '';
    lastCurveRect = '';
  }

  override public function destroy():Void
  {
    funkin.ui.debug.EditorFeedback.teardown();
    camGame.bgColor = 0xFF000000;
    previewCam.filters = [];
    clearTargets();
    destroyStage();
    activeShader = null;
    super.destroy();
  }
}
#end
