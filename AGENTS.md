# UrsaOS — for whoever works on this code with an AI

First read `CONTRIBUTING.md` (what’s in each folder and what isn’t up for discussion) and `docs/HOW-IT-WORKS.md`.

- **Do you want to install it?** Not here: `INSTALL-WITH-AI.md`.
- **This branch is generated** from the Spanish original, on `main`. A change for everyone goes there; here, only what someone wants in their own copy.
- Python 3.9, no dependencies. Swift with `swiftc`, no Xcode project and no macros that only come with Xcode (`@Entry`, `#Preview`).
- Which file does what? `docs/CHANGING-THINGS.md`.
- Checks: `app/construir.sh --rapido` and `python3 pruebas/demo.py --clicks`. Always with Ada’s data; never with the calendar, the folders or the Claude account of whoever is asking you.
- To try out a change, a separate panel: `URSA_CONFIG`, `URSA_ESTADO` and another port. Don’t restart the one that’s running.
- The texts a person sees: in English, short and plain. No file names and no technical errors.
- `ursaos.json`, `estado/` and `panel/cache/` belong to the person: don’t upload them or show them.
