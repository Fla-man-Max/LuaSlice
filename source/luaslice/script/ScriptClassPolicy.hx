package luaslice.script;

import polymod.hscript._internal.Parser;
import polymod.hscript._internal.Parser.Token;

@:access(polymod.hscript._internal.Parser)
@:access(polymod.Polymod)
class ScriptClassPolicy
{
  public static function acceptsClassAsset(path:String):Bool
  {
    if (!StringTools.endsWith(path.toLowerCase(), '.hx')) return true;
    #if lime
    try
    {
      final library = polymod.Polymod.assetLibrary;
      if (library.exists(path)) return hasClassDeclaration(library.getText(path));
      for (id in library.listLibraries())
        if (library.exists(id + ':' + path)) return hasClassDeclaration(library.getText(id + ':' + path));
    }
    catch (_:Dynamic) {}
    #end
    return true;
  }

  public static function hasClassDeclaration(source:String):Bool
  {
    if (source == null) return true;
    final parser = new Parser();
    parser.initParser('script-discovery', 0);
    parser.input = source;
    parser.readPos = 0;
    parser.allowTypes = true;
    parser.allowMetadata = true;
    parser.allowJSON = true;
    var depth = 0;
    try
    {
      while (true)
        switch (parser.token())
        {
          case TEof: return false;
          case TBrOpen: depth++;
          case TBrClose: depth--;
          case TId('class' | 'interface' | 'enum' | 'typedef' | 'abstract') if (depth == 0): return true;
          default:
        }
    }
    catch (_:Dynamic) return true;
  }
}
