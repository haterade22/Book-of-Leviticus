"""tools/food_use.py: the eat lines, the hunger lines and the need of one long wade.

Run: python -B tools/test_food_use.py

The lines are the game's own, from the raw wade records of 2026-12-15 and 2026-12-16 (kb/raw/live/2026-12-16_hunger-lines.txt).
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import food_use as fu  # noqa: E402

LINES = [
    "You eat an arsenic pellet.",
    "You eat a calamine crystal.",
    "You eat a magnesium chip.",
    "You may eat another plant or mineral.",
    "| Hunger  : weak from hunger                   Sobriety : completely sober    |",
    "Your stomach notifies you that it is beginning to feel hungry. Perhaps you should find yourself some food.",
    "Your need for sustenance is becoming serious. You must find food soon or you will begin to suffer harm.",
    "Your legs begin to tremble with weakness and you feel light-headed and dizzy. The thought of food looms foremost in your mind.",
    "Your mental equilibrium is disturbed by overpowering thoughts of food.",
    "You double over in pain as your stomach virtually collapses.",
    "Your legs collapse from under you and consciousness leaves you as you pass out.",
    "| Hunger  : starving to death                  Sobriety : completely sober    |",
    "You quickly devour a small loaf of waybread.",
    "You quickly devour a small loaf of waybread.",
    "You consume a small loaf of waybread leisurely, enjoying every bite.",
    "You eat a small loaf of waybread with gusto.",
    "What do you want to eat?",
    "With primal ferocity, you dig into the corpse of a savage hellcat, sating your appetite with the creature's flesh.",
]


class Classify(unittest.TestCase):
    def test_a_cure_is_no_food(self):
        for line in LINES[:3]:
            self.assertIsNone(fu.classify(line), line)

    def test_the_four_food_lines_and_a_corpse(self):
        self.assertEqual(fu.classify(LINES[12]), "food")
        self.assertEqual(fu.classify(LINES[14]), "food")
        self.assertEqual(fu.classify(LINES[15]), "food")
        self.assertEqual(fu.classify(LINES[17]), "corpse")

    def test_the_hunger_lines_and_the_stat_row(self):
        for line in LINES[5:10]:
            self.assertEqual(fu.classify(line), "hunger", line)
        self.assertEqual(fu.classify(LINES[4]), ("stat", "weak from hunger"))
        self.assertEqual(fu.classify(LINES[10]), "passout")

    def test_the_count(self):
        c = fu.count(LINES)
        self.assertEqual((c["food"], c["corpse"], c["hunger"], c["passout"]), (4, 1, 5, 1))
        self.assertEqual(c["stats"], ["weak from hunger", "starving to death"])


class NoNeed(unittest.TestCase):
    def test_no_need_is_derived(self):
        # Corpses under Obligate Carnivore and food eaten while starving measure no bought food (review 2026-12-16).
        self.assertFalse(hasattr(fu, "need_of"))


if __name__ == "__main__":
    unittest.main()
