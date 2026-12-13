package funkin.ui.debug.shader.toolboxes;

#if (FEATURE_HAXEUI && (windows || android))
import haxe.ui.containers.dialogs.CollapsibleDialog;

class ShaderEditorToolbox extends CollapsibleDialog
{
  public var dialogVisible:Bool = false;

  function new()
  {
    super();
    closable = true;
    modal = false;
    destroyOnClose = false;
    centerDialog = false;
    draggable = true;
  }

  public function toggle(on:Bool):Void
  {
    if (on == dialogVisible) return;
    if (on) showDialog(false);
    else
      hide();
    dialogVisible = on;
  }
}
#end
