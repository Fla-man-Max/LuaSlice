package funkin.util.macro;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.ExprTools;

class ScriptClassMacro
{
  static var patched:Int;

  public static macro function build():Array<Field>
  {
    final fields = Context.getBuildFields();
    patched = 0;
    for (field in fields)
      if (field.name == 'registerAllScriptClasses' || field.name == 'registerAllScriptClassesAsync')
        switch (field.kind)
        {
          case FFun(fn) if (fn.expr != null): fn.expr = filterCandidates(fn.expr);
          default:
        }
    if (patched == 0) Context.error('Polymod scripted-class candidate filter was not found.', Context.currentPos());
    return fields;
  }

  static function filterCandidates(expr:Expr):Expr
  {
    return switch (expr.expr)
    {
      case EIf(condition, thenExpr, elseExpr) if (containsExtensionCheck(condition)):
        patched++;
        {expr: EIf(macro $e{condition} && luaslice.script.ScriptClassPolicy.acceptsClassAsset(textPath), thenExpr, elseExpr), pos: expr.pos};
      default: ExprTools.map(expr, filterCandidates);
    };
  }

  static function containsExtensionCheck(expr:Expr):Bool
  {
    if (switch (expr.expr) { case EField(_, 'scriptClassExt'): true; default: false; }) return true;
    var found = false;
    ExprTools.iter(expr, child -> { if (containsExtensionCheck(child)) found = true; });
    return found;
  }
}
#end
