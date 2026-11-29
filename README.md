# Life Clock for Omarchy

An animated desktop background for [Omarchy](https://omarchy.org): Conway's Game of Life that writes the current time into the grid every 10 seconds, then lets the digits dissolve into the colony.

It started as an Arduino sketch for a 64×64 RGB LED matrix and was ported to an Omarchy shell plugin.

- One generation per second on a toroidal grid, LED-style square cells
- At :00, :10, :20 … `HH:MM:SS` is stamped in as live cells and highlighted in the theme accent for a second
- Follows your Omarchy theme colors live
- Dead cells leave a short fading trail; the grid reseeds itself if it dies out
- Sits above the wallpaper and below all windows; clicks pass through to the desktop

## Install

```bash
omarchy plugin add https://github.com/veli-gasparovic/omarchy-gameoflife.git --enable
```

Remove it with `omarchy plugin remove vgasparovic.gameoflife`.

## Configure

Edit the properties at the top of `~/.config/omarchy/plugins/vgasparovic.gameoflife/LifeClock.qml`:

| Property | Default | Meaning |
|---|---|---|
| `cellSize` | `18` | Logical pixels per cell, including the gap |
| `cellGap` | `3` | Gap between cells |
| `tickMs` | `1000` | Milliseconds per generation |
| `stampEverySec` | `10` | How often the time is written into the grid |
| `highlightMs` | `1000` | How long the digits stay highlighted (evolution pauses) |
| `seedDensity` | `0.20` | Fraction of cells alive at start |
| `reseedBelow` | `0.02` | Reseed when population falls below this fraction |
| `fadeGenerations` | `4` | Length of the fading trail (0 disables) |
| `backgroundOpacity` | `0.92` | Opacity of the field over your wallpaper (1.0 hides it) |

If a change doesn't apply on save, run `omarchy restart shell`.

## License

MIT
