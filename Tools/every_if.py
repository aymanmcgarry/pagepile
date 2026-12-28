#!/usr/bin/env python3
"""Breaks every condition, every choice and every step in the screens, without picking by hand. Tools/uat.sh screens uses it on a Mac.

    Tools/every_if.py put               puts every break into the code, all switched off. Only in a copy that is thrown away
    Tools/every_if.py list              one line for each break: its number and the code
    Tools/every_if.py next FOLDER       the break to try next with its tests, or nothing when all are done
    Tools/every_if.py answer FOLDER NUMBER caught|missed
    Tools/every_if.py go_on OLD FOLDER  takes over what an earlier run found out, and fails when the tests have to be walked again

Tools/every_if.txt says more about single breaks: the test that has to notice it, or - when no reader could notice it, and why.
A missed break is only tried again once a test is named there.

One build holds them all. The number after -break when the app opens says which one is on. Every break also writes down
which tests come past it, so only those have to be tried. FOLDER holds visited/TEST.txt and answers.txt, which knows a
break by its code and not by its number, so a later run goes on where this one stopped.
"""
import re, sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
files = [f"Screens/{name}" for name in ("AddFlow", "BookFields", "FirstOpen", "Goodreads", "Home", "Month", "OtherCopy", "Paid", "Reading", "Scan", "Settings", "Styles", "Year")] + ["App/BookstrataApp", "Look/Pieces"]
# What a step in a screen starts with. Everything else in braces on one line is a piece of the screen.
steps = r"(?:dismiss|done|close|save|leave|onBuy|onLater|keep|finish|choose|ask|answer|go|move|switchCopy|bring|read|remind|restore|sendFeedback|takePhoto|pick|use|openURL|change|edit|next|answered|Draft\.\w+|model(?:\.\w+)+|path\.append|Reminder\.\w+)\(.*\)"
sets = r"(?!renderer|picker\.|picture|let |var |self\.|_)[\w.]+(?:\[\w+\]\.\w+)? = .+"
# Only how a page looks: the pictures of the largest letters and of each page watch over these.
looks = r"isAccessibilitySize|isPressed|design\.|focused \?|focused$|foregroundStyle\(|\.background\((?:tab|style)|height > 0"
most = 6


def end(code, start, stops):
    """Where the first of `stops` stands outside brackets and quotes, from `start`."""
    depth, i, quoted = 0, start, False
    while i < len(code):
        c = code[i]
        if quoted:
            if c == "\\": i += 1
            elif c == '"': quoted = False
        elif c == '"': quoted = True
        elif depth == 0 and any(code.startswith(stop, i) for stop in stops): return i
        elif c in "([{": depth += 1
        elif c in ")]}":
            if depth == 0: return i
            depth -= 1
        i += 1
    return len(code)


def begin(code, stop):
    """Where the condition of the choice at `stop` begins."""
    depth, i = 0, stop - 1
    while i >= 0:
        c = code[i]
        if c == '"':
            i -= 1
            while code[i] != '"': i -= 1
        elif c in ")]}": depth += 1
        elif c in "([{":
            if depth == 0: return i + 1
            depth -= 1
        elif depth == 0:
            for before in (", ", ": ", " = ", "return ", " ? ", " in ", " ?? ", " + "):
                if code.startswith(before, i): return i + len(before)
        i -= 1
    return 0


def breaks_in(line):
    """(from, to, new words with # for the number) for each break in one line of code."""
    code = re.split(r"\s//", line)[0]
    if re.match(r"\s*(//|#|import|init\(|@AppStorage|case \.\w+(, \.\w+)*: \w+$)", code): return
    for found in re.finditer(r"(?<![\w.])(?:if|guard) ", code):
        if code[:found.start()].count('"') % 2: continue
        i, stop = found.end(), end(code, found.end(), [" {", " else {"])
        if code[:stop].endswith(","): stop -= 1
        while i < stop:
            to = min(end(code, i, [", "]), stop)
            clause = code[i:to]
            if one := re.fullmatch(r"(let|var) (\w+)(?: = (.*))?", clause): yield i, to, f"{one[1]} {one[2]} = Every.nothing(#, {one[3] or one[2]})"
            elif not clause.startswith(("case ", "#", "let ", "var ")): yield i, to, f"Every.other(#, {clause})"
            i = to + 2
    for found in re.finditer(r" \? ", code):
        # An `if` has its own break already.
        if code[:found.start()].count('"') % 2: continue
        i = begin(code, found.start())
        clause = code[i:found.start()]
        if clause.strip() and not re.search(r"\b(if|guard) ", clause): yield i + len(clause) - len(clause.lstrip()), found.start(), f"Every.other(#, {clause.strip()})"
    for found in re.finditer(r"\{ (?:(?:\w+|_)(?:, \w+)* in )?", code):
        if code[:found.start()].count('"') % 2: continue
        i = found.end()
        to = end(code, i, [" }", "; "])
        while i < to < len(code):
            if re.fullmatch(f"{steps}|{sets}", code[i:to]) and " ? " not in code[i:to]: yield i, to, "if Every.stays(#) { " + code[i:to] + " }"
            if not code.startswith("; ", to): break
            i = to + 2
            to = end(code, i, [" }", "; "])
    whole = code.strip()
    if re.fullmatch(f"(?:Task \\{{ )?(?:{steps}|{sets})(?: \\}})?", whole) and not whole.endswith("{") and whole.count("{") == whole.count("}") and end(whole, 0, []) == len(whole):
        i = len(code) - len(code.lstrip())
        yield i, i + len(whole), "if Every.stays(#) { " + whole + " }"


def every():
    """(number, file, line number, from, to, new code, the line as it is, its name) for every break."""
    number, debug, same = 0, False, {}
    for file in files:
        for line_number, line in enumerate((root / f"Bookstrata/{file}.swift").read_text().split("\n")):
            if line.strip().startswith("#if DEBUG"): debug = True
            if line.strip().startswith(("#else", "#endif")): debug = False
            if debug: continue
            taken = []
            for start, stop, new in breaks_in(line):
                # A choice inside a condition that is broken already.
                if any(start < b and a < stop for a, b in taken): continue
                taken.append((start, stop))
                if re.search(looks, new) or " ? " in line and re.search(r"(foregroundStyle|background|strokeBorder|padding|opacity|lineLimit)\([^()]*$", line[:start]): continue
                number += 1
                new = new.replace("#", str(number), 1)
                # The same words can stand in a file more than once.
                words = f"{file}: {line.strip()[:200]} >> {new.replace(str(number), '#', 1)}"
                same[words] = same.get(words, 0) + 1
                yield number, file, line_number, start, stop, new, line, words + (f" ({same[words]})" if same[words] > 1 else "")


def put():
    changes = {}
    for one in every(): changes.setdefault((one[1], one[2]), []).append(one)
    for (file, line_number), all_here in changes.items():
        path = root / f"Bookstrata/{file}.swift"
        lines = path.read_text().split("\n")
        line = lines[line_number]
        for _, _, _, start, stop, new, *_ in sorted(all_here, key=lambda one: -one[3]): line = line[:start] + new + line[stop:]
        lines[line_number] = line
        path.write_text("\n".join(lines))
    (root / "Bookstrata/App/Every.swift").write_text("""import Foundation

enum Every {
    private static let one = UserDefaults.standard.integer(forKey: "break")
    private static let notes = URL.cachesDirectory.appending(path: "visited/\\(UserDefaults.standard.string(forKey: "test") ?? "none").txt")
    nonisolated(unsafe) private static var seen = Set<Int>()

    private static func at(_ number: Int) -> Bool {
        if one == 0, seen.insert(number).inserted {
            try? FileManager.default.createDirectory(at: notes.deletingLastPathComponent(), withIntermediateDirectories: true)
            let old = (try? String(contentsOf: notes, encoding: .utf8)) ?? ""
            try? (old + "\\(number)\\n").write(to: notes, atomically: true, encoding: .utf8)
        }
        return one == number
    }

    static func other(_ number: Int, _ answer: Bool) -> Bool { at(number) ? !answer : answer }
    static func nothing<Value>(_ number: Int, _ value: Value?) -> Value? { at(number) ? nil : value }
    static func stays(_ number: Int) -> Bool { !at(number) }
}
""")


def tests(folder):
    """Which tests come past each break, the ones that see the fewest other breaks first."""
    found, sizes = {}, {}
    for file in sorted(folder.glob("visited/test*.txt")):
        seen = {int(number) for number in file.read_text().split()}
        sizes[file.stem] = len(seen)
        for number in seen: found.setdefault(number, []).append(file.stem)
    return {number: sorted(all_here, key=sizes.get)[:most] for number, all_here in found.items()}


def looked_at():
    """What Tools/every_if.txt says: the test for a break, or - for one that changes nothing."""
    rows = [line.split("\t") for line in (root / "Tools/every_if.txt").read_text().splitlines() if line and not line.startswith("#")]
    return {row[1]: row[0] for row in rows}


def go_on(old, folder):
    """Numbers move when the code changes, so the notes of an earlier run are read by name."""
    names = {one[7]: one[0] for one in every()}
    before = {}
    for line in (old / "breaks.txt").read_text().splitlines():
        number, _, name = line.split("\t", 2)
        before[int(number)] = name
    said = looked_at()
    kept = [line for line in (old / "answers.txt").read_text().splitlines()
            if line.split("\t", 1)[1] in names and not (line.startswith("missed") and line.split("\t", 1)[1] in said)]
    (folder / "answers.txt").write_text("".join(line + "\n" for line in kept))
    if not (old / "visited").is_dir(): return False
    fresh = [number for name, number in names.items() if name not in before.values()]
    if len(fresh) > 20: return False
    (folder / "visited").mkdir(exist_ok=True)
    for file in (old / "visited").glob("test*.txt"):
        seen = {names[before[int(number)]] for number in file.read_text().split() if before.get(int(number)) in names}
        # A new break is taken to be seen by whoever sees the one before it.
        seen |= {number for number in fresh if number - 1 in seen}
        (folder / "visited" / file.name).write_text("".join(f"{number}\n" for number in sorted(seen)))
    return True


def main():
    if sys.argv[1:] == ["put"]: return put()
    if sys.argv[1:] == ["list"]:
        for one in every(): print(f"{one[0]}\t{one[2] + 1}\t{one[7]}")
        return
    if len(sys.argv) < 3: sys.exit(__doc__)
    if sys.argv[1] == "go_on": sys.exit(0 if go_on(Path(sys.argv[2]), Path(sys.argv[3])) else 1)
    folder = Path(sys.argv[2])
    answers = folder / "answers.txt"
    done = {line.split("\t")[1] for line in answers.read_text().splitlines()} if answers.exists() else set()
    if sys.argv[1] == "next":
        who, said = tests(folder), looked_at()
        for one in every():
            if one[7] in done or said.get(one[7]) == "-": continue
            print(one[0], *([said[one[7]]] if one[7] in said else who.get(one[0], [])))
            return
    if sys.argv[1] == "answer":
        one = next(one for one in every() if one[0] == int(sys.argv[3]))
        with answers.open("a") as file: file.write(f"{sys.argv[4]}\t{one[7]}\n")


if __name__ == "__main__": main()
