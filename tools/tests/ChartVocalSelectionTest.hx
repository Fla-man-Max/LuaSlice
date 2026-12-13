import luaslice.ui.ChartVocalSelection;

class ChartVocalSelectionTest
{
  static function main():Void
  {
    final cases = [
      {ids: ['bf', 'gf'], variation: '', files: [''], count: 0, legacy: ''},
      {ids: ['bf', 'gf'], variation: 'default', files: ['bf', 'gf', ''], count: 2, legacy: null},
      {ids: ['bf', 'gf'], variation: '', files: ['bf', ''], count: 1, legacy: null},
      {ids: ['bf', 'gf'], variation: 'pico', files: ['bf', ''], count: 0, legacy: ''},
      {ids: ['bf', 'gf'], variation: 'pico', files: ['bf-pico', ''], count: 1, legacy: null},
      {ids: [], variation: '', files: [''], count: 0, legacy: ''},
      {ids: ['custom'], variation: '', files: ['custom', ''], count: 1, legacy: null},
      {ids: ['bf', 'gf'], variation: 'pico', files: [''], count: 0, legacy: ''},
      {ids: ['bf', 'gf'], variation: '', files: [], count: 0, legacy: null}
    ];
    for (test in cases)
    {
      final result = ChartVocalSelection.resolve(test.ids, test.variation, key -> test.files.contains(key));
      if (result.count != test.count || result.legacyKey != test.legacy)
        throw 'Incorrect vocal selection for ' + test.variation + ': ' + test.files;
    }
    if (ChartVocalSelection.trackKey('bf', 'default') != 'bf' || ChartVocalSelection.trackKey('bf', 'pico') != 'bf-pico')
      throw 'Vocal key did not match the FNFC variation naming convention';
    Sys.println('CHART_VOCAL_SELECTION_OK: ' + (cases.length + 1) + ' checks');
  }
}
