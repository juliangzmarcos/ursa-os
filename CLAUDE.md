# UrsaOS — para quien trabaje en este código con una IA

Lee antes `CONTRIBUIR.md` (qué hay en cada carpeta y lo que no se negocia) y `docs/COMO-FUNCIONA.md`.

- **¿Lo quieres instalar?** No es esto: `INSTALAR-CON-IA.md`.
- Python 3.9, sin dependencias. Swift con `swiftc`, sin proyecto de Xcode y sin macros que solo traiga Xcode (`@Entry`, `#Preview`).
- ¿Qué fichero toca cada cosa? `docs/CAMBIAR-COSAS.md`. El mapa de la app, en `app/README.md`.
- Pruebas: `app/construir.sh --rapido` y `python3 pruebas/todo.py` (`rapidas` para las que no abren la app). Siempre con la configuración de Ada (`pruebas/ursaos.json`); nunca con el calendario, las carpetas o la cuenta de Claude de quien te lo pide.
- Para probar un cambio, un panel aparte: `URSA_CONFIG`, `URSA_ESTADO` y otro puerto. No reinicies el que esté en marcha.
- Los textos que ve la persona: en español, cortos y en llano. Sin nombres de ficheros ni errores técnicos.
- `ursaos.json`, `estado/` y `panel/cache/` son de la persona: ni los subas ni los enseñes.
