package funkin.util.macro;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

class PlatformMacro
{
  public static macro function buildCapabilitiesLocale():Array<Field>
  {
    final fields = Context.getBuildFields();
    for (field in fields)
    {
      if (field.name != 'get_language') continue;
      switch (field.kind)
      {
        case FFun(func):
          switch (func.expr?.expr)
          {
            case EBlock(statements):
              for (index in 0...statements.length)
                switch (statements[index].expr)
                {
                  case EVars(vars) if (Lambda.exists(vars, variable -> variable.name == 'locales')):
                    statements.insert(index + 1, macro if (locales == null || locales.length == 0 || locales[0] == null || locales[0].language == null) return 'en');
                    return fields;
                  default:
                }
            default:
          }
        default:
      }
      Context.error('Unsupported OpenFL locale getter; review its empty-list handling.', field.pos);
    }
    Context.error('OpenFL locale getter was not found.', Context.currentPos());
    return fields;
  }
}
#end
