# The NotchIsland website

Two pages, no build step: open them, edit them, put the folder on any host.

```
website/
├── index.html      ← the main page
├── features.html   ← every feature, with what it needs and where it stops
├── css/site.css    ← one style sheet for both
├── js/site.js      ← the page's own notch, the island in the pictures, the resize demo, filters, search
├── js/vendor/      ← GSAP 3.15.1 and ScrollTrigger, kept here so nothing loads from elsewhere
├── fonts/          ← Inter, for computers without San Francisco
└── media/
    ├── scenes/     ← the island in each state, and the desktops behind it
    ├── widgets/    ← each widget at each size
    ├── looks/      ← photographs from Settings (Support/SettingsPictures)
    └── og.jpg      ← the picture shown when the link is shared
```

## Look at it

```bash
python3 -m http.server 4173 --directory website
```

Then open http://localhost:4173.

## Put it online

It is on GitHub Pages at https://vdavid0814.github.io/notch-island-public/, from the `gh-pages` branch of
`notch-island-public`, which holds only this folder (without this file). To update it, copy the folder's
files over that branch and push. All paths are relative, so any static host works; after a move, change
`canonical`, `og:url` and `og:image` in both pages. On a phone the Download buttons share the page's
address instead.

## The pictures are the app's own

Nothing of the island is drawn by hand. The tests draw the app's real views without a screen, with
made-up content, so nothing of anyone's Mac is in them:

```bash
NI_SITE=/tmp/widgets NI_APPEARANCE=dark NI_GLASS_TINT=0 NI_DEMO_FANS=1 Scripts/test.sh --filter SitePictures
```

```bash
NI_SCENES=/tmp/scenes NI_APPEARANCE=dark NI_GLASS_TINT=0 Scripts/test.sh --filter SiteScenes
```

The second takes `NI_SCENE=home,search` for only those. They are drawn at four pixels to a point; the
wide ones here are scaled down to three (`sips --resampleWidth 1956`). Liquid Glass is only drawn on a
screen, so these are in the Black look. Of the desktops the pages use the ones without a menu bar
(`desk-light-0`, `desk-dark-0`). Usage by App comes out dimmer than the others (its card is 23 where
theirs is 29); the two pictures here were brightened by 1.26.

The looks are photographs of the running app (`Scripts/settings-pictures.sh`), 720 pixels wide, so the
page shows them no larger than 640 points. For larger ones, take them again with `STORED=1600`.

## What can be tried

Resize a widget, fill an island from the pictured widgets, drag a window or a file to the notch, ask the search field
(sums, times in cities, days until a date, a timer: `answer` in `js/site.js`, a small copy of what the app
does), change the look. On a phone the cards go sideways and a swipe turns the hero's pages. Without
scripts everything is still there to read.

## Keep it true

When a release changes something, these are the places that go out of date first:

- the version in both footers, the number of widgets (60; the wall pictures 58, Up Next and Lyrics have no picture yet) and the size of the download (about 20 MB)
- **Compare**: read from each app's own site on 24 December 2026. NotchNook's price there is a Christmas
  offer that ends on 31 December
- **Energy**: from `docs/ENERGY-LOG.md`, with the month, the version and the Mac they were measured on;
  the figure for music in Questions is from version 0.7.1
- **Privacy** and the permissions table
- "isn't notarized by Apple yet" under Install, once it is
