# Screenshot set

`make_screenshots.sh` builds a Debug copy of Statement and captures its window in four states, light and
dark, at 2x, with the window's own shadow and a transparent background. It then puts each window on a
backdrop of 2880x1800.

| State | File | Shows |
| --- | --- | --- |
| `empty` | `01-empty.png` | No photo yet |
| `stacked` | `02-stacked.png` | Before and after in one picture, Kodak filter |
| `side-by-side` | `03-side-by-side.png` | Before and after next to each other, Summer filter |
| `filter` | `04-filter.png` | The Infrared filter |

## Quick start

```bash
Scripts/screenshots/make_screenshots.sh

# One state while iterating
Scripts/screenshots/make_screenshots.sh --state filter --skip-frames

# Reuse the last build
Scripts/screenshots/make_screenshots.sh --no-build
```

A run takes about a minute after the build.

## Elements

`make_elements.sh` exports single parts of the app on a transparent background: the picture in several
filters, a fan and a stack of them, both ways to compare, the filter tiles, the histograms, the photo
details and the compare handle.

```bash
Scripts/screenshots/make_elements.sh
Scripts/screenshots/make_elements.sh --no-build
```

`Statement/Debug/ScreenshotElements.swift` lists the elements and the app draws them with its own
views. To add one, add a line to `elements`. PNGs are trimmed to the object and its shadow. Files that
look the same in light and dark are in `Screenshots/elements/`, the others in `light/` and `dark/`.

## Options

These are for `make_screenshots.sh`; `make_elements.sh` only has `--no-build` and `--help`.

```
--state NAME     Limit to one state; repeatable.
--skip-frames    Skip the versions composed on a backdrop.
--no-build       Reuse the app in SCREENSHOT_DERIVED.
-h, --help       Show the options.
```

| Variable | Default | Purpose |
| --- | --- | --- |
| `SCREENSHOT_OUT` | `./Screenshots` | Output root |
| `SCREENSHOT_DERIVED` | `$TMPDIR/statement-screenshots` | DerivedData and logs |

## Prerequisites

- Xcode and a Retina display.
- Python 3 with Pillow: `python3 -m pip install --user Pillow`.
- Screen Recording permission for your terminal, in System Settings > Privacy & Security.

You can keep using the Mac during a run. The app opens in the background and does not take the keyboard.
The script captures only the app's own window.

## How the states are made

The app reads `STATEMENT_SCREENSHOT_STATE` at launch, and the path of the picture from
`STATEMENT_SCREENSHOT_PHOTO`. `Statement/Debug/ScreenshotState.swift` holds the filter, sliders and view for
each state. All of it is inside `#if DEBUG`, so a Release build ignores the variables. The last opened photo
of an installed copy is neither read nor written: the script builds with the bundle id
`com.stefkors.Statement.screenshots` and the app keeps the picture in a temporary folder.

To add a state, add a case to `ScreenshotState` and a line to `STATES` in the script.

## The picture

`photo.jpg` is drawn by `make_photo.py` in this folder. It shows no real place, belongs to this project. Its
camera details are invented, and it has no location. The clouds come out a little
different each time you draw it, so redraw it only when you want a new picture.

## Output

```
Screenshots/
  app-icon-1024.png
  mac/{light,dark}/01-empty.png ...
  composed/mac/{light,dark}/01-empty.jpg ...
  elements/photos-fan.png, elements/{light,dark}/filter-tiles.png ...
```

The script stops with an error if the build fails, the app does not show its window, or a capture is one
flat colour.
