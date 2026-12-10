# Artwork and data

- Map card photos are the in-game screenshots on the [EA Apex Legends map hub](https://www.ea.com/games/apex-legends/apex-legends/maps-hub), served by EA’s drop-assets CDN. Six confirmed Battle Royale maps are in `catalog.json`. The app downloads and caches them; this repository does not redistribute the photos.
- Rank badges come from the Apex Legends Status [ranked distribution](https://apexlegendsstatus.com/game-stats/ranked-distribution) page or the provider’s exact division PNGs. The app can use the player response’s own `rankImg` on approved hosts. No badge illustration is generated.
- Player data, map rotation and Predator cutoff: [Apex Legends Status API](https://apexlegendsapi.com/documentation). Split dates use `global.rank.rankedSeasonMeta` when the current request falls inside that explicit period. No calendar estimate is shown as a confirmed date.
- Rank thresholds are scoped to season 31 where known. Source: [EA Ranked overview](https://help.ea.com/en/articles/apex-legends/ranked/) and [season 31 game-file table](https://metabot.gg/en/apex-legends/ranked).
- Apex Legends and its game artwork belong to the respective rights holders. Wingman is an unofficial fan tracker.
