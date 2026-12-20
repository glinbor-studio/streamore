# Trending row loading

Scenario: trending loads alongside the catalog
- Given a TMDB token and a provider session
- When the user opens Películas
- Then the TMDB request starts without waiting for the catalog to load,
  and its pages are requested in parallel keeping the trending order

Scenario: no layout jump while loading
- Given the catalog has loaded and trending is still loading
- When the user looks at Películas
- Then a skeleton row reserves the trending row's height, and the real
  row fades in without moving the shelves below

Scenario: no token or Demo Mode
- Given the build has no TMDB token, or the user is in Demo Mode
- When the user opens Películas or Series
- Then there is no trending row and no skeleton either

Scenario: TMDB unavailable
- Given TMDB fails or answers with an error
- When the user opens Películas
- Then the row hides silently and the grid works as before
