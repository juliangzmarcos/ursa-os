# UrsaOS on Telegram

It’s optional. It gives you the chat with your organizer and the morning summary on your phone. The Mac has to be on: it’s the one that answers.

1. On Telegram, talk to **@BotFather**, type `/newbot` and give it whatever name you like. It’ll give you a long key.
2. Save it in the Keychain. Paste this into Terminal; it’ll ask you for the key without showing it:

   ```bash
   security add-generic-password -a "$USER" -s ursaos-telegram -w
   ```

3. Open your bot on Telegram and type `/start`.
4. Register your chat. From then on it only answers you:

   ```bash
   python3 automaticas/telegram.py chat
   ```

5. Get it going:

   ```bash
   python3 instalar/instalar.py --telegram
   ```

The bot and the morning summary are switched on and off in the app, in Settings → “What it does on its own”.

Type `help` and it’ll tell you everything it can do. For example, `/reschedule` finds a slot for the study sessions that didn’t get done. **Don’t give the key to anyone**, not even to your AI in the chat: whoever has it can read what you write to the bot. If it gets out, `/revoke` in BotFather changes it.

## Voice messages

They’re turned into text on your Mac, offline, with [mlx-whisper](https://pypi.org/project/mlx-whisper/). Install it in a separate Python environment and put the path of that Python in `transcriptor`, in [`ursaos.json`](SETTINGS.md).

## Getting the summary with the lid closed

A sleeping Mac doesn’t send anything: the summary reaches you when you open it. If you leave it plugged in, macOS can wake up by itself at the right time, but you have to allow it by hand for that to be scheduled. For now UrsaOS doesn’t do it for you.
