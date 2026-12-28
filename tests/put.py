"""python3 tests/put.py ARCHIVO: traducciones en el orden de lost.py, una por línea"""
import json
import subprocess
import sys

es = [json.loads(x) for x in subprocess.run([sys.executable, "tests/lost.py"], capture_output=True, text=True).stdout.splitlines()]
en = open(sys.argv[1]).read().rstrip("\n").split("\n")
if len(es) != len(en):
    sys.exit(f"{len(es)} textos y {len(en)} traducciones")
d = json.load(open("shell/en.json"))
d.update(zip(es, en))
json.dump(dict(sorted(d.items())), open("shell/en.json", "w"), ensure_ascii=False, indent=1)
