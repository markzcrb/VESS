#!/usr/bin/env python3
"""Builds VESS/Resources/usda-sr-legacy.json from USDA's SR Legacy,
Release 28 (ASCII files, public domain).

Download: https://www.ars.usda.gov/ARSUserFiles/80400535/DATA/SR/sr28/dnload/sr28asc.zip
Usage:    scripts/usda-convert.py <unzipped folder> [--check]

Per food, per 100 g: the macros and household portions as before, plus `m`,
the micronutrients in the order of the file's `micros` list (null where USDA
has no value, never 0 for unknown). Values keep 4 significant digits.
`--check` compares the rebuilt macros, names and portions with the current
file and writes nothing.
"""
import json
import math
import pathlib
import sys

OUT = pathlib.Path(__file__).resolve().parent.parent / "VESS/Resources/usda-sr-legacy.json"

# The app's keys (NutrientID raw values) → USDA nutrient IDs, in file order.
# Units as in USDA: g, mg or µg per 100 g.
MICROS = [
    ("monounsaturated_fat", ["645"]),   # g
    ("polyunsaturated_fat", ["646"]),   # g
    ("trans_fat", ["605"]),             # g
    ("cholesterol", ["601"]),           # mg
    ("potassium", ["306"]),             # mg
    ("calcium", ["301"]),               # mg
    ("iron", ["303"]),                  # mg
    ("magnesium", ["304"]),             # mg
    ("zinc", ["309"]),                  # mg
    ("phosphorus", ["305"]),            # mg
    ("selenium", ["317"]),              # µg
    ("copper", ["312"]),                # mg
    ("manganese", ["315"]),             # mg
    ("vitamin_a", ["320"]),             # µg RAE
    ("vitamin_c", ["401"]),             # mg
    ("vitamin_d", ["328"]),             # µg (D2 + D3)
    ("vitamin_e", ["323"]),             # mg alpha-tocopherol
    ("vitamin_k", ["430"]),             # µg phylloquinone
    ("thiamin", ["404"]),               # mg (B1)
    ("riboflavin", ["405"]),            # mg (B2)
    ("niacin", ["406"]),                # mg (B3)
    ("pantothenic_acid", ["410"]),      # mg (B5)
    ("vitamin_b6", ["415"]),            # mg
    ("folate", ["435", "417"]),        # µg; DFE, else total folate
    ("vitamin_b12", ["418"]),           # µg
]
CORE = {"kcal": "208", "p": "203", "c": "205", "f": "204",
        "fib": "291", "sug": "269", "na": "307", "sat": "606"}


# The starter catalog's common foods (StarterCatalog keys) → their USDA
# food, for their vitamins and minerals. Unenriched where the US enriches.
STARTER = {
    "apple": "09003", "banana": "09040", "orange": "09200", "strawberries": "09316", "blueberries": "09050",
    "avocado": "09037", "broccoli": "11090", "carrot": "11124", "spinach": "11457", "tomato": "11529",
    "cucumber": "11205", "potato.boiled": "11365", "sweet-potato.baked": "11508", "rice.white.cooked": "20445",
    "rice.brown.cooked": "20037", "pasta.cooked": "20421", "oats.rolled": "08120", "bread.wholewheat": "18075",
    "chicken-breast.cooked": "05064", "salmon.cooked": "15237", "tuna.canned-water": "15184", "egg.boiled": "01129",
    "beef.ground-85.cooked": "23568", "tofu.firm": "16426", "lentils.cooked": "16070", "chickpeas.cooked": "16057",
    "yogurt.greek-2": "01287", "milk.2": "01079", "cheddar": "01009", "almonds": "12061", "peanut-butter": "16098",
    "olive-oil": "04053", "butter": "01001", "honey": "19296", "dark-chocolate": "19904",
}
STARTER_OUT = OUT.parent / "starter-micros.json"


def rounded(value):
    """4 significant digits, as a short JSON number."""
    if value == 0:
        return 0
    digits = 4 - int(math.floor(math.log10(abs(value)))) - 1
    result = round(value, max(digits, 0))
    return int(result) if float(result).is_integer() else result


def read(folder, name):
    """SR28 ASCII: fields split by ^, text between ~, Latin-1."""
    with open(folder / name, encoding="latin-1") as handle:
        for line in handle:
            yield [field.strip("~") for field in line.rstrip("\r\n").split("^")]


def build(folder):
    names = {row[0]: row[2] for row in read(folder, "FOOD_DES.txt")}
    wanted = set(CORE.values()) | {i for _, ids in MICROS for i in ids}
    amounts = {}
    for row in read(folder, "NUT_DATA.txt"):
        if row[1] in wanted and row[2] != "":
            amounts.setdefault(row[0], {})[row[1]] = float(row[2])
    portions = {}
    for row in sorted(read(folder, "WEIGHT.txt"), key=lambda r: (r[0], int(r[1]))):
        portions.setdefault(row[0], []).append([float(row[4]), f"{row[2]} {row[3]}"])

    foods = {}
    for number, name in names.items():
        values = amounts.get(number, {})
        if "208" not in values:
            continue  # no energy: can't be logged
        food = {"id": number, "name": name}
        for key, nutrient in CORE.items():
            food[key] = values.get(nutrient, 0.0 if key in ("p", "c", "f") else None)
        food["portions"] = portions.get(number, [])
        food["m"] = [next((rounded(values[i]) for i in ids if i in values), None) for _, ids in MICROS]
        foods[number] = food
    return foods


def main():
    new = build(pathlib.Path(sys.argv[1]))
    current = json.loads(OUT.read_text(encoding="utf-8"))
    old = {food["id"]: food for food in current["foods"]}
    keys = ["name", "kcal", "p", "c", "f", "fib", "sug", "na", "sat", "portions"]
    differing = [i for i in old if i not in new or any(old[i].get(k) != new[i].get(k) for k in keys)]
    print(f"foods: {len(old)} now, {len(new)} rebuilt; {len(set(old) - set(new))} not in the CSV; "
          f"{len(differing)} with different macros, names or portions")
    for i in differing[:5]:
        print("  ", i, {k: (old[i].get(k), new.get(i, {}).get(k)) for k in keys if old[i].get(k) != new.get(i, {}).get(k)})
    known = [f for i, f in new.items() if i in old]
    print("coverage:", ", ".join(f"{key} {sum(1 for f in known if f['m'][n] is not None) * 100 // len(known)} %"
                                 for n, (key, _) in enumerate(MICROS)))
    if "--check" in sys.argv:
        return
    # The same foods, order, macros and portions as before; only `m` is added.
    out = {"source": current["source"], "micros": [key for key, _ in MICROS],
           "foods": [{**food, "m": new[food["id"]]["m"]} if food["id"] in new else food for food in current["foods"]]}
    before = OUT.stat().st_size
    OUT.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"size: {before:,} → {OUT.stat().st_size:,} bytes")
    starter = {"source": current["source"], "micros": out["micros"],
               "foods": {key: {"ndb": ndb, "m": new[ndb]["m"]} for key, ndb in STARTER.items()}}
    STARTER_OUT.write_text(json.dumps(starter, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"starter foods: {len(STARTER)}, {STARTER_OUT.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
