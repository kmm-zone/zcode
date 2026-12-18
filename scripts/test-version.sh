#!/usr/bin/env bash
# Sets, or verifies, the version of the zcode packages.
#
#   scripts/test-version.sh --v=2.1.0                     set it for EVERY package, then verify
#   scripts/test-version.sh --package=flutter --v=2.1.0   set it for one package
#   scripts/test-version.sh --sync                        copy the root CHANGELOG.md into the package changelogs and bring
#                                                         packages/node/package-lock.json in line with package.json, then verify
#   scripts/test-version.sh                               verify only (what CI runs)
#
# Each package keeps its own version, so they can move independently; passing no --package moves them together.
#
# The root CHANGELOG.md is the source of truth. Every package's CHANGELOG.md must have the same "## <version>" sections,
# with the same text and order, as the root (each keeps its own title/intro), and the root must have an entry for each
# package's current version. Verify fails when they differ; --sync (or --v=) rewrites the package changelogs from the
# root. The npm lockfile must match package.json (name, version, dependency ranges); --sync patches its name/version,
# and when the dependency ranges changed it runs `npm install --package-lock-only` (needs the registry). Sections that exist only in a package changelog are kept (at the end) and reported, never deleted.
set -euo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 - "$@" <<'PY'
import json, os, re, subprocess, sys

SEMVER = re.compile(r"^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$")
# package -> (version sites: (file, regex with the version as group 2), changelog)
PACKAGES = {
    "flutter": ([("packages/flutter/pubspec.yaml", r"(?m)^(version:\s*)(\S+)()")], "packages/flutter/CHANGELOG.md"),
    "node":    ([("packages/node/package.json", r'(?m)^(\s*"version":\s*")([^"]+)(")')], "packages/node/CHANGELOG.md"),
    # add new packages here: "python": ([("packages/python/pyproject.toml", r'(?m)^(version\s*=\s*")([^"]+)(")')], "packages/python/CHANGELOG.md"),
}
ROOT_CL = "CHANGELOG.md"
PKG_CLS = [cl for _, cl in PACKAGES.values()]
read = lambda p: open(p, encoding="utf-8").read()
def write(p, s): open(p, "w", encoding="utf-8").write(s)

# ---- changelogs: the root is the source of truth; every package changelog mirrors its "## <version>" sections ----
FENCE = re.compile(r"^\s*(```|~~~)")
def parse_cl(text):
    """-> (intro before the first '## ', [(heading, body)])  ('## ' inside code fences is not a heading)"""
    pre, secs, cur, fenced = [], [], None, False
    for line in text.replace("\r\n", "\n").split("\n"):
        if FENCE.match(line): fenced = not fenced
        if not fenced and line.startswith("## "):
            cur = (line[3:].strip(), []); secs.append(cur); continue
        (cur[1] if cur else pre).append(line)
    return "\n".join(pre).rstrip(), [(h, "\n".join(b).strip("\n").rstrip()) for h, b in secs]
def render_cl(pre, secs):
    return (pre + "\n\n" if pre else "") + "\n".join(f"## {h}\n\n{b}\n" if b else f"## {h}\n" for h, b in secs)
def cl_problems(root_secs, pkg_secs):
    rd, pd, out = dict(root_secs), dict(pkg_secs), []
    for h, _ in root_secs:
        if h not in pd: out.append(f"missing '## {h}' (the root changelog has it)")
        elif pd[h] != rd[h]: out.append(f"'## {h}' differs from the root changelog")
    if [h for h, _ in pkg_secs if h in rd] != [h for h, _ in root_secs if h in pd]: out.append("sections are in a different order than the root changelog")
    return out
NODE_PJ, NODE_LOCK = "packages/node/package.json", "packages/node/package-lock.json"
DEP_KEYS = ("dependencies", "devDependencies", "peerDependencies", "optionalDependencies")
def lock_drift(pj, lk):
    """what in the npm lockfile no longer matches package.json"""
    root = lk.get("packages", {}).get("", {}); out = []
    if lk.get("name") != pj.get("name") or root.get("name") != pj.get("name"): out.append("name")
    if lk.get("version") != pj.get("version") or root.get("version") != pj.get("version"): out.append("version")
    return out + [k for k in DEP_KEYS if (root.get(k) or {}) != (pj.get(k) or {})]
def sync_node_lock():
    if not (os.path.exists(NODE_PJ) and os.path.exists(NODE_LOCK)): return False
    pj, lk = json.loads(read(NODE_PJ)), json.loads(read(NODE_LOCK)); drift = lock_drift(pj, lk)
    if not drift: return False
    if any(k in DEP_KEYS for k in drift):   # ranges changed: only npm can resolve the new tree
        r = subprocess.run(["npm", "install", "--package-lock-only", "--ignore-scripts"], cwd=os.path.dirname(NODE_PJ), capture_output=True, text=True)
        if r.returncode == 0: return True
        print(f"warning: `npm install --package-lock-only` failed in {os.path.dirname(NODE_PJ)} (is the dependency published?):\n" + (r.stdout + r.stderr)[-400:])
    root = lk.setdefault("packages", {}).setdefault("", {})
    lk["name"] = root["name"] = pj.get("name"); lk["version"] = root["version"] = pj.get("version")
    write(NODE_LOCK, json.dumps(lk, indent=2) + "\n"); return True
def sync_changelogs():
    if not os.path.exists(ROOT_CL):
        write(ROOT_CL, "# Changelog\n"); print(f"created {ROOT_CL}: add your release notes there, the package changelogs follow it")
    root_pre, root_secs = parse_cl(read(ROOT_CL)); rd = dict(root_secs); changed = []
    for path in PKG_CLS:
        cur = read(path).replace("\r\n", "\n") if os.path.exists(path) else ""
        pre, secs = parse_cl(cur)
        out = render_cl(pre or root_pre or "# Changelog", root_secs + [(h, b) for h, b in secs if h not in rd])
        if out != cur: write(path, out); changed.append(path)
    return changed

new, only, sync = None, None, False
for a in sys.argv[1:]:
    if a.startswith("--v="): new = a[4:]
    elif a == "--sync": sync = True
    elif a.startswith("--package="): only = a[10:]
    else: sys.exit(f"unknown argument {a!r}  (usage: scripts/test-version.sh [--package=NAME] [--v=X.Y.Z] [--sync])")
if new is not None and not SEMVER.match(new): sys.exit(f"'{new}' is not a semantic version (expected e.g. 2.1.0)")
if only is not None and only not in PACKAGES: sys.exit(f"unknown package {only!r}; known: {', '.join(PACKAGES)}")
targets = [only] if only else list(PACKAGES)

if new is not None:
    staged = {}
    for pkg in targets:
        sites, _ = PACKAGES[pkg]
        for path, rx in sites:
            if not os.path.exists(path): sys.exit(f"{path} does not exist - nothing was changed")
            s2, n = re.subn(rx, lambda m: m.group(1) + new + m.group(3), read(path), count=1)
            if n != 1: sys.exit(f"could not find the version in {path}; the script's pattern needs updating - nothing was changed")
            staged[path] = s2
    LOCKS = {"node": "packages/node/package-lock.json"}
    for pkg in targets:
        lp = LOCKS.get(pkg)
        if lp and os.path.exists(lp):
            try:
                lock = json.loads(read(lp)); lock["version"] = new; lock["packages"][""]["version"] = new
            except (KeyError, TypeError, json.JSONDecodeError): sys.exit(f"{lp} has an unexpected structure - nothing was changed")
            staged[lp] = json.dumps(lock, indent=2) + "\n"
    for path, content in staged.items(): write(path, content)           # only now: everything was found and patched in memory
    s = read(ROOT_CL) if os.path.exists(ROOT_CL) else "# Changelog\n\n"      # only the root gets a stub; the package changelogs follow it
    if not re.search(rf"(?m)^##\s+{re.escape(new)}\b", s):
        head = re.match(r"(# [^\n]*\n+)", s)
        stub = f"## {new}\n\n- Describe this release here.\n\n"
        write(ROOT_CL, (head.group(1) + stub + s[head.end():]) if head else stub + s)
    print(f"set version {new} for: {', '.join(targets)} (and added a {ROOT_CL} entry if missing)\n")

if new is not None or sync:
    for path in sync_changelogs(): print(f"synced {path} from {ROOT_CL}")
    if sync_node_lock(): print(f"synced {NODE_LOCK} with {NODE_PJ}")
    print()

problems = []
root_secs = parse_cl(read(ROOT_CL))[1] if os.path.exists(ROOT_CL) else None
if root_secs is None: problems.append(f"{ROOT_CL}: missing (it is the source of truth for the package changelogs; create it, then run scripts/test-version.sh --sync)")
for pkg, (sites, cl) in PACKAGES.items():
    vers = {}
    for path, rx in sites:
        m = re.search(rx, read(path)) if os.path.exists(path) else None
        if m: vers[path] = m.group(2)
        else: problems.append(f"{path}: " + ("missing" if not os.path.exists(path) else "no version found"))
    if len(set(vers.values())) > 1: problems.append(f"{pkg}: files disagree: {vers}")
    v = next(iter(vers.values()), None)
    lp = {"node": "packages/node/package-lock.json"}.get(pkg)
    if v and lp and os.path.exists(lp):
        try:
            lk = json.loads(read(lp))
            drift = lock_drift(json.loads(read(PACKAGES[pkg][0][0][0])), lk)
            if drift: problems.append(f"{lp}: out of date with package.json ({', '.join(drift)})  (fix: scripts/test-version.sh --sync)")
        except (KeyError, TypeError, json.JSONDecodeError): problems.append(f"{lp}: invalid npm lockfile")
    if v and root_secs is not None:
        if not any(re.match(rf"{re.escape(v)}\b", h) for h, _ in root_secs): problems.append(f"{ROOT_CL}: no '## {v}' entry (needed for {pkg})")
        if not os.path.exists(cl): problems.append(f"{cl}: missing (fix: scripts/test-version.sh --sync)")
        else:
            secs = parse_cl(read(cl))[1]
            problems += [f"{cl}: {p}  (fix: scripts/test-version.sh --sync)" for p in cl_problems(root_secs, secs)]
            for h, _ in secs:
                if h not in dict(root_secs): print(f"note: {cl} has '## {h}', which is not in {ROOT_CL} (kept)")
    if v: print(f"  {pkg:10} {v}")
if problems:
    print("VERSION CHECK FAILED"); [print("  " + p) for p in problems]; sys.exit(1)
print(f"versions are consistent; package changelogs mirror {ROOT_CL}")
PY