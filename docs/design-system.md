# Design system

How the Alienware Control Panel and the panel are drawn. Everything is built from DMS theme roles, so a new wallpaper or theme recolours it without edits.

## Colour

Colour comes from solid Material containers, never from transparent overlays of one accent.

| Family | Container | Text on it | Used for |
|---|---|---|---|
| primary | `primaryContainer` | `onPrimaryContainer` | the processor: CPU temperature, CPU fan, CPU live card, drive, plugged-in card |
| secondary | `secondaryContainer` | `onSecondaryContainer` | integrated GPU, battery |
| tertiary | `tertiaryContainer` | `onTertiaryContainer` | the NVIDIA GPU and its fan |
| neutral | `surfaceContainerHigh` | `surfaceText` | everything else |

- CPU is always primary and GPU is always tertiary, on every page and in every graph.
- The window glows in the current thermal mode's colour (`Presentation.modeTone`) and in `tertiary`, as two radial lights behind the content.
- Inside a coloured card, tiles are a 10 % wash of the card's text colour (`ink`), so they stay readable on any theme.

## Shape

One cookie, burst or clover per meaning (`ShapeIcon`, `DMaterialShape`): cookie9 for overviews, clover4 for graphics, softBurst for fans, puffy for power, gem for health. Cards use a 32 px radius, hero cards 36–40 px, pills are fully round. The rail's selection pill slides with an OutBack curve.

## Icons

`BarGlyph` is our own icon family, drawn on a 24-unit grid as filled paths with even-odd cut-outs and a 1.2 px rounded outline, so every icon has the same soft weight at 16 to 36 px. It holds 29 glyphs: fan, chip, card, vram, bolt, thermo, gauge, flame, check, battery, plug, heart, clock, disk, shield, shieldplus, sliders, sun, swap, terminal, cube, puzzle, alert, info, pencil, dashboard, pulse and moon. `ShapeIcon` maps the Material names used across the plugin onto them, so nothing in the panel comes from the system symbol font. `ModeGlyph` draws the five thermal modes.

To add one: put its path in `BarGlyph.paths`, map the name in `ShapeIcon.own`. Cut-outs need at least 2.6 units across, or the outline closes them at small sizes.

## Type

Google Sans Flex through DMS. Page titles and big numbers use weight 850–900 at width 85–90 (`font.variableAxes`), labels weight 500, with tabular figures (`tnum`) for any number that changes.

## Layout

- The window is a floating DMS window with a floating navigation rail on the left (92 px) and a page on the right.
- Pages are bento grids: two columns at 860 px of content or more, one below. A card never leaves empty space beside it on a wide window; short rows pair up (turbo with the live CPU card, drive with battery, iGPU with dGPU).
- iGPU is always on the left and the dGPU on the right.
- Every page shows the mode and power draw at its top right.

## Motion

Pages rise and fade in (OutBack, 380 ms). Gauges ease to their value (OutCubic, 600 ms), the fan rotor spins with the real rpm, and every animation stops with *Reduce motion* or when the window is hidden.
