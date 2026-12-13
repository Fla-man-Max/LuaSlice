assert(menuShared == 42, 'Other isolated menu script leaked its globals')
local creates = 0
local probe = false
function onCustom(id)
  if id == 'script-menu-probe' then probe = true end
end
function onCreate() creates = creates + 1 end
function onDestroy()
  if not probe then return end
  assert(creates == 1, 'Class-scoped menu script did not execute exactly once')
  debugPrint('SCRIPT_MENU_CLASS_HOOKS_OK')
end
