package luaslice.ui;

class ChartVocalSelection
{
  public static function trackKey(id:String, variation:String):String
  {
    return id + (variation == null || StringTools.trim(variation) == '' || variation == 'default' ? '' : '-' + variation);
  }

  public static function resolve(ids:Array<String>, variation:String, hasTrack:String->Bool):{count:Int, legacyKey:Null<String>}
  {
    var count = 0;
    for (id in ids) if (hasTrack(trackKey(id, variation))) count++;
    final legacy:Null<String> = count == 0 && hasTrack('') ? '' : null;
    return {count: count, legacyKey: legacy};
  }
}
