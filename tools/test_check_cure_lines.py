#!/usr/bin/env python3
"""Tests for tools/check_cure_lines.py: two live triggers that charge one cure line fail the gate; an AND trigger,
an off trigger and a proof-only erase do not.

    python -B tools/test_check_cure_lines.py
"""
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_cure_lines as C  # noqa: E402

GROUPS = """- name: Herbs
  isActive: 'yes'
- name: Off
  isActive: 'no'
"""


def trig(folder, pattern, body, active="yes", multiline="no", extra=""):
    return f"""--[[mudlet
type: trigger
name: T
hierarchy:
- {folder}
attributes:
  isActive: '{active}'
  isMultiline: '{multiline}'
patterns:
- pattern: {pattern}
  type: 1
{extra}]]--
{body}
"""


class Gate(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="cure-lines-")
        self.trig = os.path.join(self.root, "src_new", "triggers")
        os.makedirs(self.trig)
        with open(os.path.join(self.trig, "_groups.yaml"), "w") as f:
            f.write(GROUPS)

    def tearDown(self):
        shutil.rmtree(self.root, ignore_errors=True)

    def put(self, name, text):
        with open(os.path.join(self.trig, name), "w") as f:
            f.write(text)

    def dups(self):
        return C.duplicates(C.scan(self.trig, self.root))

    def test_the_real_tree_is_clean(self):
        self.assertEqual(C.duplicates(C.scan()), {})

    def test_two_charges_on_one_eat_fail(self):
        # The review case: an eat branched by one trigger, and slickness erased by another on the same eat.
        self.put("a.lua", trig("Herbs", r"^(\w+) eats a (magnesium chip|bloodroot leaf)\.$", 'onHerbCureV3("bloodroot")'))
        self.put("b.lua", trig("Herbs", r"^(\w+) eats a magnesium chip\.$", 'erAff("anorexia")\nerAff("slickness")'))
        d = self.dups()
        self.assertIn("Agathon eats a magnesium chip.", d)
        self.assertNotIn("Agathon eats a bloodroot leaf.", d)

    def test_an_and_trigger_an_off_trigger_and_a_proof_are_not_a_second_charge(self):
        self.put("a.lua", trig("Herbs", r"^(\w+) eats a magnesium chip\.$", 'onHerbCureV3("bloodroot")'))
        self.put("b.lua", trig("Herbs", r"^(\w+) eats a magnesium chip\.$", 'erAff("slickness")', multiline="yes"))
        self.put("c.lua", trig("Off", r"^(\w+) eats a magnesium chip\.$", 'erAff("paralysis")'))
        self.put("d.lua", trig("Herbs", r"^(\w+) eats a magnesium chip\.$", 'erAff("anorexia") -- the eat\'s proof'))
        self.put("e.lua", trig("Herbs", "(.*)", 'erAff("paralysis")'))      # a catch-all is no handler
        self.assertEqual(self.dups(), {})


if __name__ == "__main__":
    unittest.main()
