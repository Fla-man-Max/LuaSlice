package luaslice.psych;

#if sys
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.importer.PsychEngineImporter;
import haxe.Json;
import luaslice.psych.PsychCharacterConverter.PsychCharacterInfo;
import luaslice.psych.PsychStageConverter.PsychStageUsers;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

private typedef PsychChart =
{
  var difficulty:String;
  var song:Dynamic;
}

class PsychSongConverter
{
  static final DIFFICULTY_ORDER:Array<String> = ['easy', 'normal', 'hard'];
  static final FALLBACK_PLAYER:String = 'bf';
  static final FALLBACK_OPPONENT:String = 'dad';
  static final FALLBACK_GIRLFRIEND:String = 'gf';
  static final FALLBACK_STAGE:String = 'mainStage';
  static final BASE_ASSETS:String = 'assets/gameplay';

  public static function convert(source:String, output:String, report:PsychReport, characters:Map<String, PsychCharacterInfo>, stages:Map<String, Dynamic>,
      stageUsers:Map<String, PsychStageUsers>):Array<String>
  {
    var converted:Array<String> = [];
    var dataFolder = Path.join([source, 'data']);
    if (!isDirectory(dataFolder)) return converted;
    var names = FileSystem.readDirectory(dataFolder);
    names.sort(Reflect.compare);
    for (name in names)
    {
      var folder = Path.join([dataFolder, name]);
      if (!isDirectory(folder)) continue;
      var charts = readCharts(folder, name, report);
      if (charts.length == 0) continue;
      var id = songId(name);
      if (convertSong(source, output, id, name, folder, charts, report, characters, stages, stageUsers)) converted.push(id);
    }
    return converted;
  }

  public static function songId(folderName:String):String
  {
    var id = ~/[~&;:<>#\s]+/g.replace(folderName.toLowerCase(), '-');
    return ~/[.,'"%?!]/g.replace(id, '');
  }

  static function readCharts(folder:String, name:String, report:PsychReport):Array<PsychChart>
  {
    var charts:Array<PsychChart> = [];
    var files = FileSystem.readDirectory(folder);
    files.sort(Reflect.compare);
    for (file in files)
    {
      if (Path.extension(file).toLowerCase() != 'json' || file.toLowerCase() == 'events.json') continue;
      var song = PsychEngineImporter.parseRaw(File.getContent(Path.join([folder, file])), file);
      if (song == null || !PsychEngineImporter.isChart(song)) continue;
      var difficulty = PsychEngineImporter.inferDifficulty(Path.withoutExtension(file), name);
      var duplicate = false;
      for (chart in charts) if (chart.difficulty == difficulty) duplicate = true;
      if (duplicate) report.warn('Song "$name": more than one chart for difficulty "$difficulty". Using the first one ($file is ignored).');
      else
        charts.push({difficulty: difficulty, song: song});
    }
    charts.sort((a, b) -> difficultyRank(a.difficulty) - difficultyRank(b.difficulty));
    return charts;
  }

  static function difficultyRank(difficulty:String):Int
  {
    var index = DIFFICULTY_ORDER.indexOf(difficulty);
    return index >= 0 ? index : DIFFICULTY_ORDER.length;
  }

  static function convertSong(source:String, output:String, id:String, name:String, folder:String, charts:Array<PsychChart>, report:PsychReport, converted:Map<String, PsychCharacterInfo>, stages:Map<String, Dynamic>,
      stageUsers:Map<String, PsychStageUsers>):Bool
  {
    var base = charts[0];
    for (chart in charts) if (chart.difficulty == 'normal') base = chart;

    var events:Dynamic = null;
    var eventsPath = Path.join([folder, 'events.json']);
    if (FileSystem.exists(eventsPath)) events = PsychEngineImporter.parseRaw(File.getContent(eventsPath), 'events.json');

    var scrollSpeed:Map<String, Float> = [];
    var notes:Map<String, Array<funkin.data.song.SongData.SongNoteData>> = [];
    var chartEvents:Array<funkin.data.song.SongData.SongEventData> = [];
    var difficulties:Array<String> = [];
    for (chart in charts)
    {
      var migrated = PsychEngineImporter.migrateChartData(chart.song, chart.difficulty, events);
      scrollSpeed.set(chart.difficulty, migrated.scrollSpeed.get(chart.difficulty));
      notes.set(chart.difficulty, migrated.notes.get(chart.difficulty));
      if (chart == base) chartEvents = migrated.events;
      difficulties.push(chart.difficulty);
    }
    for (chart in charts)
      if (chart != base && Reflect.field(chart.song, 'events') != null && Std.string(Reflect.field(chart.song, 'events')) != Std.string(Reflect.field(base.song, 'events')))
        report.warn('Song "$name": the events of "${chart.difficulty}" differ from "${base.difficulty}". LuaSlice shares one event list, so only "${base.difficulty}" events are kept.');

    for (field in ['arrowSkin', 'splashSkin'])
    {
      var skin = Std.string(Reflect.field(base.song, field) ?? '');
      if (skin != '') report.warn('Song "$name": $field "$skin" is not supported. The default notes and splashes are used.');
    }
    if (Reflect.field(base.song, 'disableNoteRGB') == true) report.warn('Song "$name": disableNoteRGB is not supported. Notes use the note colors of LuaSlice.');

    var metadata = PsychEngineImporter.migrateMetadata(base.song, base.difficulty);
    metadata.playData.difficulties = difficulties;
    metadata.playData.ratings = [for (difficulty in difficulties) difficulty => 1];
    applyCharacters(metadata, name, report, converted);
    if (!applyPsychStage(metadata, base.song, stages, stageUsers)) applyStage(metadata, name, report, converted);

    var inst = copyAudio(source, output, id, name, metadata, report, converted);
    if (!inst) report.warn('Song "$name": no Inst audio found in songs/$name. The song will not play.');

    var songFolder = Path.join([output, 'gameplay', 'songs', id]);
    FileSystem.createDirectory(songFolder);
    var rawMetadata:Dynamic = Json.parse(metadata.serialize());
    if (rawMetadata.artist == null) rawMetadata.artist = 'Unknown';
    File.saveContent(Path.join([songFolder, '$id-metadata.json']), Json.stringify(rawMetadata, null, '  ') + '\n');
    File.saveContent(Path.join([songFolder, '$id-chart.json']), new SongChartData(scrollSpeed, chartEvents, notes).serialize());
    report.info('Song "$name" -> "$id" (${difficulties.join(', ')}).');
    return true;
  }

  static function applyCharacters(metadata:SongMetadata, name:String, report:PsychReport, converted:Map<String, PsychCharacterInfo>):Void
  {
    var characters = metadata.playData.characters;
    characters.player = knownOr('characters', characters.player, FALLBACK_PLAYER, name, report, converted);
    characters.opponent = knownOr('characters', characters.opponent, FALLBACK_OPPONENT, name, report, converted);
    characters.girlfriend = knownOr('characters', characters.girlfriend, FALLBACK_GIRLFRIEND, name, report, converted);
  }

  static function applyStage(metadata:SongMetadata, name:String, report:PsychReport, converted:Map<String, PsychCharacterInfo>):Void
  {
    metadata.playData.stage = knownOr('stages', metadata.playData.stage, FALLBACK_STAGE, name, report, converted);
  }

  static function applyPsychStage(metadata:SongMetadata, song:Dynamic, stages:Map<String, Dynamic>, stageUsers:Map<String, PsychStageUsers>):Bool
  {
    var stageId = Std.string(Reflect.field(song, 'stage') ?? '');
    if (stageId == '' || !stages.exists(stageId)) return false;
    metadata.playData.stage = stageId;
    if (Reflect.field(stages.get(stageId), 'isPixelStage') == true) metadata.playData.noteStyle = 'pixel';
    if (!stageUsers.exists(stageId))
      stageUsers.set(stageId, {
        player: Std.string(Reflect.field(song, 'player1') ?? 'bf'),
        opponent: Std.string(Reflect.field(song, 'player2') ?? 'dad'),
        girlfriend: Std.string(Reflect.field(song, 'gfVersion') ?? Reflect.field(song, 'player3') ?? 'gf')
      });
    if (Reflect.field(stages.get(stageId), 'hide_girlfriend') == true) metadata.playData.characters.girlfriend = '';
    return true;
  }

  static function knownOr(kind:String, id:String, fallback:String, song:String, report:PsychReport, converted:Map<String, PsychCharacterInfo>):String
  {
    if (kind == 'characters' && converted.exists(id)) return id;
    var folder = Path.join([BASE_ASSETS, kind]);
    if (!isDirectory(folder)) return id;
    if (FileSystem.exists(Path.join([folder, id])) || FileSystem.exists(Path.join([folder, id + '.json']))) return id;
    report.warn('Song "$song": the ${kind == 'stages' ? 'stage' : 'character'} "$id" is not converted yet. Using "$fallback" instead for now.');
    return fallback;
  }

  static function copyAudio(source:String, output:String, id:String, name:String, metadata:SongMetadata, report:PsychReport, converted:Map<String, PsychCharacterInfo>):Bool
  {
    var audio = Path.join([source, 'songs', name]);
    if (!isDirectory(audio)) audio = Path.join([source, 'songs', id]);
    if (!isDirectory(audio)) return false;
    var target = Path.join([output, 'gameplay', 'songs', id]);
    FileSystem.createDirectory(target);
    var characters = metadata.playData.characters;
    var hasInst = false;
    var playerVocalsStem = vocalsStem(converted, characters.player, 'voices-player');
    var opponentVocalsStem = vocalsStem(converted, characters.opponent, 'voices-opponent');
    var playerVocals:Array<String> = [];
    var opponentVocals:Array<String> = [];

    for (file in FileSystem.readDirectory(audio))
    {
      var lower = file.toLowerCase();
      var extension = Path.extension(lower);
      if (extension != 'ogg' && extension != 'mp3' && extension != 'wav') continue;
      if (extension != 'ogg') report.warn('Song "$name": "$file" is not .ogg. LuaSlice expects .ogg audio.');
      var stem = Path.withoutExtension(lower);
      var targetName:Null<String> = null;
      if (stem == 'inst') targetName = 'Inst.ogg';
      else if (stem == 'voices-player' || stem == playerVocalsStem)
      {
        targetName = 'Voices-' + characters.player + '.ogg';
        playerVocals.push(characters.player);
      }
      else if (stem == 'voices-opponent' || stem == opponentVocalsStem)
      {
        targetName = 'Voices-' + characters.opponent + '.ogg';
        opponentVocals.push(characters.opponent);
      }
      else if (stem == 'voices')
      {
        targetName = 'Voices-' + characters.player + '.ogg';
        playerVocals.push(characters.player);
        report.info('Song "$name": single Voices file is played as the player vocals.');
      }
      else
      {
        report.warn('Song "$name": audio file "$file" has a custom name and is not used yet.');
        continue;
      }
      if (stem == 'inst') hasInst = true;
      File.copy(Path.join([audio, file]), Path.join([target, targetName]));
    }

    characters.playerVocals = playerVocals;
    characters.opponentVocals = opponentVocals;
    return hasInst;
  }

  static function vocalsStem(converted:Map<String, PsychCharacterInfo>, character:String, fallback:String):String
  {
    var info = converted.get(character);
    var file = info == null ? '' : info.vocalsFile;
    return file == '' ? fallback : 'voices-' + file.toLowerCase();
  }

  public static function writeLevel(output:String, levelId:String, title:String, songs:Array<String>):Void
  {
    var folder = Path.join([output, 'ui', 'story-mode', 'levels']);
    FileSystem.createDirectory(folder);
    File.saveContent(Path.join([folder, '$levelId.json']), Json.stringify({
      version: '1.0.0',
      name: title,
      titleAsset: 'ui/story-mode/levels/tutorial',
      background: '#F9CF51',
      songs: songs,
      props: []
    }, null, '  ') + '\n');
  }

  static function isDirectory(path:String):Bool
  {
    return FileSystem.exists(path) && FileSystem.isDirectory(path);
  }
}
#end
