function onCreate()
    createLuaOptionPage('lua-regression', 'Lua Test')
    addLuaCheckbox('lua-regression', 'testToggle', 'Test Toggle', 'Regression toggle', false)
    addLuaNumber('lua-regression', 'testNumber', 'Test Number', 'Regression number', 2, 0, 10, 1, 0)
    addLuaEnum('lua-regression', 'testChoice', 'Test Choice', 'Regression choice', {'One', 'Two'}, 'One')
end
