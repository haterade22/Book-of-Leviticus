#!/usr/bin/env python3
"""Tests of tools/boss_table.py: his own name, our full health in that ripple, the medians, and the marks of the page."""
import os
import sqlite3
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import boss_table as bt  # noqa: E402


def wades():
    c = sqlite3.connect(":memory:")
    c.execute("create table wades(id int, maxhp int)")
    c.execute("create table ripples(wade int, ripple int, boss text, din int, combat real, deaths int, started real)")
    c.execute("create table hits(wade int, ripple int, mob text, total int, biggest int)")
    c.executemany("insert into wades values(?,?)", [(1, 1000), (2, 1000), (3, None)])
    c.executemany("insert into ripples values(?,?,?,?,?,?,?)", [
        (1, 5, "the Imp Lord", 4000, 40, 0, 1), (1, 6, None, 9999, 40, 5, 2), (2, 10, "the Imp Lord", 12000, 40, 1, 3), (3, 15, "the Imp Lord", 50, 1, 2, 4),
        (2, 15, "Duke Semiro", 100, 3, 0, 5)])
    c.executemany("insert into hits values(?,?,?,?,?)", [
        (1, 5, "imp lord", 800, 150), (1, 5, "wizened imp mage", 800, 700), (2, 10, "imp lord", 2400, 300), (2, 10, "shadowed wraithlord", 900, 900)])
    return c


def mobs():
    m = sqlite3.connect(":memory:")
    m.execute("create table sources(key text, wade int)")
    m.execute("create table attacks(src text, ripple int, maxhp int)")
    m.execute("insert into sources values('a', 2)")
    m.executemany("insert into attacks values(?,?,?)", [("a", 10, 2000), ("a", 10, 3000), ("a", 10, None), ("a", 11, 9000)])
    return m


class Table(unittest.TestCase):
    def test_the_numbers_of_a_boss(self):
        imp, duke = bt.rows(wades(), mobs())
        self.assertEqual((imp["boss"], imp["ripples"], imp["deaths"], imp["recorded"]), ("the Imp Lord", [5, 10, 15], 3, 1))
        self.assertEqual(imp["known"], {"rate": [10.0], "big": [10.0]}, "ripple 10: 300 a second and a blow of 300, of 3,000: the largest full health of that ripple")
        self.assertEqual(imp["most"], {"rate": [10.0], "big": [15.0]}, "ripple 5 has only the wade's start; wade 3 has no health at all")
        self.assertEqual((imp["share"], imp["big"]), ([20.0, 20.0], 300), "his own rows only: not the imp mage, not the wraithlord")
        self.assertEqual((duke["share"], duke["big"], bt.typical(duke)), ([], None, None), "3 s of combat give no rate")

    def test_a_share_of_the_starts_health_says_at_most(self):
        """Our health grows in a wade: 4,842 at ripple 50 was read as 60% of the 8,038 at the start."""
        self.assertEqual(bt.table(bt.rows(wades(), mobs())).split("\n")[2:],
                         ["| the Imp Lord | 5-15 | 3 (1) | 10.0 | 20% | 300, 10% | 3 |", "| Duke Semiro | 15-15 | 1 (0) | ? | no row | no row | 0 |"])
        self.assertEqual(bt.table(bt.rows(wades())).split("\n")[2], "| the Imp Lord | 5-15 | 3 (0) | at most 20.0 | 20% | 300, at most 30% | 3 |")

    def test_only_the_marked_part_of_the_page_changes(self):
        page = "a\n" + bt.BEGIN + "\nold\n" + bt.END + "\nb\n"
        self.assertEqual(bt.placed(page, "new"), "a\n" + bt.BEGIN + "\nnew\n" + bt.END + "\nb\n")
        self.assertNotIn("\n", bt.placed(page.replace("\n", "\r\n"), "x\ny").replace("\r\n", ""), "one kind of line end")
        self.assertRaises(SystemExit, bt.placed, "a page with no marks", "new")
        with open(bt.PAGE, encoding="utf-8") as f:
            self.assertIn(bt.table([]).split("\n")[0], bt.placed(f.read(), bt.table([])))


if __name__ == "__main__":
    unittest.main()
