# Unify selectors

## Why

The pickers had drifted apart: Categorías used bordered cards with a check
on the navy surface, Ordenar used radio rows, channel quality opened a black
sheet with plain rows, and audio/subtitle tracks used dense list rows with a
divider. Same job, four looks.

## What

- One shared `SelectorTile` (and `SelectorSheetHeader`) in
  `lib/shared/widgets/selector_tile.dart`, styled like the category tiles:
  navy sheet, `surfaceHigh` card, soft border, accent tint + accent border +
  check when selected.
- Categorías, Ordenar and the other library menus, channel quality, and the
  audio/subtitle track picker all draw their options with it. Sorting drops
  the radio icons for the check.
- The theme carries the surface: bottom sheets, dialogs and popup menus share
  the navy `surface` with a soft border and rounded corners, so no sheet can
  come out black again.
- Selector chips (copy quality, season) match the tiles: `surfaceHigh`,
  soft border, accent tint/border/check when selected, radius 14.
