# Catalog

## Requirement: M3U live catalog

With an M3U session, Live SHALL show channels grouped by
`group-title` with `tvg-logo` artwork, search, favourites, recents,
copies/qualities, zapping, the channel panel and hidden categories,
as with Xtream. The guide SHALL load from `url-tvg`/`x-tvg-url` in
the playlist header or from the manual EPG URL, which wins; a broken
guide SHALL NOT block channels.

### Scenario: guide declared in the header

- **WHEN** the playlist header declares `url-tvg` and a channel
  `tvg-id` matches the XMLTV guide
- **THEN** Live cards and the player show the current programme

## Requirement: M3U movies and series by strong signals

Entries SHALL be classified as movie or episode only by strong
signals: an explicit `type`/`tvg-type` of `movie`/`series`, a
playback URL containing `/movie/` or `/series/`, or an episode
pattern `SxxExx` / `tvg-season` / `tvg-episode`. Movies SHALL appear
in Movies with `group-title` categories, `tvg-logo` posters, search,
favourites and progress. Episodes SHALL be grouped into series by
`tvg-serie`/`serie-title` or cleaned title, with seasons. The group
name alone SHALL NOT classify an entry, and unclassified entries
SHALL stay in Live, visible and playable; no entry SHALL disappear
because of classification.

### Scenario: live cinema group stays live

- **WHEN** a live group is named «Cine» but its entries carry no
  strong movie signal
- **THEN** those channels stay in Live under «Cine»

### Scenario: episodes group into a series

- **WHEN** entries are named «Some Show S01E01», «Some Show S01E02»
- **THEN** Series shows one show with season 1 and both episodes

## Requirement: stable ids across refreshes

M3U entry ids SHALL be stable when the playlist order changes, so
favourites, recents, My list and progress survive a refresh.
Duplicates SHALL resolve deterministically.

## Requirement: empty M3U sections explain themselves

With an M3U session, an empty Movies section SHALL show «Tu lista
no incluye películas.» and an empty Series section «Tu lista no
incluye series.», keeping both tabs visible. Other sessions SHALL
keep «No hay películas disponibles.» / «No hay series
disponibles.». Load errors SHALL keep their current messages.

### Scenario: live-only playlist

- **WHEN** the playlist carries no movie or episode entries
- **THEN** Movies and Series stay in the navigation and each
  explains that the playlist does not include that content
