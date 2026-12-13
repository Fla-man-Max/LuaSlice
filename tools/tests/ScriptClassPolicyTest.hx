import luaslice.script.ScriptClassPolicy;

class ScriptClassPolicyTest
{
  static function main():Void
  {
    final cases = [
      {source: 'var amount = 1; function onCreate() {}', expected: false},
      {source: 'import flixel.FlxG; function onUpdate(elapsed) {}', expected: false},
      {source: '// class NotAClass {}\nvar text = "class StillNotAClass {}";', expected: false},
      {source: '/* class NotAClass {} */\nvar text = "class StillNotAClass {}";', expected: false},
      {source: 'import funkin.modding.module.Module; class RealModule extends Module {}', expected: true},
      {source: 'class BrokenModule extends {', expected: true},
      {source: 'package example; interface RealInterface {}', expected: true}
    ];
    for (entry in cases)
      if (ScriptClassPolicy.hasClassDeclaration(entry.source) != entry.expected) throw 'Incorrect script ownership: ' + entry.source;
    Sys.println('SCRIPT_CLASS_POLICY_OK: ' + cases.length + ' checks');
  }
}
