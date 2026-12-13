# Dawnwatch 0.18.4

## Fixes (found by guildmates, thank you)
- **The map pin stayed after a rally ended.** Show on Map (and the yellow map-pin link in a call's chat line) also set the game's own waypoint, the small pin on your map and minimap with the marker on screen, and nothing took it away. Now it goes the moment the call is secured or runs out, and at login if a call ended while you were away. A waypoint you set anywhere else is left alone. The same now goes for a camp that is packed up.
- **A profession you dropped stayed on your list** (and on your guildmates' Crafters page). Dawnwatch now notices from the game's skill lines that you no longer have it, checks once more half a minute later, then takes it off your list, and your guildmates' lists follow. You can also do it yourself: right-click the profession under Your Professions on Crafters, I No Longer Have It, or type `/dw forget Tailoring`. Opening that profession's book again reads it back.
