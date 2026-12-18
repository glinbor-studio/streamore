# Trending row

Scenario: trending titles in the catalog
- Given a TMDB token and a provider session
- When the user opens Películas
- Then a "Tendencias" row lists the catalog movies that are trending this week, in trending order

Scenario: copies appear once
- Given the catalog has "[4K] Dune: Parte Dos (2024)" and "Dune: Parte Dos (2024)"
- When "Dune: Parte dos" is trending
- Then the row shows only the first one

Scenario: no token or Demo Mode
- Given the build has no TMDB token, or the user is in Demo Mode
- When the user opens Películas or Series
- Then there is no "Tendencias" row

Scenario: TMDB unavailable
- Given TMDB fails or answers with an error
- When the user opens Películas
- Then there is no "Tendencias" row and the grid works as before

Scenario: searching
- Given the "Tendencias" row is visible
- When the user types a search or picks a category
- Then the row is hidden
