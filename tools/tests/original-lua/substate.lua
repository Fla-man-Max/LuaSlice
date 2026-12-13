local creates, posts, updates = 0, 0, 0
function onCreate()
    creates = creates + 1
    assert(setProperty('state.persistentUpdate', true), 'Missing substate property owner')
    assert(addText('substate-regression', 5, 5, 220, 'Substate ownership regression', 12), 'Could not create substate text')
end
function onCreatePost()
    posts = posts + 1
end
function onUpdate(elapsed)
    assert(elapsed == 0.25, 'Substate update argument changed')
    updates = updates + 1
end
function onDestroy()
    assert(creates == 1 and posts == 1 and updates == 1, 'Substate callbacks did not run exactly once')
    debugPrint('LUA_SUBSTATE_LIFECYCLE_OK')
end
