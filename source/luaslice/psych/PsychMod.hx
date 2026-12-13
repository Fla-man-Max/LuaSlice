package luaslice.psych;

class PsychMod
{
  public static var warnings:Array<String> = [];

  public static function isPsych(id:Null<String>, title:Null<String>):Bool
  {
    return id != null && title != null && StringTools.startsWith(id, 'psych-') && StringTools.endsWith(title, ' (Psych)');
  }
}
