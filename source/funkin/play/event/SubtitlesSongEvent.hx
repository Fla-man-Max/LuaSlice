package funkin.play.event;

import funkin.data.event.SongEventSchema;
import funkin.data.event.SongEventSchema.SongEventFieldType;
import funkin.data.song.SongData.SongEventData;

/**
 * Shows a line of subtitles for a while. Only shows when subtitles are turned on in the Options.
 */
class SubtitlesSongEvent extends SongEvent
{
  public function new() super('Subtitles');

  public override function getTitle():String return 'Subtitles';

  public override function handleEvent(data:SongEventData):Void
  {
    var text:String = data.getString('text') ?? '';
    var seconds:Float = data.getFloat('duration') ?? 3.0;
    PlayState.instance?.subtitles?.showEventText(text, seconds);
  }

  public override function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'text',
        title: 'Text',
        defaultValue: '',
        type: SongEventFieldType.STRING
      },
      {
        name: 'duration',
        title: 'Duration',
        defaultValue: 3.0,
        min: 0.1,
        step: 0.1,
        type: SongEventFieldType.FLOAT,
        units: 'seconds'
      }
    ]);
  }
}
