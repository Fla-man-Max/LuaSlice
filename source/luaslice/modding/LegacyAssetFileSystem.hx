package luaslice.modding;

#if sys
import haxe.io.Bytes;
import haxe.io.Path;
import polymod.PolymodConfig;
import polymod.fs.SysZipFileSystem;
import polymod.fs.ZipFileSystem.ZipFileSystemParams;

class LegacyAssetFileSystem extends SysZipFileSystem
{
  final legacyPaths:Map<String, String>;
  final resolvedFiles:Map<String, String> = [];
  final modListings:Map<String, Array<String>> = [];
  final directoryChildren:Map<String, Array<String>> = [];

  public function new(params:ZipFileSystemParams, legacyPaths:Map<String, String>)
  {
    this.legacyPaths = legacyPaths;
    super(params);
  }

  public override function readDirectoryRecursive(path:String):Array<String>
  {
    path = Path.normalize(path);
    final cached = modListings.get(path);
    if (cached != null) return cached.copy();
    for (root => files in modListings)
    {
      if (!StringTools.startsWith(path, root + '/')) continue;
      final prefix = path.substr(root.length + 1) + '/';
      return [for (file in files) if (StringTools.startsWith(file, prefix)) file.substr(prefix.length)];
    }

    final files = super.readDirectoryRecursive(path);
    if (!StringTools.startsWith(path, Path.normalize(modRoot) + '/')
      || !super.exists(Path.join([path, PolymodConfig.modMetadataFile]))) return files;

    files.sort(Reflect.compare);
    final physical:Map<String, Bool> = [for (file in files) file => true];
    final winners:Map<String, String> = [];
    for (file in files)
    {
      final canonical = canonicalPath(file);
      if (physical.exists(canonical)) winners.set(canonical, canonical);
      else if (!winners.exists(canonical)) winners.set(canonical, file);
    }

    final result:Array<String> = [];
    for (canonical => physicalFile in winners)
    {
      result.push(canonical);
      if (canonical != physicalFile)
      {
        resolvedFiles.set(Path.join([path, canonical]), Path.join([path, physicalFile]));
        addDirectories(path, canonical);
      }
    }
    for (file in files)
    {
      final winner = winners.get(canonicalPath(file));
      if (file != winner) resolvedFiles.set(Path.join([path, file]), Path.join([path, winner]));
    }
    result.sort(Reflect.compare);
    modListings.set(path, result);
    return result.copy();
  }

  function canonicalPath(file:String):String
  {
    var prefix = '';
    for (folder in [PolymodConfig.mergeFolder, PolymodConfig.appendFolder])
      if (StringTools.startsWith(file, folder + '/'))
      {
        prefix = folder + '/';
        break;
      }
    final relative = file.substr(prefix.length);
    final mapped = legacyPaths.get('assets/' + relative);
    if (mapped == null || !StringTools.startsWith(mapped, 'assets/')) return prefix + LegacyRegistryPaths.canonical(relative);
    return prefix + mapped.substr('assets/'.length);
  }

  function addDirectories(root:String, relative:String):Void
  {
    final parts = relative.split('/');
    var parent = root;
    for (i in 0...parts.length)
    {
      var children = directoryChildren.get(parent);
      if (children == null)
      {
        children = [];
        directoryChildren.set(parent, children);
      }
      if (!children.contains(parts[i])) children.push(parts[i]);
      parent += '/' + parts[i];
    }
  }

  public override function readDirectory(path:String):Array<String>
  {
    path = Path.normalize(path);
    final children = directoryChildren.get(path);
    if (children == null) return super.readDirectory(path);
    final result = super.exists(path) && super.isDirectory(path) ? super.readDirectory(path) : [];
    for (child in children)
      if (!result.contains(child)) result.push(child);
    result.sort(Reflect.compare);
    return result;
  }

  public override function exists(path:String):Bool
  {
    path = Path.normalize(path);
    if (directoryChildren.exists(path)) return true;
    return super.exists(resolvedFiles.get(path) ?? path);
  }

  public override function isDirectory(path:String):Bool
  {
    path = Path.normalize(path);
    if (directoryChildren.exists(path)) return true;
    if (resolvedFiles.exists(path)) return false;
    return super.isDirectory(path);
  }

  public override function getFileBytes(path:String):Null<Bytes>
  {
    path = Path.normalize(path);
    return super.getFileBytes(resolvedFiles.get(path) ?? path);
  }

  public override function getFileContent(path:String):Null<String>
  {
    return getFileBytes(path)?.toString();
  }

  public function invalidateAliases():Void
  {
    resolvedFiles.clear();
    modListings.clear();
    directoryChildren.clear();
  }

  public static function resolveAssetPath(fileSystem:polymod.fs.PolymodFileSystem.IFileSystem, path:String):String
  {
    if (!Std.isOfType(fileSystem, LegacyAssetFileSystem)) return path;
    final legacyFileSystem:LegacyAssetFileSystem = cast fileSystem;
    return legacyFileSystem.resolvedFiles.get(Path.normalize(path)) ?? path;
  }
}
#end
