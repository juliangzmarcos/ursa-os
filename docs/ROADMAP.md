# Roadmap

No dates: it’s a personal project. Whatever gets asked for most in [the suggestion box](../../../issues/new/choose) goes first.

## Now
- Making it install well on Macs that aren’t mine.
- Polishing the office and the chat.
- **Versions for different people.** Today there are two profiles, studying and coding. A profile is [a folder](CHANGING-THINGS.md#a-profile-or-a-skill) with its areas, its skills and its first steps: preparing for a public exam, teaching, running a business… If you make yours, [send it in](../CONTRIBUTING.md).

## Later

### The iPhone app, to download
The iPhone app already works and talks to your Mac from anywhere, with no VPN and no servers: they leave each other [encrypted envelopes](PRIVACY.md#the-iphone) in your iCloud Drive. Today you have to build it with Xcode and your Apple account (`app/iphone/install.command`), and with a free account it has to be renewed every 7 days.

What’s missing is being able to **download** it. Two ways:

| | With your Mac (what there is now) | UrsaOS accounts |
|---|---|---|
| How | Through your iCloud | A server keeps the bare minimum and acts as the postman |
| For | Nothing of yours goes through anyone else. Nothing to maintain | Download and sign in. Works with the Mac switched off |
| Against | To move or ask something, the Mac has to be on | Other people’s data has to be kept properly: backups, laws, money |

If there are ever accounts, they’ll be **optional** and use the same envelopes: the server would store them without being able to open them. Either way, publishing it needs Apple’s developer account ($99 a year).

### Windows and Linux
What already works as it is is the engine: `config.py`, working out the day, the plans, the news and the questions are Python with no dependencies. What’s tied to the Mac, and what to change it for:

| Piece | Today | On Windows |
|---|---|---|
| Calendar and reminders | EventKit, with `osascript` | A standard calendar (CalDAV or `.ics`), which also covers Google and Outlook |
| Starting by itself | The app, when you log in (`automaticas/motor.py` does the rest) | Task Scheduler; the engine is Python and almost all of it can be used |
| Keeping keys | Keychain | Credential Manager |
| The app | SwiftUI | To be done. The panel already answers everything the Mac one asks for (`panel/rutas.py`): it would need another face |
| Alerts | The app | Windows’ own |

The first step, useful on the Mac too, is making the calendar a piece you can swap: whoever writes a new one shouldn’t have to touch anything else.

### Other things
- More languages. Spanish and English are here; another one is [a catalogue of texts](https://github.com/juliangzmarcos/ursa-os/tree/main/idiomas).
- Letting the chat use an AI other than Claude.

## What it won’t do
- Read your emails or messages for you without you asking.
- Streaks, points or tallies of what you didn’t do.
- Advertising, or hidden usage statistics.
