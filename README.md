<img src="docs/icon.png" alt="Rook, a navy bird wearing a castle crown" width="96">

# Rook

Chess puzzles for iPhone and iPad that work anywhere, even in airplane mode.

Rook has 30,000 puzzles and Stockfish built in. There are no ads and no accounts, and your progress stays on your device. See more at [rook.goodbran.com](https://rook.goodbran.com/).

<p>
<img src="docs/play.webp" alt="A puzzle on a streak of seven, with flames along the top of the board" width="24%">
<img src="docs/streak.webp" alt="The streak badges, four of them earned" width="24%">
<img src="docs/analysis.webp" alt="Stockfish pointing out the best move" width="24%">
<img src="docs/stats.webp" alt="The puzzle rating and strengths by tactic" width="24%">
</p>

- **Solve in a row** and the board catches fire. It burns higher the longer your streak lasts.
- **Try any move.** Stockfish answers it, grades it and shows what was better.
- **See your rating,** which tactics you're good at and which need practice.

Rook isn't on the App Store yet. It's in internal testing.

## Run it

You need Xcode 27.1 or later, Node.js 22.12 or later, and an iPhone, iPad or simulator with iOS 16.4 or later.

```sh
npm ci
open ios/Rook.xcodeproj
```

Select a simulator and press Run. For a real device, first set your own team and bundle identifier under **Signing & Capabilities**.

## Test it

`npm test` checks the types, replays all 30,000 solutions and tests the scoring and saved progress. **⌘U** in Xcode runs the app's own tests.

## What's where

| Folder | Contents |
|--------|----------|
| `ios/` | The SwiftUI app. [How it works](ios/README.md) |
| `core/` | Chess rules, puzzle selection, scoring and move grades, in TypeScript |
| `tests/` | Tests for `core/` and the stats |
| `scripts/` | Puzzle and sound generators |
| `site/` | The landing page |

Puzzles come from Lichess and the engine is Stockfish. See the [credits](CREDITS.md) for authors and licenses.

## License

Rook is free software under the [GNU General Public License, version 3](LICENSE), the license of the Stockfish engine it includes.
