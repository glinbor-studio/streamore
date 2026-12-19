# 19 · App redesign: streaming-style home, live TV and copies

## Why
Películas and Series opened on one endless grid, the same title showed up
once per quality (4K, HD...), live TV listed every copy of a channel and had
no favourites, and sign-out sat as a bare icon next to the content.

What people expect, from Netflix, Prime Video and live/IPTV players:
- A home with "Seguir viendo" high up, trends, new titles
  and genre rows. The full catalog sits one tap away.
- Live TV that puts favourites, recent channels and sports first, with
  quick zapping and no duplicate entries.

Tracked in issue #112.

## What changes
1. **Copies:** copies of one title in different qualities share a card. The
   card shows a clean title and a quality badge. The detail page offers a
   quality picker (films) or a version picker (series).
2. **Home:** with no filter, Películas and Series show rows, with no
   featured banner on top:
   - *Seguir viendo*, *Tendencias*, *Recién añadidas* and one row per
     category, each row with *Ver todo*.

   A category, a search or *Ver todo* opens the grid; the cross on the
   category button returns to the home. *Tendencias* cards are numbered.
3. **Detail:** the synopsis is clamped to three lines with *Más*, and the
   cast to two lines.
4. **Live TV:**
   - a star on each channel;
   - *Favoritos* and *Vistos hace poco* rows, kept on the device and wiped on
     sign-out;
   - sports categories first;
   - pinned search and category button;
   - a grid title;
   - one card per channel. A tap plays the best copy; a long press or right
     click lists the other qualities.
5. **Category filter:** a *Categorías* button beside the search replaces the
   chips. It opens a panel with every category and a search box, and shows
   the chosen one with a cross that clears it. Labels drop the first word
   most categories share ("Cine", "Series").
6. **Look:** navy, Prime-like palette with a soft blue glow at the top, a
   frosted pinned header, blue glow on hovered cards, and a floating glass
   phone bar where a pill slides to the chosen tab (no motion when the
   system asks for reduced motion).
7. **Shell:** on phones, sign-out moves into an account menu (still
   confirmed). *Seguir viendo* cards show a play mark.

## Out of scope
- EPG ("now / next"): the Xtream client does not fetch it yet.
- Channel switching inside the player.
- Catch-up.
- Custom channel groups and hiding categories.
