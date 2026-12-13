package funkin.ui.debug.shader.toolboxes;

#if (FEATURE_HAXEUI && (windows || android))
import haxe.ui.components.TextArea;

@:build(haxe.ui.macros.ComponentMacros.build("assets/exclude/ui/editors/shader-editor/toolboxes/code.xml"))
class ShaderCodeToolbox extends ShaderEditorToolbox
{
  public var fragText:TextArea;
  public var vertText:TextArea;
  public var diagnostics:TextArea;

  public function new()
  {
    super();
  }
}
#end
