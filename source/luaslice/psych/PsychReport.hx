package luaslice.psych;

#if sys
class PsychReport
{
  public var lines(default, null):Array<String> = [];
  public var warnings(default, null):Int = 0;

  public function new(title:String)
  {
    lines.push(title);
    lines.push('Generated ' + Date.now().toString());
    lines.push('');
  }

  public function info(text:String):Void
  {
    lines.push(text);
  }

  public function warn(text:String):Void
  {
    warnings++;
    lines.push('WARNING: ' + text);
  }

  public function save(path:String):Void
  {
    sys.io.File.saveContent(path, lines.join('\n') + '\n');
  }
}
#end
