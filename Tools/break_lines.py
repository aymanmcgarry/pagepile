#!/usr/bin/env python3
"""Breaks the app's rules one line at a time and lists the breaks that no test notices.

    Tools/break_lines.py [FILE...]     without files: every rule in Core and in the app's own model

It needs Swift, not a Mac. Each break is made in a copy of the repository, never here.
Tools/looked_at.txt lists the breaks that change nothing a reader could notice. A line that changes has to be looked at again.
"""
import os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from queue import Queue

root = Path(__file__).resolve().parent.parent
model = ["Bookstrata/App/AppModel.swift", "Bookstrata/App/Draft.swift"]
looked_at = set((root / "Tools/looked_at.txt").read_text().splitlines())
workers = int(os.environ.get("WORKERS", "4"))

swaps = [
    (r" < ", " <= "), (r" <= ", " < "), (r" > ", " >= "), (r" >= ", " > "), (r" == ", " != "), (r" != ", " == "),
    (r" && ", " || "), (r" \|\| ", " && "), (r"\btrue\b", "false"), (r"\bfalse\b", "true"),
    (r" \+ ", " - "), (r" - ", " + "), (r"\bmin\(", "max("), (r"\bmax\(", "min("),
    (r"(?<![\w.\"_])(\d+)(?![\w.\"_])", lambda found: str(int(found[1]) + 1)),
    (r"(?<=[ (])!(?=[a-z])", ""), (r"unlimited: unlimited\b", "unlimited: true"), (r"unlimited: unlimited\b", "unlimited: false"),
]


def breaks(file):
    """Every (line number, broken line) worth trying."""
    debug = False
    for number, line in enumerate((root / file).read_text().split("\n")):
        code = line.strip()
        if code.startswith("#if DEBUG"): debug = True
        if code.startswith(("#endif", "#else")): debug = False
        if debug or not code or code.startswith(("//", "import", "#", "@", "}", "private static let", "public static func <")) and "return" not in code: continue
        code_part = re.split(r"\s//", line)[0]
        for pattern, new in swaps:
            for found in re.finditer(pattern, code_part):
                # Not inside words the reader sees.
                if code_part[:found.start()].count('"') % 2: continue
                yield number, code_part[:found.start()] + (new if isinstance(new, str) else new(found)) + code_part[found.end():]
        # Leaving out a whole step.
        step = re.match(r"(\s*case .*?: )(try )?[\w.]+(\(.*\)| = .*)$", code_part)
        if step and "let " not in step[3]: yield number, step[1] + "break"
        if re.match(r"\s*(try |await )?[\w.\[\]]+(\(.*\)| [+\-]?= .*)$", code_part) and not code.startswith(("return", "self.", "super")):
            yield number, "// left out"
        if re.match(r"\s*guard .* else \{ .* \}$", code_part): yield number, "// left out"


def test(copy, scratch):
    """Whether every test passes."""
    for package in ["Core", "Tools/AppRules"]:
        try:
            done = subprocess.run(["swift", "test", "--package-path", package, "--scratch-path", f"{scratch}/{Path(package).name}"], cwd=copy, capture_output=True, text=True, timeout=300,
                                  env={**os.environ, "HOME": str(scratch)})
        except subprocess.TimeoutExpired:
            return "caught"
        if done.returncode: return "does not compile" if "error:" in done.stdout + done.stderr and "recorded an issue" not in done.stdout and "Test run" not in done.stdout else "caught"
    return "NOT NOTICED"


def main():
    files = sys.argv[1:] or model + sorted(str(file.relative_to(root)) for file in (root / "Core/Sources/BookstrataCore").glob("*.swift"))
    places = Queue()
    base = Path(tempfile.mkdtemp())
    for number in range(workers):
        copy, scratch = base / f"copy{number}", base / f"build{number}"
        scratch.mkdir()
        copy.mkdir()
        for part in ["Core", "Tools/AppRules", "Bookstrata/App"]:
            shutil.copytree(root / part, copy / part, symlinks=True, ignore=shutil.ignore_patterns(".build"))
        places.put((copy, scratch))

    def one(job):
        file, number, broken = job
        copy, scratch = places.get()
        try:
            path = copy / file
            whole = path.read_text()
            lines = whole.split("\n")
            before, lines[number] = lines[number], broken
            path.write_text("\n".join(lines))
            answer = test(copy, scratch)
            path.write_text(whole)
            if answer == "NOT NOTICED" and "\t".join([Path(file).name, before.strip(), broken.strip()]) in looked_at: answer = "looked at"
            print(f"{answer}\t{file}:{number + 1}\t{before.strip()}\t{broken.strip()}", flush=True)
            return answer
        finally:
            places.put((copy, scratch))

    copy, scratch = places.get()
    if test(copy, scratch) != "NOT NOTICED": sys.exit("The tests fail without any break")
    places.put((copy, scratch))
    with ThreadPoolExecutor(workers) as pool:
        answers = list(pool.map(one, [(file, *broken) for file in files for broken in breaks(file)]))
    print(f"{len(answers)} breaks: " + ", ".join(f"{answers.count(kind)} {kind}" for kind in sorted(set(answers))))
    sys.exit("NOT NOTICED" in answers)


if __name__ == "__main__": main()
