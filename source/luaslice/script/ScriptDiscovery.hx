package luaslice.script;

import haxe.io.Path;
import sys.FileSystem;

/** Native script discovery, independent of the interpreters and active game state. */
class ScriptDiscovery
{
  public static function alternateScripts(roots:Array<String>, className:String, ?songId:String):Array<String>
  {
    final index = new ScriptFileIndex(roots);
    for (priority in 0...roots.length)
    {
      final root = roots[priority];
      for (extension in ['ssg', 'nxg'])
      {
        index.file(Path.join([root, 'scripts', 'global.' + extension]), 'global/global.' + extension, priority);
        index.file(Path.join([root, 'global.' + extension]), 'global/global.' + extension, priority);
      }
      index.folder(Path.join([root, 'scripts']), 'global/', priority, ['ssg', 'nxg'], true);
    }
    addClassScripts(index, roots, className, ['ss', 'nx']);
    if (songId != null && isResourceId(songId))
      for (priority in 0...roots.length)
      {
        final root = roots[priority];
        final prefix = 'song/' + songId + '/';
        for (parent in ['gameplay/songs', 'data/songs', 'songs', 'scripts/songs'])
          index.folder(Path.join([root, parent, songId]), prefix, priority, ['ss', 'nx'], false);
        for (extension in ['ss', 'nx'])
          for (base in ['scripts/songs/', 'scripts/', ''])
            index.file(Path.join([root, base + songId + '.' + extension]), prefix + songId + '.' + extension, priority);
        index.folder(Path.join([root, 'scripts', 'gameplay']), 'gameplay/', priority, ['ss', 'nx'], true);
      }
    return index.paths();
  }

  public static function psychGameplayScripts(roots:Array<String>, songId:String, stageId:String, characters:Array<String>,
      noteKinds:Array<String>, eventKinds:Array<String>, ?onWarning:String->Void):Array<{path:String, root:String}>
  {
    final index = new ScriptFileIndex(roots);
    for (priority in 0...roots.length)
    {
      final root = roots[priority];
      index.folder(Path.join([root, 'scripts']), 'global/', priority, ['luap', 'luapg'], false);
      index.folder(root, 'global/', priority, ['luapg'], false);
      if (isResourceId(songId))
        for (parent in ['gameplay/songs', 'data/songs', 'songs', 'scripts/songs', 'data'])
        {
          final folder = matchingSongFolder(root, parent, songId, onWarning);
          if (folder != null) index.folder(folder, 'song/' + songId.toLowerCase() + '/', priority, ['luap', 'luapg'], false);
        }
      addPsychEntity(index, root, priority, 'stage', 'gameplay/stages', 'stages', stageId);
      for (id in uniqueResourceIds(characters)) addPsychEntity(index, root, priority, 'character', 'gameplay/characters', 'characters', id);
      for (kind in uniqueResourceIds(noteKinds))
        for (extension in ['luap', 'luapg'])
          index.file(Path.join([root, 'custom_notetypes', kind + '.' + extension]), 'note/' + kind + '.' + extension, priority);
      for (kind in uniqueResourceIds(eventKinds))
        for (extension in ['luap', 'luapg'])
          index.file(Path.join([root, 'custom_events', kind + '.' + extension]), 'event/' + kind + '.' + extension, priority);
    }
    return [for (path in index.paths()) {path: path, root: owningRoot(roots, path)}];
  }

  static function addPsychEntity(index:ScriptFileIndex, root:String, priority:Int, type:String, current:String, legacy:String, id:String):Void
  {
    if (!isResourceId(id)) return;
    for (extension in ['luap', 'luapg'])
      for (relative in [current + '/' + id + '/' + id + '.' + extension, legacy + '/' + id + '.' + extension])
        index.file(Path.join([root, relative]), type + '/' + id + '.' + extension, priority);
  }

  static function matchingSongFolder(root:String, parent:String, songId:String, ?onWarning:String->Void):Null<String>
  {
    final base = Path.join([root, parent]);
    final exact = Path.join([base, songId]);
    if (FileSystem.exists(exact) && FileSystem.isDirectory(exact)) return exact;
    if (!FileSystem.exists(base) || !FileSystem.isDirectory(base)) return null;
    final matches = FileSystem.readDirectory(base).filter(name -> name.toLowerCase() == songId.toLowerCase()
      && FileSystem.isDirectory(Path.join([base, name])));
    if (matches.length == 1) return Path.join([base, matches[0]]);
    if (matches.length > 1 && onWarning != null) onWarning('Ambiguous song script folders for "' + songId + '" in ' + base);
    return null;
  }

  static function uniqueResourceIds(ids:Array<String>):Array<String>
  {
    final seen:Map<String, Bool> = [];
    for (id in ids) if (isResourceId(id)) seen.set(id, true);
    final result = [for (id in seen.keys()) id];
    result.sort(Reflect.compare);
    return result;
  }

  static function isResourceId(id:String):Bool
  {
    return id != null && id != '' && id != '.' && id != '..' && id.indexOf('/') < 0 && id.indexOf('\\') < 0 && id.indexOf(':') < 0;
  }

  static function owningRoot(roots:Array<String>, path:String):String
  {
    var result = '';
    for (root in roots)
    {
      final normalized = Path.normalize(root);
      if (StringTools.startsWith(path, normalized + '/') && normalized.length > result.length) result = normalized;
    }
    return result;
  }

  public static function luaGameplayScripts(roots:Array<String>, songId:String, songIds:Array<String>,
      engineFolder:String = 'assets/scripts/engine', ?stageId:String, ?characters:Array<String>):Array<String>
  {
    final index = new ScriptFileIndex(roots);
    index.folder(engineFolder, 'engine/', -1, ['luag'], true);
    final knownSongs = songIds.copy();
    if (!knownSongs.contains(songId)) knownSongs.push(songId);
    collectLuaGlobals(index, roots, knownSongs, true);
    addClassScripts(index, roots, 'PlayState', ['luag', 'lua']);
    for (priority in 0...roots.length)
    {
      final root = roots[priority];
      final logicalPrefix = 'song/' + songId + '/';
      for (scope in ['pause', 'modules', 'module', 'ui', 'UI', 'gameplay', 'opponent', 'player', 'events', 'notekinds',
        'players', 'shaders', 'dialogue', 'levels'])
        index.folder(Path.join([root, 'scripts', scope]), 'gameplay/' + scope.toLowerCase() + '/', priority, ['lua', 'luag'], true);
      for (folder in [Path.join([root, 'gameplay', 'songs', songId]), Path.join([root, 'data', 'songs', songId]),
        Path.join([root, 'songs', songId]), Path.join([root, 'scripts', 'songs', songId])])
        index.folder(folder, logicalPrefix, priority, ['luag', 'lua'], false);
      for (extension in ['luag', 'lua'])
        for (name in [songId, 'song-' + songId])
          index.file(Path.join([root, 'scripts', name + '.' + extension]), logicalPrefix + songId + '.' + extension, priority);
      addLuaEntity(index, root, priority, 'stage', 'gameplay/stages', 'stages', stageId);
      for (id in uniqueResourceIds(characters ?? []))
        addLuaEntity(index, root, priority, 'character', 'gameplay/characters', 'characters', id);
    }
    return index.paths();
  }

  static function addLuaEntity(index:ScriptFileIndex, root:String, priority:Int, type:String, current:String, legacy:String, id:String):Void
  {
    if (!isResourceId(id)) return;
    for (extension in ['lua', 'luag'])
      for (relative in [current + '/' + id + '/' + id + '.' + extension, legacy + '/' + id + '.' + extension,
        'scripts/' + legacy + '/' + id + '.' + extension, 'scripts/' + type + '-' + id + '.' + extension])
        index.file(Path.join([root, relative]), type + '/' + id + '.' + extension, priority);
  }

  public static function luaStateScripts(roots:Array<String>, className:String, songIds:Array<String>, engineFolder:String = 'assets/scripts/engine'):Array<String>
  {
    final index = new ScriptFileIndex(roots);
    index.folder(engineFolder, 'engine/', -1, ['luag'], true);
    collectLuaGlobals(index, roots, songIds, false);
    addClassScripts(index, roots, className, ['luag', 'lua']);
    final scope = menuScope(className);
    if (scope != null)
      for (priority in 0...roots.length)
      {
        final root = roots[priority];
        index.folder(Path.join([root, 'scripts', scope]), 'menu/' + priority + '/' + scope + '/', priority, ['luag', 'lua'], true);
      }
    return index.paths();
  }

  public static function menuScope(className:String):Null<String>
  {
    return switch (className)
    {
      case 'MainMenuState': 'menu';
      case 'OptionsState': 'options';
      case 'FreeplayState': 'freeplay';
      case 'StoryMenuState': 'story';
      case 'ResultState': 'results';
      default: null;
    };
  }

  static function addClassScripts(index:ScriptFileIndex, roots:Array<String>, className:String, extensions:Array<String>):Void
  {
    for (priority in 0...roots.length)
      for (extension in extensions)
        for (relative in ['scripts/states/${className}.${extension}', 'scripts/${className}.${extension}', '${className}.${extension}'])
          index.file(Path.join([roots[priority], relative]), 'state/${priority}/${className}.${extension}', priority);
  }

  static function collectLuaGlobals(index:ScriptFileIndex, roots:Array<String>, songIds:Array<String>, gameplay:Bool):Void
  {
    final songs:Map<String, Bool> = [];
    for (id in songIds) songs.set(id.toLowerCase(), true);
    for (priority in 0...roots.length)
    {
      final root = roots[priority];
      final scripts = Path.join([root, 'scripts']);
      final prefix = 'global/' + priority + '/';
      final scriptsIsMod = FileSystem.exists(Path.join([scripts, '_polymod_meta.json']))
        || Lambda.exists(roots, candidate -> Path.normalize(candidate) == Path.normalize(scripts));
      for (extension in (gameplay ? ['luag', 'lua'] : ['luag']))
      {
        if (!scriptsIsMod) index.file(Path.join([scripts, 'global.' + extension]), prefix + 'global.' + extension, priority);
        index.file(Path.join([root, 'global.' + extension]), prefix + 'global.' + extension, priority);
      }
      if (scriptsIsMod) continue;
      index.folder(scripts, prefix, priority, gameplay ? ['luag', 'lua'] : ['luag'], false, name ->
      {
        final base = Path.withoutExtension(name).toLowerCase();
        return !songs.exists(base) && !StringTools.startsWith(base, 'song-') && !StringTools.startsWith(base, 'stage-')
          && !StringTools.startsWith(base, 'character-')
          && !StringTools.endsWith(base, 'state');
      });
      index.folder(Path.join([scripts, 'luag']), prefix, priority, ['luag'], true);
      if (gameplay) index.folder(Path.join([scripts, 'lua']), prefix, priority, ['lua'], true);
    }
  }
}

/** One logical script wins by mod priority, then by the first (canonical) path in that mod. */
private class ScriptFileIndex
{
  final entries:Map<String, {path:String, priority:Int, order:Int}> = [];
  var nextOrder:Int = 0;
  final protectedFolders:Array<Null<String>> = [];

  public function new(roots:Array<String>)
  {
    final normalized = roots.map(normalize);
    for (root in roots)
    {
      final folder = Path.join([root, 'scripts']);
      protectedFolders.push(FileSystem.exists(Path.join([folder, '_polymod_meta.json'])) || normalized.contains(normalize(folder))
        ? normalize(folder) + '/' : null);
    }
  }

  static function normalize(path:String):String
  {
    final result = Path.normalize(path);
    return #if windows result.toLowerCase() #else result #end;
  }

  public function file(path:String, logicalId:String, priority:Int):Void
  {
    if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) return;
    if (priority >= 0 && priority < protectedFolders.length)
    {
      final blocked = protectedFolders[priority];
      if (blocked != null && StringTools.startsWith(normalize(path), blocked)) return;
    }
    final key = #if windows logicalId.toLowerCase() #else logicalId #end;
    final previous = entries.get(key);
    if (previous != null && previous.priority >= priority) return;
    entries.set(key, {path: Path.normalize(path), priority: priority, order: nextOrder++});
  }

  public function folder(folder:String, logicalPrefix:String, priority:Int, extensions:Array<String>, recursive:Bool,
      ?accept:String->Bool):Void
  {
    if (!FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) return;
    final names = FileSystem.readDirectory(folder);
    names.sort(Reflect.compare);
    for (name in names)
    {
      final path = Path.join([folder, name]);
      if (FileSystem.isDirectory(path))
      {
        if (recursive) this.folder(path, logicalPrefix + name + '/', priority, extensions, true, accept);
      }
      else if (extensions.contains(Path.extension(name).toLowerCase()) && (accept == null || accept(name)))
        file(path, logicalPrefix + name, priority);
    }
  }

  public function paths():Array<String>
  {
    final selected = [for (entry in entries) entry];
    selected.sort((a, b) -> a.priority == b.priority ? a.order - b.order : a.priority - b.priority);
    final seen:Map<String, Bool> = [];
    final paths:Array<String> = [];
    for (entry in selected)
    {
      final key = #if windows entry.path.toLowerCase() #else entry.path #end;
      if (seen.exists(key)) continue;
      seen.set(key, true);
      paths.push(entry.path);
    }
    return paths;
  }
}
