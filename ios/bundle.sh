#!/bin/sh
# Build directly into the app. No Vite server or network access at runtime.
set -eu
cd "$SRCROOT/.."
out="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
esbuild=node_modules/.bin/esbuild
if [ ! -x "$esbuild" ]; then
  echo 'error: Run npm ci in the Rook repository before building the iPhone app.'
  exit 1
fi
"$esbuild" ios/Shared/game.ts --bundle --target=safari16.4 --global-name=GameCore --outfile="$out/game.js"
"$esbuild" ios/Shared/engine.ts --bundle --target=safari16.4 --global-name=Analysis --outfile="$DERIVED_FILE_DIR/analysis.js"

# Embed the worker and its WASM so WebKit only needs this one local file.
stockfish=node_modules/stockfish/bin/stockfish-19-lite-single
test -s "$stockfish.js" && test -s "$stockfish.wasm" || {
  echo 'error: Missing Stockfish worker or WASM. Run npm ci in the Rook repository.'
  exit 1
}
{
  echo '<!doctype html><meta charset="utf-8"><script>'
  cat "$DERIVED_FILE_DIR/analysis.js"
  printf '\nAnalysis.initialize("'
  base64 -i "$stockfish.js" | tr -d '\n'
  printf '","'
  base64 -i "$stockfish.wasm" | tr -d '\n'
  printf '");\n</script>\n'
} > "$out/engine.html"
{
  printf 'Rook for iPhone and iPad\n\nCopyright © 2026 Bran Liang. Rook is free software under the GNU General Public License, version 3, included below.\nIt comes with no warranty. Source code: https://github.com/GoodBran/rook\n\n'
  sed -n -e '/^- Puzzles from /p' -e '/^- \[Chess piece SVGs /p' -e '/^- \[Stockfish.js\]/p' -e '/^- \[Chess pieces.wav /p' CREDITS.md
  printf '\nChess pieces rendered as PNGs for iPhone.\n'
  printf '\nChess rules by Jeff Hlywa and chess.js contributors (BSD-2-Clause).\n'
  for license in ios/Artwork/Board/LICENSE node_modules/chess.js/LICENSE LICENSE; do
    printf '\n\n%s\n\n' "${license#node_modules/}"
    cat "$license"
  done
} > "$out/licenses.txt"
