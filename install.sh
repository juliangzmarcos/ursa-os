#!/bin/sh
# install.sh: UrsaOS on a Mac, with a single line in Terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/juliangzmarcos/ursa-os/en/install.sh | sh
#
# It does three things: it checks that Apple’s tools are there (and if not, opens their window and waits), downloads UrsaOS to ~/ursa-os and opens the
# installer in your browser. It doesn’t ask for a password or install anything else: you choose there what goes on your Mac, and you see the whole list first.
#
# To put it in another folder:  curl -fsSL … | URSA_FOLDER=~/my-stuff/ursa-os sh
set -eu

say() { printf '%s\n' "$*"; }
no() { printf '✗ %s\n' "$*" >&2; exit 1; }

# Everything lives in a function called on the last line: if the download is cut short, nothing runs halfway
main() {
    repo=${URSA_REPO:-https://github.com/juliangzmarcos/ursa-os.git}
    folder=${URSA_FOLDER:-${URSA_CARPETA:-$HOME/ursa-os}}

    [ "$(uname -s)" = Darwin ] || no "UrsaOS is a Mac app. Its skills for studying and coding do work on Windows and Linux: see the README."

    if ! /usr/bin/xcrun --find git >/dev/null 2>&1; then
        say "Apple’s tools are missing (git, Python and the compiler). Their window is opening: press “Install” and I’ll wait here. It takes a few minutes."
        /usr/bin/xcode-select --install >/dev/null 2>&1 || true
        n=0
        until /usr/bin/xcrun --find git >/dev/null 2>&1; do
            n=$((n + 1))
            [ $n -lt 720 ] || no "It’s been an hour and they still aren’t there. When they finish, run this again."
            sleep 5
        done
        say "✓ There they are."
    fi

    if [ -f "$folder/instalar/instalar.py" ]; then
        say "UrsaOS is already in ${folder}: opening its installer. (To get what’s new: python3 instalar/instalar.py --update)"
    elif [ -e "$folder" ] && [ -n "$(ls -A "$folder" 2>/dev/null || echo x)" ]; then
        no "There’s already something in ${folder} and it isn’t UrsaOS. Choose another folder, for example: curl -fsSL … | URSA_FOLDER=~/ursa sh"
    else
        say "Downloading UrsaOS to ${folder}…"      # with braces: the Mac’s sh takes the “…” as part of the name
        /usr/bin/git clone --quiet --depth 1 --branch en "$repo" "$folder" || no "It couldn’t be downloaded. Are you online?"
    fi

    exec /usr/bin/python3 "$folder/instalar/instalar.py" "$@"
}

main "$@"
