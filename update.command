#!/bin/zsh -l
# Double-click to bring UrsaOS up to date. It gets what’s new from GitHub and, if the app changes, builds it again. Your settings and your folders stay untouched.
cd "$(dirname "$0")" || exit 1
exec /usr/bin/python3 instalar/instalar.py --update
