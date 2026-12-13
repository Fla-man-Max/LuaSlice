package funkin.ui.debug.charting.components.grid;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import funkin.ui.debug.charting.handlers.editor.ChartEditorThemeHandler;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

/**
 * The official v0.8.6 checkerboard, selection borders and strumline dividers
 * (ee9d492becfc1178b2c80487167d09a880f90146, ChartEditorThemeHandler.updateGridBitmap).
 * Rasterized through the current timeline instead of restoring the obsolete fixed-step geometry.
 */
@:nullSafety
class ChartEditorClassicGrid
{
  public static function build(top:Int, bottom:Int, theme:ChartEditorTheme):BitmapData
  {
    var dark:Bool = theme == Dark;
    var color1:Int = dark ? ChartEditorThemeHandler.GRID_COLOR_1_DARK : ChartEditorThemeHandler.GRID_COLOR_1_LIGHT;
    var color2:Int = dark ? ChartEditorThemeHandler.GRID_COLOR_2_DARK : ChartEditorThemeHandler.GRID_COLOR_2_LIGHT;
    var borderColor:Int = dark ? ChartEditorThemeHandler.GRID_COLOR_3_DARK : ChartEditorThemeHandler.GRID_COLOR_3_LIGHT;
    var dividerColor:Int = dark ? ChartEditorThemeHandler.GRID_STRUMLINE_DIVIDER_COLOR_DARK : ChartEditorThemeHandler.GRID_STRUMLINE_DIVIDER_COLOR_LIGHT;
    var cell:Int = ChartEditorState.GRID_SIZE;
    var border:Int = ChartEditorState.GRID_SELECTION_BORDER_WIDTH;
    var width:Int = cell * ChartEditorThemeHandler.TOTAL_COLUMN_COUNT;
    var height:Int = Std.int(Math.max(1, bottom - top));
    var bitmap:BitmapData = new BitmapData(width, height, true, borderColor);
    var rect:Rectangle = new Rectangle();
    var halfBorder:Float = border / cell / 2;

    var runStart:Int = 0;
    var previousPhase:Int = -1;
    for (y in 0...(height + 1))
    {
      var phase:Int = -1;
      if (y < height)
      {
        var step:Float = ChartEditorTimeScale.pixelsToStep(top + y + 0.5);
        var row:Int = Math.floor(step);
        var fraction:Float = step - row;
        phase = (fraction < halfBorder || fraction >= 1 - halfBorder) ? 2 : ((row % 2 + 2) % 2);
      }
      if (phase == previousPhase) continue;
      if (previousPhase >= 0 && previousPhase != 2)
      {
        rect.y = runStart;
        rect.height = y - runStart;
        rect.width = cell;
        for (column in 0...ChartEditorThemeHandler.TOTAL_COLUMN_COUNT)
        {
          rect.x = column * cell;
          bitmap.fillRect(rect, (column + previousPhase) % 2 == 0 ? color1 : color2);
        }
      }
      previousPhase = phase;
      runStart = y;
    }

    rect.y = 0;
    rect.height = height;
    rect.width = border;
    for (column in 0...(ChartEditorThemeHandler.TOTAL_COLUMN_COUNT + 1))
    {
      rect.x = column * cell - border / 2;
      var isStrumline:Bool = column > 0 && column < ChartEditorThemeHandler.TOTAL_COLUMN_COUNT && column % ChartEditorState.STRUMLINE_SIZE == 0;
      bitmap.fillRect(rect, isStrumline ? dividerColor : borderColor);
    }
    return bitmap;
  }
}
#end
