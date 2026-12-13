contractSetting = 0;

function readContractSetting() {
    return contractSetting;
}

function stopContract() {
    setVar('stopContractHScriptRan', true);
    return Function_Continue;
}

function onSpawnNote(note) {
    if (note == null || note.noteData == null) throw 'HScript spawn callback did not receive a native note';
    setVar('hscriptSpawnContract', true);
}

function opponentNoteHitPre(note) {
    if (note == null || note.hasBeenHit) throw 'Opponent pre-hit hook ran after the hit';
    setVar('hscriptPreHitContract', true);
}

function opponentNoteHit(note) {
    if (note == null || (Reflect.getProperty(note, 'hasBeenHit') != true && Reflect.getProperty(note, 'hitNote') != true))
        throw 'Opponent hit hook ran before the native hit';
    setVar('hscriptHitContract', true);
}
