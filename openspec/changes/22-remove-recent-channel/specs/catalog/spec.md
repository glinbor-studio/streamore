# Removing a recent channel

Scenario: remove a channel from «Vistos hace poco»
- Given the recent row shows a channel
- When the user taps the X on its card
- Then the channel leaves the row and the stored recent list, while
  favourites and the other recent channels stay as they were

Scenario: undo the removal
- Given a channel was just removed from «Vistos hace poco»
- When the user taps «Deshacer» on the notice
- Then the channel returns to its original position in the row

Scenario: the X only lives in the recent row
- Given the user looks at Favoritos or the full channel grid
- When the cards are shown
- Then they have no remove button
