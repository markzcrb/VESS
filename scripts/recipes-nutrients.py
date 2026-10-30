#!/usr/bin/env python3
"""Adds per-serving vitamins, minerals and the other fats to every recipe in
VESS/Resources/recipes.json, from its ingredients and the bundled USDA data
(run scripts/usda-convert.py first).

The rule is RecipeNutritionCalculator's (RecipeRulesTests checks that the
two agree): Σ(per100 × grams / 100) / servings over the ingredients that
know a nutrient; if some don't (label values without it, no grams), the
nutrient is listed in `microsPartial`; if none do, it's left out, never 0.
Macros are not touched.

Usage: scripts/recipes-nutrients.py
"""
import json
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "VESS/Resources"


def rounded(value):
    """4 significant digits."""
    if value == 0:
        return 0
    digits = 4 - int(math.floor(math.log10(abs(value)))) - 1
    return round(value, max(digits, 0))


def main():
    usda = json.loads((ROOT / "usda-sr-legacy.json").read_text(encoding="utf-8"))
    keys = usda["micros"]
    micros = {food["id"]: food.get("m") or [None] * len(keys) for food in usda["foods"]}
    path = ROOT / "recipes.json"
    recipes = json.loads(path.read_text(encoding="utf-8"))
    # Saturated fat keeps its own (stricter) rule in the macros.
    wanted = [(n, key) for n, key in enumerate(keys) if key != "saturated_fat"]
    for recipe in recipes:
        sums, counts = {}, {}
        for ingredient in recipe["ingredients"]:
            grams = ingredient.get("grams")
            values = micros.get(ingredient.get("ndb") or "")
            if grams is None or values is None:
                continue
            for n, key in wanted:
                if values[n] is not None:
                    sums[key] = sums.get(key, 0) + values[n] * grams / 100
                    counts[key] = counts.get(key, 0) + 1
        servings = max(recipe.get("servings") or 1, 1)
        nutrition = recipe["nutritionPerServing"]
        nutrition["micros"] = {key: rounded(sums[key] / servings) for _, key in wanted if key in sums}
        nutrition["microsPartial"] = [key for _, key in wanted if key in sums and counts[key] < len(recipe["ingredients"])]
    path.write_text(json.dumps(recipes, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    known = sum(len(r["nutritionPerServing"]["micros"]) for r in recipes)
    partial = sum(len(r["nutritionPerServing"]["microsPartial"]) for r in recipes)
    print(f"{len(recipes)} recipes; {known} nutrient values, {partial} of them partial")


if __name__ == "__main__":
    main()
