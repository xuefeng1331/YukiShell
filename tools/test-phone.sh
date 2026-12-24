#!/bin/sh
# the phone import's type and date fixes (shell/scripts/yukishell-phone.py)
cd "$(dirname "$0")/.." && python3 -I shell/scripts/yukishell-phone.py selftest
