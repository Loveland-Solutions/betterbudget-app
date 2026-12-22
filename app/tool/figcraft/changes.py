"""What the owner changed in a drawing (#831).

  changes.py BUILT.figcraft OWNERS.figcraft
"""

import json
import os
import subprocess
import sys
import tempfile

CLI = "/Applications/FigCraft.app/Contents/MacOS/figcraft-cli"


def read(path):
    with tempfile.TemporaryDirectory() as folder:
        out = f"{folder}/file.json"
        subprocess.run([CLI, "convert", os.path.abspath(path), out], check=True, capture_output=True)
        return json.load(open(out))


def flat(doc):
    """Every layer by id: the screen it is on, the layer it is in, itself."""
    nodes = doc["nodes"]
    pages = {str(p["id"]) if isinstance(p, dict) else str(p) for p in doc["pages"]}
    out = {}
    for i, n in nodes.items():
        if i in pages or n.get("parent") is None:
            continue
        top = n
        while str(top["parent"]) not in pages and nodes[str(top["parent"])].get("parent") is not None:
            top = nodes[str(top["parent"])]
        mine = {k: v for k, v in n.items() if k not in ("children", "id", "parent", "guid", "overrides")}
        out[i] = (top["name"], str(n["parent"]), mine)
    return out


def comments(doc):
    return [c for c in doc.get("comments", []) if not c.get("resolved")]


def differences(a, b, at=""):
    if isinstance(a, dict) and isinstance(b, dict):
        for k in sorted(set(a) | set(b)):
            yield from differences(a.get(k), b.get(k), f"{at}.{k}" if at else k)
    elif a != b:
        yield f"{at}: {json.dumps(a, ensure_ascii=False)[:90]} -> {json.dumps(b, ensure_ascii=False)[:90]}"


def main(built, theirs):
    was, now = read(built), read(theirs)
    a, b = flat(was), flat(now)
    said = {}
    for i in a:
        if i not in b:
            if a[i][1] not in a or a[i][1] in b:  # not what only went with its frame
                said.setdefault(a[i][0], []).append(f"DELETED {a[i][2]['name']}")
        else:
            d = list(differences(a[i][2], b[i][2]))
            if a[i][1] != b[i][1]:
                d.append("moved into " + b.get(b[i][1], ("", "", {"name": "the page"}))[2]["name"])
            if d:
                said.setdefault(b[i][0], []).append(f"CHANGED {a[i][2]['name']}\n      " + "\n      ".join(d))
    for i in b:
        if i not in a:
            n = b[i][2]
            said.setdefault(b[i][0], []).append(f"NEW {n.get('kind', n.get('type', ''))} {n['name']} {n.get('characters', '')}")
    for frame, lines in said.items():
        print(f"\n{frame}")
        for x in lines:
            print("   ", x)
    for c in comments(now):
        print("\nCOMMENT", json.dumps(c, ensure_ascii=False)[:400])
    if not said and not comments(now):
        print("Nothing changed.")


if __name__ == "__main__":
    main(*sys.argv[1:3])
