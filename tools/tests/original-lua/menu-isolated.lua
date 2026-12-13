assert(menuShared == 42, 'Menu isolated chunk did not inherit shared helpers')
menuShared = 100
local creates, updates = 0, 0
local probe = false
function onCustom(id)
  if id == 'script-menu-probe' then probe = true end
end
function onCreate()
  assert(menuShared == 100, 'Menu isolated globals were overwritten')
  creates = creates + 1
end
function onUpdate(elapsed) updates = updates + 1 end
function onDestroy()
  if not probe then return end
  assert(creates == 1 and updates == 1, 'Isolated menu hooks did not execute exactly once')
  debugPrint('SCRIPT_MENU_ISOLATED_HOOKS_OK')
end
