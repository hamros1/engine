"""What every script here needs to write rows for data/look/thing_pieces.txt: pieces as a hand would make them, and what has worn them."""

MARK = "# By village.py"
RED, BLACK, PAPER, GOLD = (0.80, 0.13, 0.10), (0.13, 0.11, 0.17), (0.94, 0.92, 0.90), (0.95, 0.70, 0.25)
STONE, PALE, WOOD, GLOW = (0.52, 0.53, 0.62), (0.68, 0.68, 0.74), (0.22, 0.15, 0.15), (1.00, 0.93, 0.70)
LANTERN, RIB, OUT, STRAW = (1.00, 0.36, 0.16), (0.86, 0.22, 0.20), (0.42, 0.20, 0.17), (0.80, 0.70, 0.46)

rows = []


def text(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, tuple):
        return ", ".join(text(part) for part in value)
    return f"{value:.4g}" if isinstance(value, float) else str(value)


def piece(thing, kind, centre, size, colour, brush=0.0, crook=0.0, chip=0.0, **rest):
    """brush: how strong the strokes are. crook and chip: yards by which it is bent and by which corners are knocked off."""
    number = 1 + sum(row["thing"] == thing for row in rows)
    row = {"thing": thing, "kind": kind, "centre": tuple(map(float, centre)), "size": tuple(map(float, size)), "colour": colour}
    row["seed"] = 1 + (sum(map(ord, thing)) + number * 7) % 251         # by its own thing, so that a change elsewhere does not make it another one
    row.update({name: float(value) for name, value in (("brush", brush), ("crook", crook), ("chip", chip)) if value})
    row.update(rest)
    rows.append(row)


def worn(thing, kind, centre, size, deep):
    """kind: moss, soot, bare or hollow."""
    rows.append({"thing": thing, "kind": kind, "centre": tuple(map(float, centre)), "size": tuple(map(float, size)), "deep": float(deep)})


def write(path):
    old = path.read_text().split("\n" + MARK)[0].rstrip("\n")
    out = [old, "", f"{MARK} in apps/cook/scenery, which writes all rows from here on: things as if made by hand. Ours"]
    count = {}
    for row in rows:
        count[row["thing"]] = count.get(row["thing"], 0) + 1
        out += [f"[{row['thing']}_{count[row['thing']]}]"] + [f"{name} = {text(value)}" for name, value in row.items()] + [""]
    path.write_text("\n".join(out))
    print(len(rows), "rows of", len(count), "things")
