#!/bin/zsh -l
# Double-click to install UrsaOS: it opens the installer in your browser. It doesn’t change anything until you say so at the end.
cd "$(dirname "$0")" || exit 1
if ! /usr/bin/xcrun --find python3 >/dev/null 2>&1; then
  echo "Apple’s tools are missing. A window opens to install them; when it’s done, double-click here again."
  /usr/bin/xcode-select --install 2>/dev/null
  exit 1
fi
exec /usr/bin/python3 instalar/instalar.py
