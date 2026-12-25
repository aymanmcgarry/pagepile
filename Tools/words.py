#!/usr/bin/env python3
"""Checks that every word the app shows is in the word lists, in every language.

  Tools/words.py            check
  Tools/words.py --list     print every sentence the code uses
  Tools/words.py --keep es,pt-BR,ja,de     take every other language out of the lists, for a release
"""
import json, pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
languages = ["es", "pt-BR", "ja", "de", "fr", "es-ES", "it", "ko", "zh-Hant", "ar"]
views = r"(?:Text|Button|Link|TextField|SharePreview|String|\.alert|\.confirmationDialog|\.accessibilityLabel|\.accessibilityHint)"


def literal(text, start):
    """The quoted text that begins at `start`, with each \\(value) turned into %."""
    out, i = "", start + 1
    while text[i] != '"':
        if text[i] == "\\" and text[i + 1] == "(":
            depth, i = 1, i + 2
            while depth:
                depth += {"(": 1, ")": -1}.get(text[i], 0)
                i += 1
            out += "%"
        else:
            out += text[i]
            i += 1
    return out


def used():
    found = {}
    for file in sorted((root / "Bookstrata").rglob("*.swift")):
        if file.name == "Demo.swift":
            continue
        code = re.sub(r"^\s*///?.*$", "", file.read_text(), flags=re.M)
        for match in re.finditer(views + r'\((?:localized: )?(?=")', code):
            words = literal(code, match.end())
            if re.search(r"[^\W\d_]", words.replace("%", "")) and words != "Bookstrata":
                found.setdefault(words, file.name)
            elif words.strip() == ",":
                found.setdefault(words, file.name)
    return found


def places(text):
    """The values a sentence takes, in order of their number."""
    marks = re.findall(r"%(?:(\d)\$)?(@|lld)", text)
    return [kind for _, kind in sorted((int(n or i + 1), kind) for i, (n, kind) in enumerate(marks))]


def main():
    words = used()
    if "--list" in sys.argv:
        for key, file in words.items():
            print(f"{file}\t{key}")
        return 0
    if "--keep" in sys.argv:
        kept = {"en", *sys.argv[sys.argv.index("--keep") + 1].split(",")}
        for file in (root / "Bookstrata/Resources").glob("*.xcstrings"):
            content = json.loads(file.read_text())
            for entry in content["strings"].values():
                entry["localizations"] = {language: words for language, words in entry["localizations"].items() if language in kept}
            file.write_text(json.dumps(content, ensure_ascii=False, indent=2) + "\n")
        return 0
    problems = []
    app = json.loads((root / "Bookstrata/Resources/Localizable.xcstrings").read_text())["strings"]
    plain = {re.sub(r"%(?:\d\$)?(?:@|lld)", "%", key): key for key in app}
    problems += [f"not in the list: {key!r} ({file})" for key, file in words.items() if key not in plain]
    problems += [f"no longer used: {plain[key]!r}" for key in plain if key not in words]
    permissions = json.loads((root / "Bookstrata/Resources/InfoPlist.xcstrings").read_text())["strings"]
    project = (root / "Bookstrata.xcodeproj/project.pbxproj").read_text()
    problems += [f"permission text is missing: {key}" for key in set(re.findall(r"INFOPLIST_KEY_(NS\w+UsageDescription)", project)) - set(permissions)]
    for key, entry in {**app, **permissions}.items():
        for language in languages:
            local = entry["localizations"].get(language)
            if not local:
                problems.append(f"{language} is missing: {key!r}")
                continue
            forms = {"other": local} if "stringUnit" in local else local["variations"]["plural"]
            if language == "ar" and "stringUnit" not in local and set(forms) != {"zero", "one", "two", "few", "many", "other"}:
                problems.append(f"ar needs all six counting forms: {key!r}")
            for form, unit in forms.items():
                value = unit["stringUnit"]["value"]
                # "My newest book" needs no number when there is one, and Arabic has a word for two books.
                if form in ("zero", "one", "two") and not places(value):
                    continue
                if not value.strip() or places(value) != places(key):
                    problems.append(f"{language} takes different values: {key!r} -> {value!r}")
                if "|" in key and value.count("|") != key.count("|"):
                    problems.append(f"{language} needs {key.count('|') + 1} parts: {value!r}")
    print("\n".join(problems) or f"{len(words)} sentences, all in {', '.join(languages)}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
