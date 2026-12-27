# Echar una mano

Gracias por estar aquí 🐻 Hay tres formas, de menos a más:

1. **Cuéntame algo.** Un fallo, una idea o qué te ha parecido: [el buzón](../../issues/new/choose). Desde la app, en Ayuda → «Mandar una idea o un fallo…», se rellena casi solo.
2. **Mejora un texto o traduce.** Los textos están en el código, en español llano. Los de la edición inglesa, en [`idiomas/en`](idiomas/en/LEEME.md), cada uno debajo del suyo; otro idioma es otra carpeta como esa.
3. **Cambia el código.** Para algo grande, abre antes una idea y lo hablamos.

## Empezar

```bash
app/construir.sh --rapido           # la app, sin instalarla, con sus pruebas (medio minuto)
python3 pruebas/todo.py rapidas     # el panel, el bot y el instalador (unos segundos)
python3 pruebas/todo.py             # todo, también las que abren la app y pulsan cada botón (un par de minutos)
python3 pruebas/demo.py --ensayar   # el instalador entero, como en un Mac nuevo: contestas tú y no toca nada del tuyo
```

Las pruebas usan a Ada, una persona inventada (`pruebas/ursaos.json`): no leen tus carpetas ni tu calendario, ni llaman a Claude.

Para probar con un panel aparte del tuyo:

```bash
URSA_CONFIG=pruebas/ursaos.json URSA_ESTADO=/tmp/ursa-prueba URSA_CLAUDE=/usr/bin/false URSA_NO_LANZAR=1 URSA_PUERTO=8766 python3 panel/servidor.py
```

## Dónde está cada cosa

| Carpeta | Qué hay |
|---|---|
| `panel/` | Python sin dependencias. `config.py` son los ajustes y `nucleo.py`, lo que usa todo. Cada tema, en su módulo: `agenda.py`, `estudios.py`, `vida.py`, `momento.py` (qué toca y en qué orden)… `datos.py` los junta, `rutas.py` dice qué se puede pedir y `servidor.py` lo sirve |
| `app/` | La app, en SwiftUI, compilada con `swiftc`: sin proyecto de Xcode. En `fuentes/`: `nucleo/` (los datos), `piezas/`, `paginas/`, `mundos/` (cómo se ve) y `edificio/` (la oficina). Su mapa, en `app/README.md` |
| `automaticas/` | El motor que lo enciende todo (`motor.py`), el chat y el bot (`bot.py`, `conversacion.py`, `respuestas.py`), lo que hace a su hora, y los cambios del calendario (`cambios.py`) |
| `ursa` | La orden de la terminal (`panel/orden.py`) |
| `instalar/` | El instalador: `mirar.py` solo lee, `poner.py` solo crea y `ampliar.py` añade algo después. En `perfiles/`, para quién es, con sus skills |
| `idiomas/` | La edición en inglés, que sale de este código: `traducir.py` y sus textos |
| `pruebas/` | Todo lo anterior, con datos de mentira |

## Lo que no se negocia

- **Nada cambia sin un «Sí».** Lo que escriba en el calendario o en un fichero de la persona lo enseña antes.
- **El instalador no toca lo que ya existe.** Hay pruebas de eso: no las ablandes.
- **Lo privado, fuera.** Una carpeta privada no se abre, ni para contar cuántos ficheros tiene.
- **Mirar no gasta.** Si algo necesita a Claude, que sea porque la persona lo ha pedido.
- **Sin dependencias** en Python: tiene que correr con el que trae el Mac (3.9).
- Mensajes cortos, en llano y sin reñir.

**¿Qué toco para…?** Un mundo, una tarjeta, un perfil, una orden del chat, una habitación: está todo en [Quiero cambiar…](docs/CAMBIAR-COSAS.md), con el fichero y la prueba de cada cosa.

El código de la app lleva un formato fijo: `$(xcrun --find swift-format) format -i -r -p --configuration app/.swift-format app/fuentes` (hace falta Xcode; si no lo tienes, lo paso yo).

Nombres en minúsculas, sin tildes ni espacios. Si arreglas un fallo, añade la prueba que lo habría visto.
