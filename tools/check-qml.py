#!/usr/bin/env python3
"""Catch QML mistakes that only show up when Plasma loads an app (no Qt needed):
   a property set twice in one object, a declared name that clashes with one every Item
   already has (top, width, ...), or a property named like a signal handler (onSomething).
   Usage: python3 tools/check-qml.py   (checks every Undertow app)"""
import re, sys, os, glob
# A small QML structure walker: finds objects (Type { ... }) and the bindings made directly in each,
# reporting a property set twice in one object, and declared names that clash with built-in ones.
BUILTIN_FINAL = {"x","y","z","width","height","opacity","enabled","visible","parent","children","data","resources",
  "clip","focus","activeFocus","anchors","left","right","top","bottom","horizontalCenter","verticalCenter","baseline",
  "baselineOffset","state","states","transitions","transform","transformOrigin","rotation","scale","smooth",
  "antialiasing","implicitWidth","implicitHeight","layer","childrenRect","objectName","containmentMask","palette"}
def strip(src):
    out, i, q = [], 0, None
    while i < len(src):
        c = src[i]
        if q:
            out.append(" " if c != "\n" else "\n")
            if c == "\\": out.append(" "); i += 2; continue
            if c == q or c == "\n": q = None
            i += 1; continue
        if src.startswith("//", i):
            j = src.find("\n", i); j = len(src) if j < 0 else j; out.append(" " * (j - i)); i = j; continue
        if c in "\"'": q = c; out.append(" "); i += 1; continue
        if c == "/" and src[i + 1:i + 2] not in ("/", "*"):
            # a JavaScript regex literal, like .replace(/'/g, …): skip it whole
            j = i - 1
            while j >= 0 and src[j] in " \t": j -= 1
            if j < 0 or src[j] in "(,=:[!&|?{};\n":
                k, cls = i + 1, False
                while k < len(src) and src[k] != "\n":
                    if src[k] == "\\": k += 2; continue
                    if src[k] == "[": cls = True
                    elif src[k] == "]": cls = False
                    elif src[k] == "/" and not cls: break
                    k += 1
                if k < len(src) and src[k] == "/":
                    out.append(" " * (k + 1 - i)); i = k + 1; continue
        out.append(c); i += 1
    return "".join(out)
def check(path):
    src = strip(open(path).read()); problems = []
    # objects: "TypeName {" where TypeName starts uppercase (possibly dotted)
    stack = []   # (kind, keys dict, line)
    line = 1; i = 0; n = len(src)
    while i < n:
        c = src[i]
        if c == "\n": line += 1
        if c == "{":
            before = src[max(0, i-80):i]
            m = re.search(r"([A-Z][\w.]*)\s*$", before)
            kind = "obj" if (m and not re.search(r"(:|=>|\)|function\s+\w+\([^)]*)\s*$", before)) else "code"
            if kind == "obj" and re.search(r":\s*[A-Z][\w.]*\s*$", before): kind = "obj"
            stack.append([kind, {}, line, m.group(1) if m else "", {}])
        elif c == "}":
            if stack: stack.pop()
        elif stack and stack[-1][0] == "obj":
            m = re.match(r"(?:(?<=[\s;{])|^)((?:readonly\s+|required\s+|default\s+)*property\s+[\w<>.]+\s+(\w+)|([A-Za-z_][\w]*(?:\.[A-Za-z_]\w*)?)\s*:(?!:))", src[i:i+120])
            prev = src[i-1] if i else "\n"
            # a binding starts a statement: only spaces, or ; or {, before it on its line
            # (so the "a" in "x ? a : b" is not mistaken for one)
            j = i - 1
            while j >= 0 and src[j] in " \t": j -= 1
            starts = j < 0 or src[j] in "\n;{"
            if m and prev in " \t\n;{" and starts:
                name = m.group(2) or m.group(3)
                decl = bool(m.group(2))
                keys = stack[-1][1]
                if name in keys and not decl:
                    problems.append(f"{os.path.relpath(path)}:{line}: '{name}' set twice in one {stack[-1][3]} (first at line {keys[name]})")
                keys.setdefault(name, line)
                decls = stack[-1][4]
                if decl and name in decls:
                    problems.append(f"{os.path.relpath(path)}:{line}: property '{name}' declared twice in one {stack[-1][3]} (first at line {decls[name]})")
                if decl: decls.setdefault(name, line)
                if decl and name in BUILTIN_FINAL:
                    problems.append(f"{os.path.relpath(path)}:{line}: declares '{name}', which every Item already has")
                if decl and re.match(r"on[A-Z]", name):
                    problems.append(f"{os.path.relpath(path)}:{line}: property '{name}' looks like a signal handler")
                i += m.end(); continue
        i += 1
    return problems
allp = []
import glob, os
files = sys.argv[1:] or sorted(glob.glob(os.path.join(os.path.dirname(__file__), "..", "config/includes.chroot/usr/share/plasma/plasmoids/*/contents/ui/*.qml")))
for p in files: allp += check(p)
print("\n".join(allp) if allp else "no problems found in " + str(len(files)) + " files")
sys.exit(1 if allp else 0)
