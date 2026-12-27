# UrsaOS en Telegram

Es opcional. Te da el chat con tu organizador y el resumen de la mañana en el móvil. El Mac tiene que estar encendido: es él quien contesta.

1. En Telegram, habla con **@BotFather**, escribe `/newbot` y ponle el nombre que quieras. Te dará una clave larga.
2. Guárdala en el Llavero. Pega esto en la Terminal; te la pedirá sin enseñarla:

   ```bash
   security add-generic-password -a "$USER" -s ursaos-telegram -w
   ```

3. Abre tu bot en Telegram y escribe `/start`.
4. Apunta tu chat. Desde entonces solo te contesta a ti:

   ```bash
   python3 automaticas/telegram.py chat
   ```

5. Ponlo en marcha:

   ```bash
   python3 instalar/instalar.py --telegram
   ```

El bot y el resumen de la mañana se encienden y se apagan en la app, en Ajustes → «Lo que hace por su cuenta».

Escribe `ayuda` y te dirá todo lo que sabe hacer. Por ejemplo, `/recolocar` busca sitio a los ratos de estudio que se quedaron sin hacer. **No le des la clave a nadie**, tampoco a tu IA por el chat: quien la tenga puede leer lo que le escribas al bot. Si se te escapa, `/revoke` en BotFather la cambia.

## Notas de voz

Se pasan a texto en tu Mac, sin internet, con [mlx-whisper](https://pypi.org/project/mlx-whisper/). Instálalo en un entorno de Python aparte y pon la ruta de ese Python en `transcriptor`, en [`ursaos.json`](AJUSTES.md).

## Que el resumen llegue con la tapa cerrada

El Mac dormido no manda nada: el resumen te llega al abrirlo. Si lo dejas enchufado, macOS puede despertarse solo a la hora, pero hay que darle permiso a mano para programarlo. De momento UrsaOS no lo hace por ti.
