# Art scripts

Everything the game shows and plays is made by these scripts, so it can be changed and rebuilt.
They need `pip install numpy pillow` (not in `requirements-dev.txt`: CI doesn't run them).

| Script | Makes |
|---|---|
| `make_dice.py` | dice textures, `assets/textures/dice/` |
| `make_boards.py` | wood, `assets/textures/boards/` |
| `make_cup.py` | leather of the dice cup, `assets/textures/cup/` |
| `make_tables.py` | backgrounds, `assets/textures/tables/` |
| `make_thumbs.py` | pictures for the collection, `assets/textures/thumbs/` (run after the others) |
| `make_sounds.py` | the sets of sound effects, `assets/audio/sfx/<set>/` |
| `make_music.py` | the music themes, `assets/audio/music/` (needs `ffmpeg`) |

`noise.py` holds what they share, `hippo.py` draws the hippos for dice, board and background. After a run: `godot --headless --import`.
