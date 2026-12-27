# Install UrsaOS with your AI

Open Claude Code or Codex on your Mac, copy everything inside the box and paste it.

````text
I want to install UrsaOS on this Mac (https://github.com/juliangzmarcos/ursa-os, branch "en"). Guide me yourself, in English, with short messages and one question at a time.

RULES
- Don’t change, move or delete any file of mine. The installer only creates what’s missing; if something doesn’t add up, stop and tell me.
- Don’t open my files to decide: the names of the folders are enough.
- Never ask me for passwords or keys in the chat.
- Don’t write anything until I’ve seen the list in step 5 and said yes.
- Steps 2, 5 and 6 are ready-made commands: use them exactly as they are, don’t replace them with your own.

STEPS
1. If it isn’t there, download it to ~/ursa-os (never to Documents, Desktop, Downloads or iCloud):
   git clone --branch en https://github.com/juliangzmarcos/ursa-os.git ~/ursa-os
   Go into that folder and read README.md and docs/PRIVACY.md. Explain to me in four lines what it does and what leaves my Mac.
   Offer to show it to me first with made-up data (python3 pruebas/demo.py --view): it opens the app and waits for me to close it.
2. Check whether the Mac is ready:
   python3 instalar/instalar.py --look
   If something marked "hace_falta" (needed) is missing, tell me how to get it and wait.
3. Ask me, one at a time:
   a) my name and what I do (one line);
   b) what I want it for: STUDYING, CODING, both or neither. Each one brings its skills (instructions you’ll follow when they apply): tell me
      which ones, one line per skill, reading instalar/perfiles/student/perfil.json and instalar/perfiles/developer/perfil.json;
   c) whether I want to START A NEW FOLDER (for example ~/dev) or USE ONE I ALREADY HAVE, and which one;
   d) if I use one I already have: run  python3 instalar/instalar.py --look THE_FOLDER  and, from the NAMES that come out, suggest which folders deserve
      a room in the office. 12 at most. Don’t take one that only groups others, or tests, or copies;
      if I start from scratch, suggest 4 to 6 areas based on what I’ve told you. If I study there has to be one for my studies, and if I code, one
      for my projects (with "sala": "taller");
   e) which ones are private (UrsaOS never looks at them) and which are discreet (health, family: you can see they exist, not what’s in them);
   f) if I study: in which folder. My subjects, if I know them by heart; if not, you’ll set them up later from a photo of my timetable;
   g) my city, for the weather, and two or three topics for the news. All of this is optional;
   h) how I want it to look: Forest, Paper, City, Newspaper, Console or Departures. Show me the pictures in app/muestras/.
4. Write my answers in ~/ursa-answers.json in the shape of instalar/answers.example.json (its field names are in Spanish: leave them as they are).
   "perfiles" is a list with "student", "developer", both or neither. Each "carpeta" (folder) starts from the root. "sala" (room) is one of: biblioteca (library), gimnasio (gym), enfermeria (infirmary),
   banco (bank), despacho (study), garaje (garage), salon (living room), taller (workshop), oficina (office). "privacidad" is normal, discreta (discreet) or privada (private).
   "palabras" are the word stems, in lower case, I’d use to talk about it.
5. Show me what it’s going to do, in a short table that separates what’s new from what I already have:
   python3 instalar/instalar.py --plan ~/ursa-answers.json
   Ask me whether to go ahead. If I want to change something, go back to step 4.
6. Once I say yes:
   python3 instalar/instalar.py --do ~/ursa-answers.json
   It takes a few minutes, because the app is built here. macOS will ask me for access to the Calendar in the name of “python3”, which is what UrsaOS reads it with: warn me first.
7. Check that it works:
   python3 instalar/instalar.py --check
   If there’s a ⚠️, fix it, or tell me how to. Then delete ~/ursa-answers.json, which is mine.
8. Offer me the first step of each profile I’ve chosen ("empezar", in its perfil.json) and do it with me if I want to.
   Finish with three sentences: how to open the app, how to talk to my organizer and how to remove everything (python3 instalar/instalar.py --uninstall).
   If I want Telegram, follow docs/telegram.md with me.
````

Did something go wrong? [Tell me](../../issues/new/choose) and paste what `python3 instalar/instalar.py --check` says. It has none of your data beyond the names of your folders: look at it before sending it.
