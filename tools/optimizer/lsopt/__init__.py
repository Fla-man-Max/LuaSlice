"""LuaSlice optimizer: measures a build or a mod, and prepares smaller copies of its assets.

Nothing here changes an original file. Converted copies go to a work folder, and only `apply` writes
into a game folder, keeping a backup of everything it replaces.
"""

VERSION = "1.0.0"
