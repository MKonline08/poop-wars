# Biyo Wars

A water gun survival arena set in Somalia. "Biyo" means water. Solo, duo and trio against bots.

## Just play it (Windows)

Open **Releases** on this page and download one zip:

- `BiyoWars-Windows-x64.zip` for a normal PC (AMD or Intel)
- `BiyoWars-Windows-ARM64.zip` for an ARM laptop (Snapdragon)

Unzip it and double-click `BiyoWars.exe`. Windows may warn about an unknown app, because the game is not signed: choose **More info**, then **Run anyway**.

## Work on it

Install [Godot 4.8](https://godotengine.org/download) and open `game/project.godot`.

- `game/` the game
- `models/` model sources
- `tools/` scripts that make the models, textures and sounds, and run the tests
- `downloads/` the original character and animation packs, used by `tools/make_character.py`

The raw sound recordings are not in the repo, only the finished sounds.

## Credits

- Character base and animations: Quaternius, CC0.
- Sounds: CC0 recordings, listed in `game/sounds/SOURCES.md`.
- Engine: Godot, MIT.
