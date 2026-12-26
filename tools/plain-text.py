#!/usr/bin/env python3
"""Every Text shows plain text. Left to guess, Qt renders names with markup in them: a web page titled <img src="http://...">
made the shell fetch that address wherever the title was shown.
  tools/plain-text.py FILE...          lists Text items without `textFormat: Text.PlainText`
  tools/plain-text.py --fix FILE...    adds it"""
import importlib.util, pathlib, re, sys
spec = importlib.util.spec_from_file_location("loops", pathlib.Path(__file__).with_name("fix-font-loops.py"))
loops = importlib.util.module_from_spec(spec); spec.loader.exec_module(loops)
fix = "--fix" in sys.argv; bad = 0
for f in (a for a in sys.argv[1:] if a != "--fix"):
    p = pathlib.Path(f); s = p.read_text(encoding="utf-8"); m = loops.mask(s)
    for t in reversed(list(re.finditer(r"(?<![\w.])Text\s*\{", m))):
        start, end = loops.enclosing_block(m, t.end())
        if loops.direct_prop(s, m, start, end, "textFormat") == "Text.PlainText": continue
        bad += 1
        if fix: s = s[:t.end()] + " textFormat: Text.PlainText" + ("" if s[t.end()] == "\n" else ";") + s[t.end():]
        else: print(f"{f}:{s.count(chr(10), 0, t.start()) + 1}: Text without textFormat: Text.PlainText")
    if fix: p.write_text(s, encoding="utf-8")
sys.exit(1 if bad and not fix else 0)
