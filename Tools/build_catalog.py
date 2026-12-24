#!/usr/bin/env python3
"""Builds Pagepile/Resources/catalog.sqlite, the list of well-known books that ships inside the app.

Reads Open Library's monthly downloads (https://openlibrary.org/developers/dumps) as streams, so the
big files never touch the disk. Books are ranked by how many Open Library readers saved or rated them.

    build_catalog.py OUTPUT.sqlite [--books 200000]
"""
import argparse, collections, gzip, json, os, re, sqlite3, subprocess, sys, time, unicodedata

SOURCE = "https://openlibrary.org/data/ol_dump_{}_latest.txt.gz"
WORK = re.compile(r'"/works/(OL\d+W)"')
ENGLISH = "/languages/eng"


def lines(name):
    """Yields the lines of one download, and fails loudly if it was cut short."""
    started = time.time()
    curl = subprocess.Popen(
        ["curl", "-fsSL", "--retry", "5", "--retry-delay", "20", SOURCE.format(name)], stdout=subprocess.PIPE)
    count = 0
    with gzip.open(curl.stdout, "rt", encoding="utf-8", errors="replace") as file:
        for line in file:
            count += 1
            yield line
    if curl.wait() != 0:
        sys.exit(f"{name}: the download failed")
    print(f"{name}: {count:,} lines in {time.time() - started:.0f} s", flush=True)


def number(key):
    return int(re.sub(r"\D", "", key))


def fold(text):
    text = unicodedata.normalize("NFKD", text).casefold()
    return "".join(c for c in text if c.isalnum())


def isbn13(text):
    digits = re.sub(r"[^0-9X]", "", str(text).upper())
    if len(digits) == 10 and "X" not in digits[:9]:
        if sum((10 - i) * (10 if c == "X" else int(c)) for i, c in enumerate(digits)) % 11:
            return None
        body = "978" + digits[:9]
    elif len(digits) == 13 and digits[:3] in ("978", "979") and "X" not in digits:
        body = digits[:12]
    else:
        return None
    check = (10 - sum(int(c) * (3 if i % 2 else 1) for i, c in enumerate(body)) % 10) % 10
    whole = body + str(check)
    return int(whole) if len(digits) == 10 or whole == digits else None


def latin(text):
    letters = [c for c in text if c.isalpha()]
    return bool(letters) and sum("LATIN" in unicodedata.name(c, "") for c in letters) >= len(letters) * 0.8


def tidy(text):
    text = " ".join(str(text).split()).strip(" /:;,")
    text = re.sub(r"\s*[\(\[][^\)\]]*[\)\]]$", "", text) or text  # "Emma (Penguin Classics)"
    return text[:160]


def popular(limit):
    readers = collections.Counter()
    for name in ("reading-log", "ratings"):
        for line in lines(name):
            key = line.split("\t", 1)[0]
            if key.startswith("/works/"):
                readers[number(key)] += 1
    kept = dict(readers.most_common(limit))
    print(f"{len(readers):,} works have readers; keeping {len(kept):,}, the last with {min(kept.values())}", flush=True)
    return kept


class Work:
    __slots__ = ("title", "authors", "titles", "pages", "isbns")

    def __init__(self):
        self.title, self.authors = "", []
        self.titles, self.pages, self.isbns = collections.Counter(), [], {}


def read_editions(works):
    for line in lines("editions"):
        found = WORK.search(line)
        if not found or (work := works.get(int(found[1][2:-1]))) is None:
            continue
        try:
            edition = json.loads(line.split("\t", 4)[4])
        except (ValueError, IndexError):
            continue
        languages = [l.get("key") for l in edition.get("languages") or [] if isinstance(l, dict)]
        english = ENGLISH in languages
        pages = edition.get("number_of_pages")
        pages = pages if isinstance(pages, int) and 10 <= pages <= 5000 else None
        if (english or not languages) and edition.get("title"):
            work.titles[tidy(edition["title"])] += 3 if english else 1
        if english and pages:
            work.pages.append(pages)
        if english or not languages:
            for text in (edition.get("isbn_13") or []) + (edition.get("isbn_10") or []):
                if (isbn := isbn13(text)) and (pages or isbn not in work.isbns):
                    work.isbns[isbn] = pages


def read_works(works):
    for line in lines("works"):
        parts = line.split("\t", 4)
        if len(parts) < 5 or (work := works.get(number(parts[1]))) is None:
            continue
        data = json.loads(parts[4])
        work.title = tidy(data.get("title") or "")
        for role in data.get("authors") or []:
            author = role.get("author") if isinstance(role, dict) else None
            key = author.get("key") if isinstance(author, dict) else author
            if isinstance(key, str):
                work.authors.append(number(key))


def read_authors(wanted):
    names = {}
    for line in lines("authors"):
        parts = line.split("\t", 4)
        if len(parts) < 5 or (key := number(parts[1])) not in wanted:
            continue
        data = json.loads(parts[4])
        options = [data.get("name"), data.get("personal_name")] + (data.get("alternate_names") or [])
        name = next((o for o in options if isinstance(o, str) and latin(o)), None)
        if name:
            name = " ".join(name.split())
            if name.count(",") == 1:  # "Austen, Jane"
                last, first = (p.strip() for p in name.split(","))
                if first and first.lower().strip(".") not in ("jr", "sr", "inc", "ltd", "phd", "md", "iii", "ii"):
                    name = f"{first} {last}"
            names[key] = name[:80]
    return names


def choose_title(work):
    """The work's own title when English editions use it, otherwise the title most of them use."""
    if not work.titles:
        return None
    if work.title and any(fold(t) == fold(work.title) for t in work.titles):
        return work.title
    return work.titles.most_common(1)[0][0]


def searchable(text):
    """What the search index sees: "Handmaid's" as "Handmaids", and "J. K. Rowling" also as "JK"."""
    text = re.sub("['’‘]", "", text)
    initials = re.findall(r"(?:\b\w\b[. ]*){2,}", text)
    return " ".join([text] + [re.sub(r"\W", "", run) for run in initials])


def median(values):
    return sorted(values)[len(values) // 2] if values else None


def write(path, readers, works, names):
    if os.path.exists(path):
        os.remove(path)
    db = sqlite3.connect(path)
    db.executescript("""
        PRAGMA page_size = 4096;
        CREATE TABLE books(id INTEGER PRIMARY KEY, title TEXT NOT NULL, author TEXT NOT NULL, pages INTEGER, rank INTEGER NOT NULL);
        CREATE VIRTUAL TABLE search USING fts5(title, author, content='', detail=none, columnsize=0, tokenize="unicode61 remove_diacritics 2");
        CREATE TABLE isbns(isbn INTEGER PRIMARY KEY, book INTEGER NOT NULL, pages INTEGER);
    """)
    books, seen, taken = 0, {}, set()
    for key in sorted(readers, key=lambda k: (-readers[k], k)):
        work = works[key]
        title = choose_title(work)
        author = next((names[a] for a in work.authors if a in names), None)
        if not title or not author or not latin(title) and not any(c.isdigit() for c in title):
            continue
        same = (fold(title), fold(author))
        book = seen.get(same)
        typical = median(work.pages)
        if book is None:
            books += 1
            book = seen[same] = books
            db.execute("INSERT INTO books VALUES(?,?,?,?,?)", (book, title, author, typical, book))
            db.execute("INSERT INTO search(rowid, title, author) VALUES(?,?,?)", (book, searchable(title), searchable(author)))
        # An edition's own page count is only kept when it differs from the usual one.
        for isbn, pages in work.isbns.items():
            if isbn not in taken:
                taken.add(isbn)
                db.execute("INSERT INTO isbns VALUES(?,?,?)", (isbn, book, None if pages == typical else pages))
    db.execute("INSERT INTO search(search) VALUES('optimize')")
    db.commit()
    db.execute("VACUUM")
    db.close()
    print(f"{books:,} books, {len(taken):,} barcodes, {os.path.getsize(path) / 1e6:.1f} MB")


def main():
    options = argparse.ArgumentParser()
    options.add_argument("output")
    options.add_argument("--books", type=int, default=200_000)
    options = options.parse_args()
    readers = popular(options.books)
    works = {key: Work() for key in readers}
    read_works(works)
    names = read_authors({a for w in works.values() for a in w.authors})
    read_editions(works)
    write(options.output, readers, works, names)


if __name__ == "__main__":
    main()
