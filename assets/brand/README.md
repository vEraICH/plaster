# The plaster logo

A plaster on a round badge of wet red that drips at the rim. The hole in the plaster's pad is a blood drop, and the red shows through it. plaster is what a band-aid is called in Thai, and the project is written in Blood.

The red and the hand-inked edge follow the Blood project's own logo.

Everything here is made by one script from one drawing. Change `brand.py`, run it, and commit the script and the files together:

```sh
python3 assets/brand/brand.py
```

It needs `rsvg-convert` for the pictures, and the Inter font for the words on the share card.

## The files

| File | Use it for |
|---|---|
| `mark.svg` | The logo, with nothing behind it. It works on a light and on a dark ground |
| `mark-small.svg` | The logo at 16 to 32 pixels. Two fat drips, no dots on the plaster and a bigger drop, so it survives a browser tab |
| `tile.svg` | The logo on a near-black tile with round corners: an app icon |
| `avatar.svg` | A near-black square to the edge, with the logo drawn smaller, for places that crop to a circle |
| `social-preview.svg` | The source of the share card |
| `png/mark-512.png` | The logo as a picture |
| `png/tile-512.png`, `png/tile-180.png` | The tile as a picture. 180 is the size a phone's home screen asks for |
| `png/avatar-512.png` | The avatar, for a profile or an organisation |
| `png/favicon-32.png`, `png/favicon-16.png` | The small logo, for a browser tab |
| `png/social-preview.png` | 1280 by 640, the picture shown when a link to the repository is shared |

## Colours

| | Value |
|---|---|
| Red | `#dc1f3a`, the Blood project's red |
| Cream, the plaster | `#f7ecdd` |
| Near-black, the tile and the avatar | `#0e0e0e` |

## Using it

- Below 32 pixels, use `mark-small.svg` or the favicon pictures.
- Do not recolour it, stretch it, or put anything over it.
- Leave clear space around it. The drips need room below.
- The name beside it is set as text, `plaster`, always lowercase, in a bold sans-serif. There is no drawn wordmark.

## What was looked at

On 1 January 2027 the logo was rendered in five places and looked at by the owner: a browser tab at 16 pixels on light and dark, small sizes side by side, the top of the README on light and dark, an avatar cropped to a circle with a phone's home-screen icon, and a share card.

Not looked at: a real browser, GitHub's phone app, and print.

The share card says "Design stage". Change that line in `brand.py` when it stops being true.

## Setting the share card and the avatar on GitHub

These are repository and profile settings, so only the owner can do them:

- **Share card:** repository Settings, General, Social preview, upload `png/social-preview.png`.
- **Avatar:** only if plaster gets an organisation of its own. Upload `png/avatar-512.png` there.

The logo comes under the same licence as the rest of the repository.
