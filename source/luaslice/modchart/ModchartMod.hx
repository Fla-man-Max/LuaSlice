package luaslice.modchart;

/**
 * Every modifier a modchart can animate. All of them rest at 0, which means "no effect".
 *
 * The value of each entry is its index in `ModchartFrame`, so append new modifiers before `COUNT`.
 */
enum abstract ModchartMod(Int) to Int
{
  var X = 0;
  var Y = 1;
  var Z = 2;
  var ANGLE = 3;
  var SCALE = 4;
  var STEALTH = 5;
  var REVERSE = 6;
  var FLIP = 7;
  var INVERT = 8;
  var DRUNK = 9;
  var TIPSY = 10;
  var BEAT = 11;

  public static inline var COUNT:Int = 12;

  /**
   * The names used in modchart files, in index order.
   */
  public static final NAMES:Array<String> = [
    'x',
    'y',
    'z',
    'angle',
    'scale',
    'stealth',
    'reverse',
    'flip',
    'invert',
    'drunk',
    'tipsy',
    'beat'
  ];

  public static function fromName(name:String):Null<ModchartMod>
  {
    var index:Int = NAMES.indexOf(name);
    return index < 0 ? null : cast index;
  }
}
