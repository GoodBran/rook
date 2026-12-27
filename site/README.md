# Rook website

The landing page at [rook.goodbran.com](https://rook.goodbran.com/), with its support and privacy pages. It’s a static site with no dependencies.

```sh
node site/build.mjs
cd site
cf deploy dist --dry-run
cf deploy dist
```

`build.mjs` writes `dist/` from `src/` and `public/`, and copies only the files it lists. `cloudflare.config.ts` names the `rook-site` Worker and its domain. Nothing deploys by itself, so pushing or renaming the repository leaves the site alone. Cloudflare handles `knightfall.goodbran.com` with a proxied DNS record and a Single Redirect.

When Rook reaches the App Store, replace the private testing lines in `src/index.html`, `src/closing.html` and `src/support.html`, and make the store link the first button.

## Film

The film is code. `film/film.html` draws each frame from the time alone, and `film/music.py` composes the soundtrack around the app’s piece sounds. `node site/film/render.mjs` writes `public/film/rook.mp4`, its poster and the share image. `--at 4,12.5` renders single frames to `.work/film/`, and `--stills` only the poster and share image. It needs Chrome, ffmpeg, cwebp, and Python with numpy.

## App captures

`python3 site/art.py` turns captures into the web images and fire loops. Captures stay in `site/.work/`, outside git. Make them on an iPhone 17 simulator with a Debug build, which can start at any streak in separate save data with `-uitest -fresh -streak 24`.

- `play`, `stats`, `analysis` and `streaks`, each as `.png` and `-dark.png`, at 1206 by 2622 pixels.
- `clips/fire1.mov`, `fire10`, `fire25` and `fire50`: at least 3.5 seconds of the unsolved first puzzle in dark mode.
- `frames/fire1` to `frames/fire50`: 34 JPEGs each at 60 frames a second, cropped to 1206 by 800 from 470 pixels down.
- `frames/light` and `frames/phoenix`: the first puzzle’s mate at a streak of 4 and of 49, as 132 and 149 JPEGs, 804 pixels wide.

The puzzle on the page is the app’s first one. The pieces are by Cburnett and the film’s piece sounds by simone_ds. [Credits](../CREDITS.md) lists both.
