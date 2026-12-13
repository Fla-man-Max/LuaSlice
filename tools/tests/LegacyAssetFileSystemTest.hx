import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.io.Path;
import polymod.backends.PolymodAssetLibrary;
import polymod.backends.StubBackend;
import luaslice.modding.LegacyAssetFileSystem;
import sys.FileSystem;
import sys.io.File;

class LegacyAssetFileSystemTest
{
  static var checks:Int = 0;

  static function expect(value:Bool, label:String):Void
  {
    if (!value) throw 'FAILED: ' + label;
    checks++;
  }

  static function write(root:String, relative:String, text:String):Void
  {
    final path = Path.join([root, relative]);
    FileSystem.createDirectory(Path.directory(path));
    File.saveContent(path, text);
  }

  static function main():Void
  {
    final root = '.work/legacy-assets/' + Date.now().getTime() + '-' + Std.random(1000000);
    FileSystem.createDirectory(root);
    final low = root + '/low';
    final high = root + '/high';
    final aliases:Map<String, String> = [];
    final source = File.getContent('source/funkin/modding/compat/Paths.hx');
    final pair = ~/'([^']+)' => '([^']+)'/g;
    var position = 0;
    while (pair.matchSub(source, position))
    {
      aliases.set(pair.matched(1), pair.matched(2));
      position = pair.matchedPos().pos + pair.matchedPos().len;
    }
    expect(aliases.exists('assets/images/characters/BOYFRIEND.png'), 'Tests use the engine asset compatibility table');
    final image = 'gameplay/characters/bf/bf.png';
    write(low, image, 'low canonical');
    for (id in ['low', 'high'])
      write(root + '/' + id, '_polymod_meta.json', haxe.Json.stringify({
        id: id, title: id, description: '', api_version: '0.8.7', mod_version: '1.0.0',
        contributors: [{name: 'test', role: 'test'}], license: '', homepage: ''
      }));
    write(high, 'images/characters/BOYFRIEND.png', 'high legacy');
    write(high, 'data/characters/bf.json', '{"name":"legacy"}');
    write(high, 'scripts/characters/bf.hxc', 'class Example {}');
    final songAudio = ['Inst.ogg', 'Voices-bf.ogg', 'Inst-erect.ogg', 'Voices-dad-erect.ogg'];
    for (name in songAudio)
    {
      write(low, 'gameplay/songs/custom/' + name, 'low ' + name);
      write(high, 'songs/custom/' + name, 'high ' + name);
    }
    write(low, '_merge/gameplay/characters/bf/bf.json', '[{"op":"add","path":"/animations/-","value":"low"}]');
    write(high, '_merge/data/characters/bf.json', '[{"op":"add","path":"/animations/-","value":"high"}]');
    final fs = new LegacyAssetFileSystem({modRoot: root, autoScan: false}, aliases);
    final files = fs.readDirectoryRecursive(high);
    expect(files.contains(image), 'Legacy images are indexed under the Preview 4 asset ID');
    expect(fs.getFileContent(high + '/' + image) == 'high legacy', 'Canonical lookup reads legacy bytes without copying');
    expect(fs.exists(high + '/' + image), 'Virtual canonical asset exists');
    expect(!FileSystem.exists(high + '/' + image), 'Compatibility does not create files in the mod');
    expect(fs.getFileContent(high + '/gameplay/characters/bf/bf.json') == '{"name":"legacy"}', 'Legacy registry data is readable');
    expect(files.filter(path -> StringTools.endsWith(path, '.hxc')).length == 1, 'Script aliases are indexed once');
    expect(files.contains('gameplay/characters/bf/bf.hxc'), 'Script discovery receives the canonical ID');

    final library = PolymodAssetLibrary.build({
      framework: CUSTOM,
      customBackend: AssetTestBackend,
      fileSystem: fs,
      modIds: ['low', 'high'],
      modDirs: [low, high],
      ignoredFiles: [],
      extensionMap: [],
      assetPrefix: 'assets/'
    });
    expect(library != null, 'Actual Polymod asset library initializes');
    expect(library.getBytesDirectly(library.file('assets/' + image)).toString() == 'high legacy',
      'Higher-priority legacy mod overrides lower-priority canonical mod');
    expect(library.file('assets/' + image) == high + '/images/characters/BOYFRIEND.png',
      'Native decoders receive a real folder file, not a virtual filename');
    for (name in songAudio)
      expect(library.getBytesDirectly(library.file('assets/gameplay/songs/custom/' + name)).toString() == 'high ' + name,
        'Higher-priority legacy song audio wins: ' + name);
    @:privateAccess polymod.Polymod.assetLibrary = library;
    final merged:Dynamic = haxe.Json.parse(library.mergeAndAppendText('assets/gameplay/characters/bf/bf.json', '{"animations":[]}'));
    final animations:Array<String> = merged.animations;
    expect(animations.join(',') == 'low,high', 'Legacy and current JSON patches apply once in mod priority order');
    expect(fs.isDirectory(high + '/gameplay/characters/bf'), 'Virtual registry directory exists');
    expect(fs.readDirectory(high + '/gameplay/characters/bf').contains('bf.json'), 'Virtual directory lists registry data');
    expect(fs.readDirectoryRecursive(high + '/gameplay/characters/bf').contains('bf.hxc'), 'Subdirectory traversal lists aliased scripts');

    final registryCases = [
      ['data/stages/custom.json', 'gameplay/stages/custom/custom.json'],
      ['data/notestyles/custom.json', 'gameplay/notestyles/custom/custom.json'],
      ['data/players/custom.json', 'gameplay/playable-characters/custom/custom.json'],
      ['data/dialogue/boxes/custom.json', 'gameplay/dialogue/boxes/custom/custom.json'],
      ['data/dialogue/speakers/custom.json', 'gameplay/dialogue/speakers/custom/custom.json'],
      ['data/dialogue/conversations/custom.json', 'gameplay/dialogue/conversations/custom/custom.json'],
      ['data/levels/custom.json', 'ui/story-mode/levels/custom.json'],
      ['data/ui/freeplay/styles/custom.json', 'ui/freeplay/styles/custom/custom.json'],
      ['data/ui/freeplay/albums/custom.json', 'ui/freeplay/albums/custom.json'],
      ['data/stickerpacks/custom.json', 'ui/loading/stickers/stickerpacks/custom.json'],
      ['data/songs/custom/custom-chart.json', 'gameplay/songs/custom/custom-chart.json'],
      ['data/songs/custom/custom-metadata-alt.json', 'gameplay/songs/custom/custom-metadata-alt.json'],
      ['scripts/characters/custom.hxc', 'gameplay/characters/custom/custom.hxc'],
      ['scripts/stages/props/Sprite.hxc', 'scripts/stages/props/Sprite.hxc'],
      ['scripts/menu/example.lua', 'scripts/menu/example.lua']
    ];
    for (paths in registryCases)
      expect(luaslice.modding.LegacyRegistryPaths.canonical(paths[0]) == paths[1], 'Registry path: ' + paths[0]);

    write(high, image, 'high canonical');
    fs.invalidateAliases();
    fs.readDirectoryRecursive(high);
    expect(fs.getFileContent(high + '/' + image) == 'high canonical', 'Reload invalidates legacy winners after a canonical file is added');
    final canonicalFs = new LegacyAssetFileSystem({modRoot: root, autoScan: false}, aliases);
    final canonicalFiles = canonicalFs.readDirectoryRecursive(high);
    expect(canonicalFs.getFileContent(high + '/' + image) == 'high canonical', 'Canonical asset wins within the same mod');
    expect(canonicalFiles.filter(path -> path == image).length == 1, 'Mixed layout lists one logical asset');
    expect(canonicalFs.getFileContent(high + '/images/characters/BOYFRIEND.png') == 'high canonical', 'Legacy requests use the same canonical winner');

    final output = new BytesOutput();
    final bytes = Bytes.ofString('archive legacy');
    final entries = new List<haxe.zip.Entry>();
    entries.add({fileName: '_polymod_meta.json', fileSize: 2, fileTime: Date.now(), compressed: false,
      dataSize: 2, data: Bytes.ofString('{}'), crc32: null});
    entries.add({fileName: 'images/characters/BOYFRIEND.png', fileSize: bytes.length, fileTime: Date.now(), compressed: false,
      dataSize: bytes.length, data: bytes, crc32: null});
    new haxe.zip.Writer(output).write(entries);
    File.saveBytes(root + '/archived.zip', output.getBytes());
    final zipFs = new LegacyAssetFileSystem({modRoot: root, autoScan: true}, aliases);
    expect(zipFs.readDirectoryRecursive(root + '/archived').contains(image), 'Archive assets receive canonical IDs');
    expect(zipFs.getFileContent(root + '/archived/' + image) == 'archive legacy', 'Archive alias reads the original entry');
    expect(zipFs.getFileContent(root + '/archived/gameplay/characters/missing/missing.png') == null, 'Unknown asset remains missing');
    Sys.println('LEGACY_ASSET_FILESYSTEM_OK: ' + checks + ' checks');
  }
}

class AssetTestBackend extends StubBackend
{
  public override function init(?params:polymod.Polymod.FrameworkParams):Bool return true;
}
