package funkin.ui.debug.charting.dialogs;

#if FEATURE_CHART_EDITOR
import haxe.ui.components.Button;
import haxe.ui.containers.Grid;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.actions.ActionManager;
import haxe.ui.actions.ActionType;
import haxe.ui.events.ActionEvent;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.core.Screen;

typedef ChartTouchMenuAction =
{
  var text:String;
  var enabled:Bool;
  var run:Void->Void;
}

@:access(funkin.ui.debug.charting.ChartEditorState)
@:access(haxe.ui.actions.ActionManager)
class ChartEditorTouchContextMenu extends Dialog
{
  var chosen:Bool = false;
  var actionAttached:Bool = false;
  var chartEditorState:ChartEditorState;

  public function new(state:ChartEditorState, heading:String, actions:Array<ChartTouchMenuAction>)
  {
    var manager = ActionManager.instance;
    var before = manager._events?.listeners(ActionEvent.ACTION_START);
    var previous:Array<Dynamic> = before == null ? [] : [for (listener in before) listener.callback];
    super();
    var current = manager._events?.listeners(ActionEvent.ACTION_START);
    if (current != null)
      for (listener in current.copy())
        if (!previous.contains(listener.callback)) manager.unregisterEvent(ActionEvent.ACTION_START, cast listener.callback);
    chartEditorState = state;
    closable = true;
    destroyOnClose = true;
    title = heading;
    width = Math.min(460, Screen.instance.width - 24);

    var scroller = new ScrollView();
    scroller.percentWidth = 100;
    scroller.height = Math.min(360, Screen.instance.height - 120);
    var grid = new Grid();
    grid.columns = 2;
    grid.percentWidth = 100;
    for (action in actions)
    {
      var button = new Button();
      button.text = action.text;
      button.percentWidth = 50;
      button.height = 44;
      button.disabled = !action.enabled;
      var armed = false;
      button.registerEvent(haxe.ui.events.MouseEvent.MOUSE_DOWN, _ -> armed = true);
      button.onClick = _ ->
      {
        if (chosen || !armed || !action.enabled) return;
        chosen = true;
        hideDialog(DialogButton.APPLY);
        action.run();
      };
      grid.addComponent(button);
    }
    scroller.addComponent(grid);
    addComponent(scroller);
    buttons = DialogButton.CANCEL;
    state.isHaxeUIDialogOpen = true;
  }

  override public function showDialog(modal:Bool = true):Void
  {
    if (!actionAttached)
    {
      ActionManager.instance.registerEvent(ActionEvent.ACTION_START, onAction, 100);
      actionAttached = true;
    }
    super.showDialog(modal);
  }

  function onAction(event:ActionEvent):Void
  {
    if (closable && (event.action == ActionType.CANCEL || event.action == ActionType.BACK))
    {
      event.cancel();
      hideDialog(DialogButton.CANCEL);
    }
  }

  function detachAction():Void
  {
    if (!actionAttached) return;
    ActionManager.instance.unregisterEvent(ActionEvent.ACTION_START, onAction);
    actionAttached = false;
  }

  override public function hideDialog(button:DialogButton):Void
  {
    detachAction();
    chartEditorState.isHaxeUIDialogOpen = false;
    super.hideDialog(button);
  }

  override public function disposeComponent():Void
  {
    detachAction();
    chartEditorState.isHaxeUIDialogOpen = false;
    super.disposeComponent();
  }
}
#end
