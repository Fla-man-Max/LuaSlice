package funkin.ui.debug.notestyle;

import funkin.data.notestyle.NoteStyleRegistry;
import funkin.modding.PolymodHandler;
import haxe.Json;
import haxe.io.Path;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

typedef NoteStyleDestination =
{
  var label:String;
  var root:String;
  var isMod:Bool;
}

class NoteStyleFiles
{
  public static final MY_MOD:String = 'My Note Styles';
  public static final STYLES_PATH:String = 'gameplay/notestyles';

  public static function listStyleIds():Array<String>
  {
    var ids:Array<String> = NoteStyleRegistry.instance.listEntryIds().copy();
    ids.sort(Reflect.compare);
    return ids;
  }

  public static function gameFolder():String
  {
    return PolymodHandler.CORE_FOLDER ?? 'assets';
  }

  public static function myModRoot():String
  {
    return Path.join([PolymodHandler.MOD_FOLDER, MY_MOD]);
  }

  public static function modFolders():Array<String>
  {
    var result:Array<String> = [];
    #if sys
    var root:String = PolymodHandler.MOD_FOLDER;
    try
    {
      if (FileSystem.exists(root) && FileSystem.isDirectory(root))
      {
        for (name in FileSystem.readDirectory(root))
        {
          var folder:String = Path.join([root, name]);
          if (FileSystem.isDirectory(folder) && FileSystem.exists(Path.join([folder, polymod.PolymodConfig.modMetadataFile]))) result.push(name);
        }
      }
    }
    catch (_:Dynamic) {}
    #end
    result.sort(Reflect.compare);
    return result;
  }

  public static function destinations():Array<NoteStyleDestination>
  {
    var result:Array<NoteStyleDestination> = [{label: '$MY_MOD (mod)', root: myModRoot(), isMod: true}];
    for (name in modFolders())
    {
      if (name == MY_MOD) continue;
      result.push({label: '$name (mod)', root: Path.join([PolymodHandler.MOD_FOLDER, name]), isMod: true});
    }
    result.push({label: 'Game assets', root: gameFolder(), isMod: false});
    return result;
  }

  public static function modWithStyle(id:String):Null<String>
  {
    #if sys
    for (name in modFolders())
    {
      var root:String = Path.join([PolymodHandler.MOD_FOLDER, name]);
      if (FileSystem.exists(filePath(root, id))) return root;
    }
    #end
    return null;
  }

  public static function filePath(root:String, id:String):String
  {
    return Path.join([root, STYLES_PATH, id, id + '.json']);
  }

  public static function cleanId(text:String):String
  {
    var id:String = ~/[^A-Za-z0-9_-]+/g.replace(StringTools.trim(text), '-');
    return ~/^-+|-+$/g.replace(id, '');
  }

  public static function check(id:String, text:String):Null<String>
  {
    try
    {
      if (NoteStyleRegistry.instance.parseEntryDataRaw(text, filePath('', id)) == null) return 'The style could not be read back, so nothing was saved.';
    }
    catch (error:Dynamic)
    {
      return 'The style is not valid, so nothing was saved: $error';
    }
    return null;
  }

  public static function write(root:String, id:String, data:Dynamic):Null<String>
  {
    #if sys
    if (id == '') return 'Type a style name first.';
    var text:String = Json.stringify(data, null, '  ') + '\n';
    var problem:Null<String> = check(id, text);
    if (problem != null) return problem;
    try
    {
      FileSystem.createDirectory(Path.join([root, STYLES_PATH, id]));
      if (root == myModRoot()) ensureMyMod(root);
      File.saveContent(filePath(root, id), text);
    }
    catch (error:Dynamic)
    {
      return 'Could not write the file: $error';
    }
    return null;
    #else
    return 'Saving is not supported on this platform.';
    #end
  }

  #if sys
  static function ensureMyMod(root:String):Void
  {
    var meta:String = Path.join([root, polymod.PolymodConfig.modMetadataFile]);
    if (FileSystem.exists(meta)) return;
    File.saveContent(meta, Json.stringify({
      title: MY_MOD,
      description: 'Note styles made in the Note Style Editor.',
      homepage: '',
      id: 'my-note-styles',
      contributors: [{name: 'Note Style Editor', role: 'Creator'}],
      api_version: '0.8.7',
      mod_version: '1.0.0',
      license: '',
      metadata: {}
    }, null, '    ') + '\n');
  }
  #end
}
