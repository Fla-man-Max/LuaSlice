class LocaleGuardMacroTest
{
  static function main():Void
  {
    LocaleGuardCapabilities.locales = [];
    if (LocaleGuardCapabilities.language != 'en') throw 'Empty locale list has no fallback';
    LocaleGuardCapabilities.locales = [null];
    if (LocaleGuardCapabilities.language != 'en') throw 'Null locale entry has no fallback';
    LocaleGuardCapabilities.locales = [{language: null}];
    if (LocaleGuardCapabilities.language != 'en') throw 'Missing locale language has no fallback';
    LocaleGuardCapabilities.locales = [{language: 'pl'}];
    if (LocaleGuardCapabilities.language != 'pl') throw 'Guard replaced an available language';
    Sys.println('LOCALE_GUARD_OK: 4 checks');
  }
}

@:build(funkin.util.macro.PlatformMacro.buildCapabilitiesLocale())
class LocaleGuardCapabilities
{
  public static var locales:Array<{language:String}> = [];
  public static var language(get, never):String;

  static function get_language():String
  {
    var locales = LocaleGuardCapabilities.locales;
    return locales[0].language;
  }
}
