# HUD files

A HUD file sets how the health bar and the score text look in a song.

- `funkin-hud.json` is for the funkin note style.
- `pixel-hud.json` is for the pixel note style.
- Each file sits in the same folder as its note style file, in `assets/gameplay/notestyles/<style>/`.
- A note style with no HUD file uses the one from its fallback style.
- Every HUD file only changes its own note style. Saving `funkin-hud.json` does not change pixel, and the other way round.
- You only need to write the keys you want to change. Missing keys keep their normal value.

If a key has the wrong name, the whole file is ignored. The game then uses the normal values and prints an error in the log.

## healthBar

| Key | What it does |
| --- | --- |
| `assetPath` | The health bar picture. Default `gameplay/general/health-bar`. |
| `scale` | Size of the picture. `1.0` is normal, `2.0` is twice as big. |
| `isPixel` | `true` turns off smoothing, so pixel art stays sharp. |
| `distanceFromEdge` | How far the bar is from the edge of the screen, in pixels. The screen is 720 pixels tall. Normal scroll counts from the bottom edge. Downscroll counts from the top edge. A bigger number moves the bar further away from the edge. Default `72`. |
| `offsets` | `[x, y]` nudge in pixels. `[10, -5]` moves the bar 10 to the right and 5 up. |
| `inset` | How many pixels of the picture's frame stay uncovered around the coloured fill. Default `4`, which matches the frame of the normal health bar picture. A bigger number makes the fill smaller than the hole in the frame, so a gap shows around it. Use the thickness of the frame of your own picture. The game caps this number so the fill never shrinks to nothing. |
| `opponentColor` | Fill colour for the opponent side. `[red, green, blue]`, each 0 to 255. |
| `playerColor` | Fill colour for the player side, same format. |
| `matchIconColors` | `true` makes the bar take its two colours from the health icons. This is the only way to turn it on (the HUD Editor has a checkbox for it). Default `false`. |

## scoreText

| Key | What it does |
| --- | --- |
| `font` | The font picture. Default `ui/fonts/vcr-bmp`. |
| `x` | Sideways position, in pixels from the right end of the health bar. Default `-190`. |
| `y` | Up and down position, in pixels below the top of the health bar. A smaller number moves the text up. Default `30`. |
| `borderColor` | Colour of the outline around the text. `[red, green, blue]`, each 0 to 255. `[0, 0, 0]` is black. |
| `letterSpacing` | Space between letters. Negative numbers pull them closer. Default `-1`. |
| `format` | The wording. `{score}` is replaced by the score. Default `Score: {score}`. |
| `botPlayText` | The wording shown while Bot Play is on. |
| `size` | Size of the score text. `1.0` is normal. |
| `color` | Colour of the score text. `[red, green, blue]`, each 0 to 255. Default white. |
| `visible` | `false` hides the score. Default `true`. |

The score text is always lined up to the right.

## icons

| Key | What it does |
| --- | --- |
| `visible` | `false` hides both health icons. Default `true`. |
| `bop` | `false` stops the icons bouncing to the beat. Default `true`. |

## strumlines

| Key | What it does |
| --- | --- |
| `hideOpponent` | `true` hides the opponent arrows. Default `false`. |

The arrows themselves can not be moved by a HUD file.

## popups

| Key | What it does |
| --- | --- |
| `ratingOffsets` | `[x, y]` nudge in pixels for the rating ("Sick!"). Whole numbers only. |
| `comboOffsets` | `[x, y]` nudge in pixels for the combo numbers. Whole numbers only. |
| `ratingScale` | Size of the rating. `1.0` is normal. |
| `comboScale` | Size of the combo numbers. `1.0` is normal. |
| `showRating` | `false` hides the rating. Default `true`. |
| `showCombo` | `false` hides the combo numbers. Default `true`. |
| `stayTime` | How long they stay before fading. `1.0` is normal, `2.0` is twice as long. |

## downscroll

A HUD file can have a `downscroll` object with any of the keys above. When the player uses downscroll, those values replace the normal ones, so upscroll and downscroll can each have their own layout. The HUD Editor writes it for you.

