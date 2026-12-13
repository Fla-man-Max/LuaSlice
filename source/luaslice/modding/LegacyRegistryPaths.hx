package luaslice.modding;

import haxe.io.Path;

typedef RegistryCompatPath =
{
  path:String,
  nestedEntries:Bool
}

private typedef RegistryLayout =
{
  legacy:String,
  current:String,
  nested:Bool,
  legacyNested:Bool
}

class LegacyRegistryPaths
{
  static final LAYOUTS:Array<RegistryLayout> = [
    {legacy: 'data/dialogue/boxes/', current: 'gameplay/dialogue/boxes/', nested: true, legacyNested: false},
    {legacy: 'data/dialogue/conversations/', current: 'gameplay/dialogue/conversations/', nested: true, legacyNested: false},
    {legacy: 'data/dialogue/speakers/', current: 'gameplay/dialogue/speakers/', nested: true, legacyNested: false},
    {legacy: 'data/players/', current: 'gameplay/playable-characters/', nested: true, legacyNested: false},
    {legacy: 'data/characters/', current: 'gameplay/characters/', nested: true, legacyNested: false},
    {legacy: 'data/stages/', current: 'gameplay/stages/', nested: true, legacyNested: false},
    {legacy: 'data/songs/', current: 'gameplay/songs/', nested: true, legacyNested: true},
    {legacy: 'data/notestyles/', current: 'gameplay/notestyles/', nested: true, legacyNested: false},
    {legacy: 'data/ui/freeplay/albums/', current: 'ui/freeplay/albums/', nested: false, legacyNested: false},
    {legacy: 'data/ui/freeplay/styles/', current: 'ui/freeplay/styles/', nested: true, legacyNested: false},
    {legacy: 'data/stickerpacks/', current: 'ui/loading/stickers/stickerpacks/', nested: false, legacyNested: false},
    {legacy: 'data/levels/', current: 'ui/story-mode/levels/', nested: false, legacyNested: false}
  ];

  public static final COMPAT_PATHS:Map<String, Array<RegistryCompatPath>> = [
    for (layout in LAYOUTS) layout.current => [{path: layout.legacy, nestedEntries: layout.legacyNested}]
  ];

  public static function canonical(path:String):String
  {
    for (prefix in ['songs/', 'data/songs/'])
      if (StringTools.startsWith(path, prefix) && path.substr(prefix.length).indexOf('/') > 0)
        return 'gameplay/songs/' + path.substr(prefix.length);
    final extension = Path.extension(path);
    if (extension != 'json' && extension != 'hxc') return path;
    for (layout in LAYOUTS)
    {
      final prefix = extension == 'hxc' ? 'scripts/' + layout.legacy.substr('data/'.length) : layout.legacy;
      if (!StringTools.startsWith(path, prefix)) continue;
      final relative = path.substr(prefix.length);
      if (extension == 'json' && layout.legacyNested) return layout.current + relative;
      if (relative.indexOf('/') != -1) return path;
      final id = Path.withoutExtension(relative);
      return layout.current + (layout.nested ? id + '/' : '') + relative;
    }
    return path;
  }
}
