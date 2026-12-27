#!/bin/zsh -l
# Double-click to see UrsaOS without installing it: the real app with the data of Ada, a made-up person.
# It doesn’t read anything of yours, and when you close it nothing is left behind.
cd "$(dirname "$0")" || exit 1
if ! /usr/bin/xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple’s tools are missing. A window opens to install them; when it’s done, double-click here again."
  /usr/bin/xcode-select --install 2>/dev/null
  exit 1
fi
exec /usr/bin/python3 pruebas/demo.py --view
