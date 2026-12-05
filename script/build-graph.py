#!/usr/bin/env python3
"""Reads a build's per-module timings and the module graph, and reports what
bounds the build: per-module and per-component compile time, the critical path,
and each module's rebuild fan-out.

  script/build-graph.py BUILDDIR [--top N] [--fanout MODULE...]

BUILDDIR is one script/build-timings.sh built with --timings, serially (JOBS 1)
so no module's phases overlap another's. The graph comes from the source
tree's import lines, restricted to home modules, plus the component edges of
parun.cabal. The critical-path model treats a component as a barrier: no module
of it starts before every component it depends on has finished, which is how
cabal schedules them, and before every module it imports has. It ignores
linking and registration, so it is a lower bound on a build with unlimited
cores.
"""

import argparse
import collections
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def components():
    """Each buildable stanza of parun.cabal: its source dirs and parun:deps."""
    stanzas = {}
    current = None
    with open(os.path.join(ROOT, "parun.cabal")) as handle:
        for line in handle:
            head = re.match(r"^(library|executable) (\S+)", line)
            if head:
                current = head.group(2)
                stanzas[current] = {"dirs": [], "deps": set()}
            elif re.match(r"^\S", line):
                current = None
            elif current:
                stanzas[current]["deps"].update(re.findall(r"parun:([\w-]+)", line))
                dirs = re.match(r"^\s+hs-source-dirs: (\S+)", line)
                if dirs:
                    stanzas[current]["dirs"].append(dirs.group(1))
    # The browser build only links under Wasm; its source dirs never build here.
    stanzas.pop("parun-web", None)
    return stanzas


IMPORT = re.compile(
    r"^import\s+(?:\{-#\s*SOURCE\s*#-\}\s+)?(?:safe\s+)?(?:qualified\s+)?"
    r"(?:\"[^\"]+\"\s+)?([A-Z][\w.']*)",
    re.M,
)


def modules(stanzas):
    """Module -> (component, path, home imports, lines)."""
    found = {}
    for name, stanza in stanzas.items():
        for directory in stanza["dirs"]:
            base = os.path.join(ROOT, directory)
            for dirpath, _, files in os.walk(base):
                for file in files:
                    if not file.endswith(".hs"):
                        continue
                    path = os.path.join(dirpath, file)
                    rel = os.path.relpath(path, base)[: -len(".hs")]
                    module = rel.replace(os.sep, ".")
                    if module == "Main":
                        module = "Main:" + name
                    with open(path) as handle:
                        text = handle.read()
                    aliases = dict(re.findall(r"^import\s+qualified\s+([\w.]+)\s+as\s+([\w.]+)", text, re.M))
                    found[module] = {
                        "text": text,
                        "aliases": aliases,
                        "component": name,
                        "path": os.path.relpath(path, ROOT),
                        "imports": set(IMPORT.findall(text)),
                        "lines": text.count("\n"),
                    }
    for info in found.values():
        info["imports"] &= found.keys()
    return found


def timings(builddir, mods):
    """Module -> seconds, summed over every phase of its .dump-timings file."""
    by_path = {info["path"][: -len(".hs")]: module for module, info in mods.items()}
    seconds = {}
    for dirpath, _, files in os.walk(builddir):
        for file in files:
            if not file.endswith(".dump-timings"):
                continue
            path = os.path.join(dirpath, file)
            match = re.search(r"/(source/.*)\.dump-timings$", path)
            module = match and by_path.get(match.group(1))
            if module is None:
                continue
            with open(path) as handle:
                total = sum(float(t) for t in re.findall(r"time=([\d.]+)", handle.read()))
            seconds[module] = total / 1000
    return seconds


def critical_path(stanzas, mods, seconds):
    """Component start/finish times, and the module chain that bounds them."""
    order = []
    seen = set()

    def visit(component):
        if component in seen:
            return
        seen.add(component)
        reached = {mods[i]["component"] for m in mods.values() if m["component"] == component for i in m["imports"]}
        for dep in sorted((stanzas[component]["deps"] | reached) - {component}):
            if dep in stanzas:
                visit(dep)
        order.append(component)

    for component in sorted(stanzas):
        visit(component)

    finish = {}  # module -> finish time
    via = {}  # module -> predecessor on its longest path
    comp_start, comp_finish, comp_last = {}, {}, {}
    sys.setrecursionlimit(100000)
    for component in order:
        deps = [d for d in stanzas[component]["deps"] if d in stanzas]
        start = max((comp_finish[d] for d in deps), default=0.0)
        entry = max(deps, key=lambda d: comp_finish[d], default=None)
        comp_start[component] = start
        members = [m for m, i in mods.items() if i["component"] == component]

        def done(module):
            if module in finish:
                return finish[module]
            preds = mods[module]["imports"]
            best = max(preds, key=done, default=None)
            if best and done(best) >= start:
                begin, via[module] = done(best), best
            else:
                begin, via[module] = start, comp_last.get(entry) if entry else None
            finish[module] = begin + seconds.get(module, 0.0)
            return finish[module]

        last = max(members, key=done, default=None)
        comp_last[component] = last
        comp_finish[component] = finish[last] if last else start
    end = max(comp_finish, key=comp_finish.get)
    chain = []
    module = comp_last[end]
    while module:
        chain.append(module)
        module = via.get(module)
    return order, comp_start, comp_finish, list(reversed(chain))


def names_used(mods, importer, imported):
    """The distinct names importer reaches through its qualified alias of imported."""
    alias = mods[importer]["aliases"].get(imported)
    if alias is None:
        return None
    return set(re.findall(r"(?<![\w.])" + re.escape(alias) + r"\.([a-z_][\w']*|[A-Z][\w']*)(?![\w'.])", mods[importer]["text"]))


def without_edge(mods, importer, imported):
    copy = dict(mods)
    copy[importer] = dict(mods[importer], imports=mods[importer]["imports"] - {imported})
    return copy


def simulate(stanzas, mods, seconds, cores):
    """Compile-only makespan on CORES, scheduling the ready module with the
    longest remaining path first, under the same component barriers."""
    deps = {}
    for module, info in mods.items():
        component = info["component"]
        home = set(info["imports"])
        for dep in stanzas[component]["deps"]:
            home.add(("done", dep))
        deps[module] = home
    members = collections.defaultdict(set)
    for module, info in mods.items():
        members[info["component"]].add(module)
    for component in stanzas:
        deps[("done", component)] = set(members[component])
    users = collections.defaultdict(set)
    for node, needed in deps.items():
        for need in needed:
            users[need].add(node)
    cost = {node: (seconds.get(node, 0.0) if isinstance(node, str) else 0.0) for node in deps}
    rank = {}

    def bottom(node):
        if node not in rank:
            rank[node] = cost[node] + max((bottom(u) for u in users[node]), default=0.0)
        return rank[node]

    for node in deps:
        bottom(node)
    waiting = {node: len(needed) for node, needed in deps.items()}
    ready = [node for node, n in waiting.items() if n == 0]
    running = []  # (finish, node)
    now = 0.0
    import heapq

    def finish(node):
        for user in users[node]:
            waiting[user] -= 1
            if waiting[user] == 0:
                ready.append(user)

    while ready or running:
        # Barrier nodes cost nothing; settle them at once.
        settled = [n for n in ready if not isinstance(n, str)]
        if settled:
            for node in settled:
                ready.remove(node)
                finish(node)
            continue
        ready.sort(key=lambda n: rank[n])
        while ready and len(running) < cores:
            node = ready.pop()
            heapq.heappush(running, (now + cost[node], node))
        now, node = heapq.heappop(running)
        finish(node)
    return now


def importers(mods):
    reverse = collections.defaultdict(set)
    for module, info in mods.items():
        for imported in info["imports"]:
            reverse[imported].add(module)
    return reverse


def closure(reverse, module):
    seen, stack = set(), [module]
    while stack:
        for parent in reverse[stack.pop()]:
            if parent not in seen:
                seen.add(parent)
                stack.append(parent)
    return seen


def most_edited(count):
    log = subprocess.run(
        ["git", "log", "--since=3.months", "--name-only", "--format=", "--", "source/library/Parun/Engine/", "source/libraries/engine/"],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=True,
    ).stdout.split()
    # Before the layers shared one directory, the engine's was its own.
    log = [p.replace("source/libraries/engine/", "source/library/") for p in log]
    tally = collections.Counter(p for p in log if os.path.exists(os.path.join(ROOT, p)))
    return [(p, n) for p, n in tally.most_common(count)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("builddir")
    parser.add_argument("--top", type=int, default=30)
    args = parser.parse_args()

    stanzas = components()
    mods = modules(stanzas)
    seconds = timings(args.builddir, mods)
    missing = [m for m in mods if m not in seconds]
    reverse = importers(mods)

    print(f"## Modules: {len(mods)}, timed: {len(seconds)}, untimed: {len(missing)}")
    print(f"Serial compile time, summed: {sum(seconds.values()):.0f}s\n")

    print("## Components (serial time, modules, internal critical path, start/finish in the model)")
    order, start, finish, chain = critical_path(stanzas, mods, seconds)
    for component in order:
        members = [m for m, i in mods.items() if i["component"] == component]
        work = sum(seconds.get(m, 0.0) for m in members)
        print(
            f"{component:15} {work:8.1f}s {len(members):5} mods "
            f"span {finish[component] - start[component]:7.1f}s "
            f"start {start[component]:7.1f} finish {finish[component]:7.1f}"
        )
    print()

    total = sum(seconds.get(m, 0.0) for m in chain)
    print(f"## Critical path: {total:.1f}s over {len(chain)} modules")
    for module in chain:
        info = mods[module]
        print(f"{seconds.get(module, 0.0):7.1f}s {info['lines']:6} lines  {info['component']:12} {module}")
    print()

    print("## Cutting one import edge of the critical path (critical path after the cut, names used across it)")
    for importer, imported in zip(chain[1:], chain):
        if imported not in mods[importer]["imports"]:
            continue
        _, _, cut, _ = critical_path(stanzas, without_edge(mods, importer, imported), seconds)
        names = names_used(mods, importer, imported)
        shown = "?" if names is None else f"{len(names):3} {' '.join(sorted(names)[:6])}"
        print(f"{max(cut.values()):7.1f}s  {importer} -> {imported}: {shown}")
    print()

    print("## Simulated compile-only makespan by cores")
    for cores in (1, 2, 4, 8, 64):
        print(f"{cores:3} cores {simulate(stanzas, mods, seconds, cores):7.1f}s")
    print()

    print("## Critical-path modules by the saving if each took no time (makespan at 4 cores, then the critical path)")
    base = simulate(stanzas, mods, seconds, 4)
    gains = []
    for module in chain:
        free = dict(seconds, **{module: 0.0})
        gains.append((base - simulate(stanzas, mods, free, 4), max(critical_path(stanzas, mods, free)[2].values()), module))
    for gain, cut, module in sorted(gains, reverse=True)[:25]:
        print(f"{gain:6.1f}s {cut:7.1f}s  {module}")
    print()

    print(f"## Slowest {args.top} modules (time, lines, direct importers, transitive importers)")
    for module in sorted(seconds, key=seconds.get, reverse=True)[: args.top]:
        info = mods[module]
        print(
            f"{seconds[module]:7.1f}s {info['lines']:6} lines "
            f"{len(reverse[module]):4} {len(closure(reverse, module)):5}  {info['component']:12} {module}"
        )
    print()

    print("## The 20 most-edited engine modules over 3 months")
    print("(edits, time, direct importers and their time, transitive importers and their time)")
    for path, edits in most_edited(20):
        module = next(m for m, i in mods.items() if i["path"] == path)
        direct = reverse[module]
        trans = closure(reverse, module)
        print(
            f"{edits:4} {seconds.get(module, 0.0):6.1f}s "
            f"{len(direct):4} {sum(seconds.get(m, 0.0) for m in direct):7.1f}s "
            f"{len(trans):5} {sum(seconds.get(m, 0.0) for m in trans):7.1f}s  {module}"
        )


if __name__ == "__main__":
    main()
