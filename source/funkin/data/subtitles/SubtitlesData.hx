package funkin.data.subtitles;

import funkin.util.SRTUtil.SubtitleEntry;

class SubtitlesData
{
  public var data:Array<SubtitleEntry>;

  public function new(data:Array<SubtitleEntry>)
  {
    this.data = data;
  }

  public function renumber():Void
  {
    for (index in 0...data.length) data[index].id = index + 1;
  }
}
