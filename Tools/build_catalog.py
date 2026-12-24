#!/usr/bin/env python3
"""Builds Bookstrata/Resources/catalog.sqlite, the list of well-known books that ships inside the app.

Reads Open Library's monthly downloads (https://openlibrary.org/developers/dumps) as streams, so the
big files never touch the disk. Books are ranked by how many Open Library readers saved or rated them.

    build_catalog.py OUTPUT.sqlite [--books 200000]     download and build (about an hour)
    build_catalog.py OUTPUT.sqlite --from raw.json.gz   build again from the kept raw data (a minute)

The first form leaves raw.json.gz next to the output, so the rules below can change without downloading.
"""
import argparse, collections, concurrent.futures, gzip, io, json, os, re, sqlite3, subprocess, sys, time, unicodedata

SOURCE = "https://openlibrary.org/data/ol_dump_{}_latest.txt.gz"
WORK = re.compile(r'"/works/(OL\d+W)"')
ENGLISH = "/languages/eng"


PART = 32 << 20


def curl(*more):
    # A download slower than 50 KB a second for a minute counts as stuck, and is tried again.
    return subprocess.run(["curl", "-fsSL", "--speed-limit", "50000", "--speed-time", "60", *more], capture_output=True)


def part(url, first, last):
    """One piece of a file. Only this piece is fetched again when the connection drops."""
    for wait in (5, 15, 30, 60, 120, 240, 0):
        got = curl("-r", f"{first}-{last}", url)
        if got.returncode == 0 and len(got.stdout) == last - first + 1:
            return got.stdout
        time.sleep(wait)
    raise SystemExit(f"{url}: the download failed at byte {first:,}: {got.stderr.decode().strip()}")


class Download(io.RawIOBase):
    """Reads a big file in order, fetching the next few pieces ahead of time."""

    def __init__(self, url):
        for wait in (5, 30, 120, 0):
            head = curl("-I", "-w", "\n%{url_effective}", url)
            sizes = re.findall(rb"(?im)^content-length: *(\d+)", head.stdout)
            if head.returncode == 0 and sizes and int(sizes[-1]):
                break
            time.sleep(wait)
        else:
            raise SystemExit(f"{url}: can't be reached")
        # The month's own address, so a new month can't start halfway through.
        self.url, self.size = head.stdout.decode().rsplit("\n", 1)[1], int(sizes[-1])
        self.pool = concurrent.futures.ThreadPoolExecutor(4)
        self.next, self.waiting, self.now = 0, collections.deque(), memoryview(b"")

    def readable(self):
        return True

    def readinto(self, buffer):
        if not self.now:
            while self.next < self.size and len(self.waiting) < 5:
                last = min(self.next + PART, self.size) - 1
                self.waiting.append(self.pool.submit(part, self.url, self.next, last))
                self.next = last + 1
            if not self.waiting:
                return 0
            self.now = memoryview(self.waiting.popleft().result())
        count = min(len(buffer), len(self.now))
        buffer[:count] = self.now[:count]
        self.now = self.now[count:]
        return count


def lines(name):
    """Yields the lines of one download, and says every five minutes how far it is."""
    started = said = time.time()
    count = 0
    download = Download(SOURCE.format(name))
    print(f"{name}: {download.size / 1e9:.2f} GB from {download.url}", flush=True)
    with gzip.open(io.BufferedReader(download, 1 << 20), "rt", encoding="utf-8", errors="replace") as file:
        for line in file:
            count += 1
            if count % 100_000 == 0 and time.time() - said > 300:
                said = time.time()
                print(f"{name}: {download.next / download.size:.0%} after {said - started:.0f} s", flush=True)
            yield line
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


SMALL = {"And", "Of", "The", "In", "To", "For", "With", "From", "On", "By", "As", "At", "Into", "Or"}


def small_words(title):
    """"Pride And Prejudice" becomes "Pride and Prejudice". First and last words, and words that start a new part, stay as they are."""
    words = title.split(" ")
    # In a long title an "A" usually starts a subtitle whose colon got lost.
    small = SMALL | {"A", "An"} if len(title) < 50 else SMALL
    for at in range(1, len(words) - 1):
        if words[at] in small and words[at - 1][-1:].isalnum():
            words[at] = words[at].lower()
    return " ".join(words)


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


# Summaries and bundles that other sellers name after a famous book.
JUNK = re.compile(r"(?i)^(summary\b|summaries\b|paperback - |companion workbook|reading log of|workbook for|study guide)|\bcollection set\b|\bbooks? set\b")


class Work:
    __slots__ = ("title", "authors", "titles", "pages", "isbns")

    def __init__(self):
        self.title, self.authors = "", []
        self.titles, self.pages, self.isbns = collections.Counter(), [], {}


def read_editions(keys):
    works = {key: Work() for key in keys}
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
        if pages and (english or not languages):
            work.pages.append(pages)
        if english or not languages:
            for text in (edition.get("isbn_13") or []) + (edition.get("isbn_10") or []):
                if (isbn := isbn13(text)) and (pages or isbn not in work.isbns):
                    work.isbns[isbn] = pages
    return works


def read_works(keys):
    works = {key: Work() for key in keys}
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
    return works


def author_name(own, others):
    """The author's own name in Latin letters, or the plainest other spelling: "Fyodor Dostoyevsky"."""
    own = [n for n in own if isinstance(n, str) and latin(n)]
    others = [n for n in others if isinstance(n, str) and latin(n)]
    if not own and not others:
        return None
    name = " ".join((own or sorted(others, key=lambda n: (not n.isascii(), "," in n, "." in n)))[0].split())
    if name.count(",") == 1:  # "Austen, Jane"
        last, first = (p.strip() for p in name.split(","))
        if first and first.lower().strip(".") not in ("jr", "sr", "inc", "ltd", "phd", "md", "iii", "ii"):
            name = f"{first} {last}"
    if re.search(r"[^\W\d_]{3,}\.$", name):  # "Homer."
        name = name[:-1]
    return name[:80]


def read_authors(wanted):
    names = {}
    for line in lines("authors"):
        parts = line.split("\t", 4)
        if len(parts) < 5 or (key := number(parts[1])) not in wanted:
            continue
        data = json.loads(parts[4])
        name = author_name([data.get("name"), data.get("personal_name")], data.get("alternate_names") or [])
        if name:
            names[key] = name
    return names


def choose_titles(work):
    """The title to show, then up to three others the book is also sold under.

    The work's own title wins when English editions use it, otherwise the one most of them use.
    """
    titles = collections.Counter({t: n for t, n in work.titles.items() if latin(t) or t[:1].isdigit()})
    if not titles:
        return []
    groups = collections.defaultdict(collections.Counter)
    for title, count in titles.items():
        groups[fold(title)][title] += count
    order = sorted(groups, key=lambda f: -sum(groups[f].values()))
    if fold(work.title) in groups:
        order.remove(fold(work.title))
        order.insert(0, fold(work.title))
    # "The Girl on the Train" over "The girl on the train" and "THE GIRL ON THE TRAIN".
    best = lambda group: max(group, key=lambda t: (not t.isupper(), sum(w[:1].isupper() for w in t.split()), group[t]))
    return [best(groups[f]) for f in order[:4]]


def searchable(text):
    """What the search index sees: "Handmaid's" as "Handmaids", and "J. K. Rowling" also as "JK"."""
    text = re.sub("['’‘]", "", text).replace("&", " and ")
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
        titles = choose_titles(work)
        author = next((names[a] for a in work.authors if a in names), None)
        if not titles or not author or JUNK.search(titles[0]):
            continue
        title = small_words(titles[0])
        same = (fold(title), fold(author))
        book = seen.get(same)
        typical = median(work.pages)
        if book is None:
            books += 1
            book = seen[same] = books
            db.execute("INSERT INTO books VALUES(?,?,?,?,?)", (book, title, author, typical, book))
            db.execute("INSERT INTO search(rowid, title, author) VALUES(?,?,?)", (book, " ".join(map(searchable, titles)), searchable(author)))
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


def gather(limit):
    """Everything worth keeping from the downloads. The two biggest are read side by side."""
    readers = popular(limit)
    with concurrent.futures.ProcessPoolExecutor(1) as pool:
        editions = pool.submit(read_editions, readers)
        works = read_works(readers)
        names = read_authors({a for w in works.values() for a in w.authors})
        for key, work in editions.result().items():
            work.title, work.authors = works[key].title, works[key].authors
            works[key] = work
    return readers, works, names


def keep(path, readers, works, names):
    rows = [[k, n, works[k].title, works[k].authors, works[k].titles, works[k].pages, works[k].isbns] for k, n in readers.items()]
    with gzip.open(path, "wt") as file:
        json.dump({"works": rows, "names": names}, file, ensure_ascii=False, separators=(",", ":"))


def kept(path):
    with gzip.open(path, "rt") as file:
        data = json.load(file)
    readers, works = {}, {}
    for key, count, title, authors, titles, pages, isbns in data["works"]:
        work = works[key] = Work()
        readers[key] = count
        work.title, work.authors, work.titles, work.pages = title, authors, collections.Counter(titles), pages
        work.isbns = {int(isbn): pages for isbn, pages in isbns.items()}
    return readers, works, {int(key): name for key, name in data["names"].items()}


def main():
    options = argparse.ArgumentParser()
    options.add_argument("output")
    options.add_argument("--books", type=int, default=200_000)
    options.add_argument("--from", dest="raw")
    options = options.parse_args()
    if options.raw:
        found = kept(options.raw)
    else:
        found = gather(options.books)
        keep(os.path.join(os.path.dirname(options.output) or ".", "raw.json.gz"), *found)
    write(options.output, *found)


if __name__ == "__main__":
    main()
