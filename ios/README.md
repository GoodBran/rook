# How Rook works

Notes for working on the app. See the [README](../README.md) for what it is and how to run it.

## Building

The **Rook** scheme builds the app, and **⌘U** runs the unit and interface tests, which use separate save data and preferences. Xcode runs [bundle.sh](bundle.sh) during each build. It bundles the TypeScript below and Stockfish into the app, so `npm ci` has to come first.

The app was first called Knightfall. Progress files keep the `knightfall.progress.1` label so older ones still load.

## Play and review

- Tap a piece and its destination or drag to move. **Next Puzzle** draws from the full collection. The chart button opens **Stats**, with your puzzle rating, your strengths by tactic, practice for the weakest one and the puzzles you missed.
- Tap the flame for your current streak, personal best and six badges. The ring around it fills as you approach the next badge. Solve on the first try without hints or analysis to extend a streak. Practice leaves your streak unchanged.
- **Analyze** opens the current line with Stockfish. Tap a move to inspect it, the grade to learn what it means, or the best line to explore a continuation. The analysis menu controls automatic replies and the best move arrow.
- The colors come from the app icon. Light mode is navy on gold and dark mode is gold on navy. The board sits in a plain rounded frame. Gold marks the last move and sky blue the selected piece. The classic pieces stay the same in both modes. To show file and rank labels, turn on **Settings → Board Coordinates**.
- The rook beside the status line blinks while you think, jumps when you find the move and shakes its head at a miss.
- At checkmate the king shakes and stays standing on a solid red square with a # badge. The **Checkmate** callout stays clear of the king.
- The first solve in a streak lights a small flame on the board's frame. Every solve after it makes the fire taller and wider until it covers the whole top edge at 5, and it keeps climbing from there. Streaks of 5, 10 and 25 also add sparks, sound and haptic beats. When the streak ends, the fire gutters down to one ember and leaves smoke. The frame stays cold in practice and analysis. Debug builds can start at any streak with the launch arguments `-uitest -fresh -streak 24`, which use separate save data.
- Stockfish grades the puzzle line while you think, so the badge stamps down as your piece lands. Each grade lands in its own way. **Brilliant** spins up, slams down and sends light across the board, while a **Blunder** hits hard and rattles. Tap a grade under **Move Grades** to see it land. When your opponent replies, the badge flies to the tray under the status line. The effects follow the system Reduce Motion setting.

## Every screen

- [Stage.swift](Rook/Stage.swift) places the header, board and controls from the size of the window alone, never the kind of device. It stacks them or puts the controls beside the board, whichever gives the larger board. That covers iPhone and iPad both ways round, iPad windows of any size and iPhone Duo closed or open.
- When iPhone Duo is partly folded, the board takes one half and the controls the other, so nothing crosses the fold. This uses the reserved regions from iOS 27.1.
- The app keeps to one window on iPad, because two would overwrite each other's progress.

## Stats

- Your rating starts at 1500. Each finished puzzle counts as an Elo game against its Lichess rating. The largest change shrinks from 80 points to 16 over the first 64 puzzles. Only a clean first try wins. Mistakes, hints, analysis, revealed solutions and skips lose. Practice doesn't count.
- A tactic appears after eight puzzles. Its number compares the rating that best explains those results with your overall rating.
- Rook logs every result with its date and thinking time. The first launch after an update from an older version starts the log from the last 100 results, which have neither.
- Solve a missed puzzle without help to clear it from the list. Tactic practice picks unseen puzzles near your level, and those won't come up again as rated ones.

## Keep your progress

Progress saves on the device after each move. To transfer a game, open **Settings → Transfer Progress**, choose **Save progress file** and save it in Files. On the other device choose **Load progress file**, check the preview and select **Replace progress**. This transfers the active round, practice session, results and statistics. Files saved by the old web version, Knightfall, still load. Rook keeps their bookmarks in the file but doesn't show them. Rook resumes the current puzzle even if the file used a difficulty or tactic filter. Subsequent puzzles come from the full collection. Control preferences stay on each device.

## Project layout

- [Rook](Rook) contains the SwiftUI board, analysis controls, settings, progress storage, haptics and audio. Rebuild the rising cues for correct moves, rare grades, collected badges and streak fire in [Sounds](Rook/Sounds) with `python3 scripts/audio.py steps`.
- [Theme.swift](Rook/Theme.swift) holds the icon's colors and the buttons. [Heat.swift](Rook/Heat.swift) draws the board's frame and sets it on fire. [Rook.swift](Rook/Rook.swift) draws the bird, and [BadgeEffects.swift](Rook/BadgeEffects.swift) has the badge stamp, callout, flight and tray.
- [Shared/game.ts](Shared/game.ts) runs in JavaScriptCore. It connects the app to [core](../core), which has the chess rules, puzzle selection, scoring, move grades and progress validation. The board accepts the puzzle line and any legal checkmate.
- [Shared/stats.ts](Shared/stats.ts) works out the rating, the tactic families and the practice puzzles. [StatsView.swift](Rook/StatsView.swift) shows them.
- [Shared/engine.ts](Shared/engine.ts) runs the bundled WebAssembly worker in an offscreen WebKit document. The app uses local files for all play and analysis. See [credits](../CREDITS.md) and **Settings → How to play & credits** for license texts and source links.
- [Resources](Resources) has the 30,000 puzzles and the main sounds. [puzzles.py](../scripts/puzzles.py) picks the puzzles from the [Lichess CSV](https://database.lichess.org/#puzzles): `zstdcat lichess_db_puzzle.csv.zst | python3 scripts/puzzles.py`. [audio.py](../scripts/audio.py) renders the sounds with NumPy and ffmpeg.
- [project.yml](project.yml) is the XcodeGen source. After adding Swift files or changing target settings, run `cd ios && xcodegen generate` from the repository root. Commit the generated project with the spec.
- The Rook icon is a rook, the bird, wearing a castle crown. Its light and dark versions and the launch screen mark come from [Artwork](Artwork). The [classic chess pieces](Artwork/Board) are by Cburnett ([CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)). Run `sh ios/artwork.sh` with `rsvg-convert` installed to regenerate the asset catalog images. Controls, badges and move grades use SF Symbols.

To run the simulator checks from the repository root, substitute an available simulator if needed.

```sh
xcodebuild -project ios/Rook.xcodeproj -scheme Rook \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath ios/DerivedData -parallel-testing-enabled NO test
```
