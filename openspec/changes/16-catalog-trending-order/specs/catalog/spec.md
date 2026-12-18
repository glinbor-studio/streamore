# Catalog default order

Scenario: new and well rated first
- Given two movies added the same day
- When the user opens Películas
- Then the one with the higher rating appears first

Scenario: recency matters
- Given a movie added this week and one added last year with the same rating
- When the user opens Películas
- Then the one added this week appears first

Scenario: re-uploaded classic
- Given a 1999 film added yesterday and a 2026 film added three weeks ago
- When the user opens Películas
- Then the 2026 film appears first

Scenario: categories keep the order
- Given the sorted list
- When the user selects a category or searches
- Then the results keep the trend order

Scenario: new episode
- Given a series that started in 2018 and got a new episode yesterday
- When the user opens Series
- Then it appears near the top
