# Privacy and security

UrsaOS sees very personal things: your calendar, your tasks and who you talk to about what. This is what it does with them.

## What leaves your Mac, and where it goes

| When | Where to | What goes |
|---|---|---|
| You talk in the chat or open a session | **Anthropic**, with your Claude Code account | Your message, your day (events, tasks and deadlines) and the last things you said to each other. Never anything from private areas |
| You press “Reorder” in Today | Anthropic | Your calendar for today and tomorrow, today’s list, your exams and the minutes you’ve studied. Never anything from private areas |
| You press “Let Claude have a look” when installing | Anthropic | The names of your folders. Nothing that’s inside them |
| You’ve set up the bot | **Telegram** | What you write to it, what it answers and the morning summary |
| The weather shows up | Open-Meteo | The coordinates of the centre of your city, if you gave it |
| Every 4 hours | The news sites | Nothing of yours: their public front page is downloaded, and the choosing is done on your Mac |
| You link your iPhone | **Your iCloud Drive** | Your day and what you ask for from the phone, in encrypted envelopes that only your Mac and your iPhone can open |
| You send something to the suggestion box | GitHub, in your browser | What you write. You see it and can change it before sending it |

And that’s it. **There’s no UrsaOS server, no accounts and no usage statistics.** Its author doesn’t find out that you use it.

## The areas

- **Normal**: everything can be seen.
- **Discreet** (health, family): you can see that it exists and whether someone’s working there. No titles and no content.
- **Private** (a diary, your accounts): UrsaOS doesn’t open that folder. It doesn’t show up in the search, the chat or Telegram, and the Claude that runs
  the automatic tasks isn’t allowed to read it. Your diary has two exceptions. At the end of the day, the line you write in “Something good about today” is saved
  in it, and to do that it looks at that day’s file. And for the morning plan and summary it checks whether there’s a file for the day before, without opening it.

In `delicado` you can also list words you never want to see on Telegram, wherever they are.

## Showing your screen

**Private mode** (⇧⌘D, or in the View menu) leaves your studying and your projects in view and hides the rest: the personal things in your calendar and lists, your marks, and what you talk to Claude about. It works for the widgets and the search too. A notice at the top says it’s on.

“What you’ve done” isn’t sent anywhere: it gets copied, and you decide where to paste it. Nothing from discreet or private areas goes in.

## How it’s protected

- The panel only listens on `127.0.0.1` and checks the name it’s called by, so that a website open in your browser can’t use it.
- Its key, which changes every time it starts, is only given to programs run by your user. On a Mac with several people logged in, nobody else can ask for it.
- The buttons can only do what’s on a closed list. None of them runs whatever it’s sent.
- “What Claude knows about you” reads the memory Claude Code already keeps for each folder (`~/.claude/projects`) and its skills. It only shows it on your
  Mac, and it skips discreet and private areas.
- If Claude can’t answer, your Mac’s own AI does (Apple Intelligence). It runs inside the Mac: that question never leaves it.
- You’re the one who drops in the **class WhatsApp**, as a file. It’s read on your Mac, by its own AI, and forgotten: only the notices it found are kept (what, when and
  where) and up to what time it was read, so as not to repeat them. Not the messages, nor who wrote them.
- **Searching your notes** happens on your Mac. Its AI adds a few extra words; nothing leaves it until you press “Let Claude explain it to me”.
- **Your photos**, in Film: a smaller copy is kept, without the place, the date or the phone you took it with. It only leaves the Mac if you share it,
  or if you link your iPhone: then it gets the one you’re using, in its encrypted envelope.
- Voice Memos are only looked at if you press “Let it look” and allow it in macOS. Only the audio of the class you’re preparing is copied.
- The Claude in the chat **has no tools**: it can’t read files, browse or run anything. It proposes, and you decide.
- Headlines are text from outside, so they aren’t passed on to Claude: nobody can slip it an order inside a news story.
- To warn you before your session expires, it asks Claude Code for the date. Your email address, which comes in that same answer, is neither saved nor shown.
- The Telegram bot’s key lives in the macOS Keychain, not in a file. The bot only answers your chat.
- The app is built on your Mac from the code you’re looking at. No ready-made program is downloaded.

## The iPhone

Off until you switch it on in Settings → iPhone. Then the Mac and the phone leave each other envelopes in `iCloud Drive/UrsaOS`:

- They’re encrypted with **AES-256-GCM** and a key that’s created on your Mac and reaches the iPhone through a code on the screen. It doesn’t travel over the internet. Apple stores the envelopes and can’t open them; it can see that they exist, when they change and how big they are.
- Each request works only once and expires: after ten minutes, or seven days if it’s something that can wait until you open the Mac (what you note down, a ✓, the test or a photo).
- From the phone you can only ask for what’s on a closed list. Reading files on the Mac or searching inside them isn’t on it.
- Nothing from private areas or the diary goes out, not even encrypted.
- The key stays in a file only your Mac user can read, and in the iPhone’s keychain. Lost your phone? “Unlink” deletes the key and the envelopes: the phone keeps the last thing it saw, but it can’t ask for anything any more.

## What it doesn’t do

- Apart from the iPhone part, it doesn’t encrypt anything by itself: your files are just as they are on your Mac. Keep FileVault on.
- It doesn’t protect you from someone who can already get into your Mac session.

## Have you found a security problem?

Don’t post it in the public suggestion box: use **Security → Report a vulnerability** on GitHub.
