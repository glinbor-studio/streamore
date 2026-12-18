# 19 · App redesign: streaming-style home, live TV and copies

## Why
Películas and Series opened on one endless grid, the same title showed up
once per quality (4K, HD...), live TV listed every copy of a channel and had
no favourites, and sign-out sat as a bare icon next to the content.

What people expect, from Netflix, Prime Video and live/IPTV players:
- A home with a featured title, "Seguir viendo" high up, trends, new titles
  and genre rows. The full catalog sits one tap away.
- Live TV that puts favourites, recent channels and sports first, with
  quick zapping and no duplicate entries.

Tracked in issue #112.

## What changes
1. **Copies:** copies of one title in different qualities share a card. The
   card shows a clean title and a quality badge. The detail page offers a
   quality picker (films) or a version picker (series).
2. **Home:** with no filter, Películas and Series show:
   - a featured title (top TMDB trend, else the newest) with *Reproducir* and
     *Más información*;
   - *Seguir viendo*, *Tendencias*, *Recién añadidas* and one row per
     category, each row with *Ver todo*.

   A category, a search or *Ver todo* opens the grid; *Todos* returns to the
   home. Chips drop the first word most categories share ("Cine", "Series").
3. **Detail:** the synopsis is clamped to three lines with *Más*, and the
   cast to two lines.
4. **Live TV:**
   - a star on each channel;
   - *Favoritos* and *Vistos hace poco* rows, kept on the device and wiped on
     sign-out;
   - sports categories first;
   - pinned search and chips;
   - a grid title;
   - one card per channel. A tap plays the best copy; a long press or right
     click lists the other qualities.
5. **Shell:** on phones, sign-out moves into an account menu (still
   confirmed). *Seguir viendo* cards show a play mark.

## Out of scope
- EPG ("now / next"): the Xtream client does not fetch it yet.
- Channel switching inside the player.
- Catch-up.
- Custom channel groups and hiding categories.
