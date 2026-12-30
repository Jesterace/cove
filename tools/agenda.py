#!/usr/bin/env python3
"""Reads the calendar links saved in the island's settings and prints the events as JSON.

usage: agenda.py <md5 of the links> [md5 of the last output]

The links work like passwords, so they are never passed as an argument or printed: this script takes them
from Plasma's own settings file, and the md5 only tells it which settings to wait for.
"""
import datetime as dt
import gzip, hashlib, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path
from zoneinfo import ZoneInfo

from rrule import rrulestr

HOME = Path.home()
SETTINGS = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "plasma-org.kde.plasma.desktop-appletsrc"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "cove" / "calendars"
WIDGET = "io.github.jesterace.cove.center"
PAST, FUTURE = dt.timedelta(days=100), dt.timedelta(days=400)
MAX_BYTES = 40_000_000
UTC = dt.timezone.utc


# ------------------------------------------------------------------ settings
def saved_links(wanted):
    """The links whose md5 is wanted. Plasma can take a few seconds to write new settings."""
    for attempt in range(16):
        try:
            groups, name = {}, ""
            for line in SETTINGS.read_text(encoding="utf-8").splitlines():
                if line.startswith("["):
                    name = line
                elif "=" in line:
                    key, value = line.split("=", 1)
                    groups.setdefault(name, {})[key] = value
            for name, group in groups.items():
                if group.get("plugin") == WIDGET:
                    links = groups.get(name + "[Configuration][General]", {}).get("calendars", "")
                    if hashlib.md5(links.encode()).hexdigest() == wanted:
                        return links.split()
        except OSError:
            pass
        time.sleep(1)
    raise RuntimeError("settings")


# ------------------------------------------------------------------ download
class HttpsOnly(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith("https://"):
            raise urllib.error.URLError("not https")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def download(link):
    """Returns (text, problem). Falls back to the last good copy when the network is down."""
    CACHE.mkdir(parents=True, exist_ok=True, mode=0o700)
    copy = CACHE / (hashlib.sha256(link.encode()).hexdigest()[:24] + ".ics")
    problem = ""
    try:
        if not link.startswith("https://"):
            raise ValueError
        request = urllib.request.Request(link, headers={"User-Agent": "cove-calendar", "Accept-Encoding": "gzip"})
        with urllib.request.build_opener(HttpsOnly).open(request, timeout=20) as answer:
            data = answer.read(MAX_BYTES + 1)
            if answer.headers.get("Content-Encoding") == "gzip":
                import io
                data = gzip.GzipFile(fileobj=io.BytesIO(data)).read(MAX_BYTES + 1)
        if len(data) > MAX_BYTES or b"BEGIN:VCALENDAR" not in data[:2000]:
            raise ValueError
        new = copy.with_suffix(".new")
        with open(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "wb") as f:
            f.write(data)
        new.replace(copy)
        return data.decode("utf-8", "replace"), ""
    except urllib.error.HTTPError as e:
        problem = "link" if e.code in (400, 401, 403, 404, 410) else "network"
    except ValueError:
        problem = "link"
    except Exception:
        problem = "network"
    if problem == "link":
        copy.unlink(missing_ok=True)  # the link was reset or is wrong, so its events go too
    try:
        return copy.read_text(encoding="utf-8", errors="replace"), problem
    except OSError:
        return "", problem


# ------------------------------------------------------------------ iCalendar
LINE = re.compile(r'([A-Za-z0-9-]+)((?:;[A-Za-z0-9-]+=(?:"[^"]*"|[^";:])*)*):(.*)', re.S)
PARAM = re.compile(r';([A-Za-z0-9-]+)=("[^"]*"|[^";:]*)')
LENGTH = re.compile(r"([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$")


def parse(text):
    """Returns the calendar's own properties and a list of events: {NAME: [(params, value), ...]}."""
    head, events, event, depth = {}, [], None, []
    for raw in re.sub(r"\r?\n[ \t]", "", text).splitlines():
        m = LINE.match(raw)
        if not m:
            continue
        name, value = m[1].upper(), m[3]
        if name == "BEGIN":
            depth.append(value.upper())
            if value.upper() == "VEVENT":
                event = {}
        elif name == "END":
            if depth:
                depth.pop()
            if value.upper() == "VEVENT" and event is not None:
                events.append(event)
                event = None
        elif event is not None and depth[-1:] == ["VEVENT"]:
            params = {k.upper(): v.strip('"') for k, v in PARAM.findall(m[2])}
            event.setdefault(name, []).append((params, value))
        elif depth == ["VCALENDAR"]:
            head.setdefault(name, value)
    return head, events


def words(value):
    return re.sub(r"\\(.)", lambda m: "\n" if m[1] in "nN" else m[1], value).strip()


def zone(name, fallback):
    try:
        return ZoneInfo(name) if name else fallback
    except Exception:
        return fallback


def computer_zone():
    try:
        with open("/etc/localtime", "rb") as f:
            return ZoneInfo.from_file(f)
    except (OSError, ValueError):
        return dt.datetime.now().astimezone().tzinfo


def moment(params, value, fallback):
    """A date for all-day values, else a datetime with its zone."""
    value = value.strip()
    if params.get("VALUE") == "DATE" or len(value) == 8:
        return dt.datetime.strptime(value[:8], "%Y%m%d").date()
    when = dt.datetime.strptime(value[:15], "%Y%m%dT%H%M%S")
    return when.replace(tzinfo=UTC if value.endswith("Z") else zone(params.get("TZID"), fallback))


def moments(event, name, fallback):
    for params, value in event.get(name, []):
        for part in value.split(","):
            try:
                yield moment(params, part.split("/")[0], fallback)
            except ValueError:
                pass


def key(when):
    """Same for the same occurrence, however its zone is written."""
    return when if not isinstance(when, dt.datetime) else when.astimezone(UTC)


def starts(event, first, low, high):
    """All start times of an event between low and high (naive, in the event's own zone)."""
    timed = isinstance(first, dt.datetime)
    tz = first.tzinfo if timed else None
    base = first.replace(tzinfo=None) if timed else dt.datetime.combine(first, dt.time())
    found = {base}
    for _, text in event.get("RRULE", []):
        until = re.search(r"UNTIL=(\d{8})(T\d{6})?(Z)?", text, re.I)
        rule = rrulestr(re.sub(r";?UNTIL=[^;]*", "", text, flags=re.I).strip(";"), dtstart=base)
        if until:
            end = dt.datetime.strptime(until[1] + (until[2] or "T235959"), "%Y%m%dT%H%M%S")
            if until[3] and until[2] and timed:
                end = end.replace(tzinfo=UTC).astimezone(tz).replace(tzinfo=None)
            rule = rule.replace(until=end)
        found.update(rule.between(low, high, inc=True))
    result = {d.replace(tzinfo=tz) if timed else d.date() for d in found}
    result.update(d for d in moments(event, "RDATE", tz) if isinstance(d, dt.datetime) == timed)
    return result


def occurrences(text, owner, now):
    """Yields (start, end, event), where start and end are dates or datetimes."""
    head, events = parse(text)
    local = zone(head.get("X-WR-TIMEZONE", "").strip(), computer_zone())
    low, high = now - PAST, now + FUTURE
    moved = {}
    for event in events:
        for when in moments(event, "RECURRENCE-ID", local):
            moved.setdefault(event.get("UID", [({}, "")])[0][1], set()).add(key(when))

    for event in events:
        try:
            if event.get("STATUS", [({}, "")])[0][1].strip().upper() == "CANCELLED":
                continue
            if any(p.get("PARTSTAT", "").upper() == "DECLINED" and v.lower().endswith(":" + owner.lower()) for p, v in event.get("ATTENDEE", [])):
                continue
            first = moment(*event["DTSTART"][0], local)
            timed = isinstance(first, dt.datetime)
            length = dt.timedelta() if timed else dt.timedelta(days=1)
            if "DTEND" in event:
                last = moment(*event["DTEND"][0], local)
                if timed and last.tzinfo != first.tzinfo:
                    last = last.astimezone(first.tzinfo)
                # Clock time, so an evening that ends at 01:00 still does when the clocks change.
                length = max(length * 0, last.replace(tzinfo=None) - first.replace(tzinfo=None) if timed else last - first)
                if not timed:
                    length = max(length, dt.timedelta(days=1))
            elif "DURATION" in event and (m := LENGTH.match(event["DURATION"][0][1].strip())):
                w, d, h, mi, s = (int(x or 0) for x in m.groups()[1:])
                length = dt.timedelta(weeks=w, days=d, hours=h, minutes=mi, seconds=s)
            single = "RECURRENCE-ID" in event
            skip = set() if single else {key(d) for d in moments(event, "EXDATE", first.tzinfo if timed else local)}
            if not single:
                skip |= moved.get(event.get("UID", [({}, "")])[0][1], set())
            for start in {first} if single else starts(event, first, low - length, high):
                if key(start) in skip:
                    continue
                begin = start.astimezone(UTC) if timed else start
                end = (start + length).astimezone(UTC) if timed else start + length  # adds clock time
                edge = (lambda d: d) if timed else (lambda d: dt.datetime.combine(d, dt.time(), UTC))
                if edge(end) >= low.replace(tzinfo=UTC) and edge(begin) <= high.replace(tzinfo=UTC):
                    yield begin, end, event
        except Exception:
            continue  # one odd event should not hide the others


def stamp(when):
    """Milliseconds for timed events, a plain date for all-day ones."""
    return int(when.timestamp() * 1000) if isinstance(when, dt.datetime) else when.isoformat()


def main():
    now = dt.datetime.now(UTC).replace(tzinfo=None)
    calendars, events = [], []
    try:
        links = saved_links(sys.argv[1])
    except RuntimeError:
        print(json.dumps({"problem": "settings", "calendars": [], "events": []}))
        return
    keep = set()
    for number, link in enumerate(links):
        keep.add(hashlib.sha256(link.encode()).hexdigest()[:24] + ".ics")
        text, problem = download(link)
        owner = urllib.parse.unquote((re.search(r"/ical/([^/]+)/", link) or ["", ""])[1])
        name = words(parse(text)[0].get("X-WR-CALNAME", "")) if text else ""
        calendars.append({"name": name if name != owner else "", "problem": problem})
        for start, end, event in occurrences(text, owner, now) if text else ():
            get = lambda k: words(event[k][0][1]) if k in event else ""
            events.append({"start": stamp(start), "end": stamp(end), "title": get("SUMMARY")[:200], "place": get("LOCATION")[:200].split("\n")[0], "calendar": number})
    if CACHE.is_dir():
        for old in CACHE.iterdir():
            if old.name not in keep:
                old.unlink(missing_ok=True)  # calendars that were taken out of the settings
    events.sort(key=lambda e: (isinstance(e["start"], int), e["start"], e["title"]))
    out = json.dumps({"problem": "", "calendars": calendars, "events": events}, ensure_ascii=False, separators=(",", ":"))
    mark = hashlib.md5(out.encode()).hexdigest()
    print("same" if sys.argv[2:] == [mark] else mark + "\n" + out)


if __name__ == "__main__":
    main()
