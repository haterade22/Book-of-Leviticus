"""Tests for tools/kb_help.py: filing HELP scrolls, the change report, presence data, the index gate.

The capture text is the shape of the game's answers of 2026-12-15 (shortened).

    python -B tools/test_kb_help.py
"""
import io
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_help as kh  # noqa: E402


def block(cmd, body, stamp="2026-12-15T11:00:00Z", extra=""):
    return f"##### KBCAPTURE {stamp} | {cmd}{extra}\r\n" + body.replace("\n", "\r\n") + "\r\n##### END\r\n"


QUEUE = "4.6.1 Queueing\n\n       PREV |        | NEXT\n        4.6 | X      | 4.7\n\nText with trailing space. \nSecond line.\n"
MULTI = ("There are multiple matches, please choose one to view:\n  1) [13.7.8   ] > curingsystem\n   Title: Server\n\n"
         "  2) [13.7.8   ] > CuringScenarios\n   Title: Scenarios\n\nSpecify which row you want to see.\n")
SERVER = "13.7.8 Server\n\nA\nB\nC\n"
SCEN = "13.7.8 Scenarios\n\nD\nE\nF\n"


class Run:
    def __init__(self, test):
        self.dir = tempfile.TemporaryDirectory()
        test.addCleanup(self.dir.cleanup)
        self.raw = os.path.join(self.dir.name, "raw")
        self.man = os.path.join(self.raw, "_manifest.json")
        self.lines = []

    def imp(self, text, **kw):
        return kh.run_import(text, raw=self.raw, manifest_path=self.man, out=self.lines.append, **kw)

    def read(self, name):
        with open(os.path.join(self.raw, name), "rb") as fh:
            return fh.read()


class FilingTests(unittest.TestCase):
    def test_number_and_title_come_from_the_answer_not_the_command(self):
        r = Run(self)
        res = r.imp(block("help riding", "9.17 RIDING\n\na\nb\nc\n") + block("help excision", "9.17 Excision\n\nd\ne\nf\n"))
        self.assertEqual(sorted(res["new"]), ["9.17_excision.txt", "9.17_riding.txt"])

    def test_text_is_verbatim_crlf_and_keeps_trailing_space(self):
        r = Run(self)
        r.imp(block("help 4.6.1", QUEUE))
        data = r.read("4.6.1_queueing.txt")
        self.assertIn(b"Text with trailing space. \r\n", data)
        self.assertNotIn(b"\n\n", data.replace(b"\r\n", b""))
        self.assertTrue(data.startswith(b"4.6.1 Queueing\r\n"))

    def test_skips_are_counted_and_multi_list_names_unfiled_scrolls(self):
        r = Run(self)
        res = r.imp(block("help 13.7.8", MULTI) + block("help 99", 'No match found for "99", trying a search...\nSearch results for "99":\n   No matches found.\n')
                    + block("help 8.2.16", "A large, burly mhun saunters in.\n") + block("help x", "\n")
                    + block("help curingsystem", SERVER))
        c = res["counts"]
        self.assertEqual((c["multi"], c["nomatch"], c["stray"], c["empty"]), (1, 1, 1, 1))
        self.assertEqual(res["new"], ["13.7.8_server.txt"])
        self.assertTrue(any("Scenarios" in n and "help CuringScenarios" in n for n in res["notes"]), res["notes"])

    def test_two_scrolls_one_number_are_both_kept(self):
        r = Run(self)
        res = r.imp(block("help curingsystem", SERVER) + block("help curingscenarios", SCEN))
        self.assertEqual(sorted(res["new"]), ["13.7.8_scenarios.txt", "13.7.8_server.txt"])

    def test_duplicate_capture_keeps_newest_and_a_timeout_never_wins(self):
        r = Run(self)
        full = "5.1 Thing\n\na\nb\nc\n"
        res = r.imp(block("help 5.1", full, "2026-12-15T11:00:00Z")
                    + block("help 5.1", "5.1 Thing\n\na\n", "2026-12-15T11:01:00Z", " | TIMEOUT"))
        self.assertEqual(res["counts"]["duplicate"], 1)
        self.assertIn(b"c\r\n", r.read("5.1_thing.txt"))
        r2 = Run(self)
        r2.imp(block("help 5.1", full, "2026-12-15T11:00:00Z") + block("help 5.1", "5.1 Thing\n\na\nb\nz\n", "2026-12-15T11:01:00Z"))
        self.assertIn(b"z\r\n", r2.read("5.1_thing.txt"))

    def test_presence_is_replaced_but_an_example_in_a_rule_stays(self):
        body = ("4.25 Joining\n\nrule text\n\n...\n [CURRENTLY IN THE REALM]\nAble to induct new citizens: Zelmo\n...\n\n"
                "The Virtuosi\n\n                    [CURRENTLY IN THE REALM]\n        Able to induct: Meelg, Enihs\n\nend\n")
        lines, n = kh.strip_presence(body.split("\n"))
        text = "\n".join(lines)
        self.assertEqual(n, 1)
        self.assertIn("Zelmo", text)
        self.assertNotIn("Meelg", text)
        self.assertEqual(text.count(kh.PRESENCE_MARKER), 1)

    def test_pager_lines_are_not_part_of_the_answer(self):
        r = Run(self)
        r.imp(block("help 5.2", "5.2 Paged\n\na\n[Type MORE if you wish to continue reading. (14% shown)]\nb\nc\n"))
        self.assertNotIn(b"MORE", r.read("5.2_paged.txt"))


class ChangeTests(unittest.TestCase):
    def test_changed_words_are_reported_layout_alone_is_not_a_change(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Thing\n\nHypochondria:  Kelp  Aurum\nsecond\nline\n"))
        res = r.imp(block("help 5.1", "5.1 Thing\n\nHypochondria:  Lobelia  Argentum\nsecond\nline\n", "2026-12-16T09:00:00Z"))
        self.assertEqual(res["changed"], ["5.1_thing@2026-12-16.txt"])
        self.assertTrue(any("[Kelp Aurum] -> [Lobelia Argentum]" in l for l in r.lines), r.lines)
        res = r.imp(block("help 5.1", "5.1 Thing\n\nHypochondria:  Lobelia\nArgentum second\nline\n\n       PREV | a | NEXT\n  5.0 | b | 5.2\n", "2026-12-17T09:00:00Z"))
        self.assertEqual((res["changed"], res["whitespace"]), ([], ["5.1_thing@2026-12-16.txt"]))

    def test_missing_scroll_is_reported_and_never_deleted(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\n") + block("help 5.2", "5.2 Other\n\na\nb\nc\n"))
        res = r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\n", "2026-12-16T09:00:00Z"))
        self.assertEqual(res["missing"], ["5.2_other.txt"])
        self.assertTrue(os.path.isfile(os.path.join(r.raw, "5.2_other.txt")))
        self.assertTrue(any("NOT IN THIS CAPTURE" in l for l in r.lines))

    def test_older_capture_does_not_replace_a_newer_file(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Thing\n\nnew\nb\nc\n", "2026-12-16T09:00:00Z"))
        res = r.imp(block("help 5.1", "5.1 Thing\n\nold\nb\nc\n", "2026-12-15T09:00:00Z"))
        self.assertEqual(res["older"], ["5.1_thing.txt"])
        self.assertIn(b"new\r\n", r.read("5.1_thing.txt"))

    def test_an_existing_file_keeps_its_name(self):
        r = Run(self)
        os.makedirs(r.raw)
        with open(os.path.join(r.raw, "13.7.8_server-side-curing.txt"), "wb") as fh:
            fh.write(b"13.7.8 Achaea's server-side curing\r\nold\r\n")
        res = r.imp(block("help curingsystem", "13.7.8 Achaea's server-side curing\n\nnew\nb\nc\n"))
        self.assertEqual(res["changed"], ["13.7.8_server-side-curing@2026-12-15.txt"])
        self.assertEqual(os.listdir(r.raw).count("13.7.8_achaeas-server-side-curing.txt"), 0)

    def test_dry_run_writes_nothing(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\n"), dry=True)
        self.assertFalse(os.path.exists(r.raw))


class IndexTests(unittest.TestCase):
    def setUp(self):
        self.r = Run(self)
        self.r.imp(block("help 5", "5 Section\n\nrows\nrows\nrows\n")
                   + block("help 5.1", "5.1 Thing\n\n       PREV | | NEXT\n  5 | S | 5.2\n\nProse of the thing.\nmore\n")
                   + block("help 5.2", "5.2 Other\n\na\nb\nc\n"))
        self.index = os.path.join(self.r.dir.name, "INDEX.md")

    def write_index(self):
        with open(self.index, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(kh.build_index(self.r.raw).rstrip("\n") + "\n")

    def test_index_rows_and_links(self):
        text = kh.build_index(self.r.raw)
        self.assertIn("## 5 Section", text)
        self.assertIn("| 5.1 | Thing | Prose of the thing. | [5.1_thing.txt](../raw/help/5.1_thing.txt) |", text)

    def test_row_summary_comes_from_the_parent_scroll_only(self):
        r = Run(self)
        r.imp(block("help 5", "5 Section\n\n5.1      Thing      What the thing is.\n5.2      Other      The other one.\n")
              + block("help 5.1", "5.1 Thing\n\n9.9      Not mine   Foreign row\nProse.\nx\n")
              + block("help 5.2", "5.2 Other\n\na\nb\nc\n"))
        text = kh.build_index(r.raw)
        self.assertIn("| 5.1 | Thing | What the thing is. |", text)
        self.assertIn("| 5.2 | Other | The other one. |", text)

    def check(self):
        buf = io.StringIO()
        code = kh.check_index(self.r.raw, self.index, out=lambda s: buf.write(s + "\n"))
        return code, buf.getvalue()

    def test_check_passes_when_current_and_fails_on_each_violation(self):
        self.write_index()
        self.assertEqual(self.check()[0], 0)
        with open(self.index, "a", encoding="utf-8") as fh:  # stale index
            fh.write("x\n")
        self.assertIn("not current", self.check()[1])
        self.write_index()
        with open(os.path.join(self.r.raw, "5.2_other.txt"), "ab") as fh:  # evidence edited by hand
            fh.write(b"edit\r\n")
        self.assertIn("hash", self.check()[1])
        with open(os.path.join(self.r.raw, "9_stray.txt"), "wb") as fh:  # a file the manifest does not know
            fh.write(b"9 Stray\r\n")
        self.assertIn("not in the manifest", self.check()[1])

    def test_find_and_todo(self):
        buf = []
        hits = kh.find(["prose", "thing"], raw=self.r.raw, out=buf.append)
        self.assertEqual([h[0] for h in hits], ["5.1_thing.txt"])
        cmds = kh.todo(raw=self.r.raw, per_line=2, out=buf.append)
        self.assertEqual([c for c in cmds if c.startswith("help 5")], ["help 5", "help 5.1", "help 5.2"])
        self.assertIn("kbcapture help 5 | help 5.1", buf)
        self.assertEqual(kh.todo("5.1", raw=self.r.raw, out=buf.append), ["help 5.1"])


class SafetyTests(unittest.TestCase):
    """The coordinator's review of 2026-12-15: a cut answer, a stray line and a shorter capture never damage a file."""

    FULL = "5.1 Thing\n\na\nb\nc\nd\n"

    def manifest(self, r):
        return kh.load_manifest(r.man)

    def test_a_timeout_never_replaces_a_file_and_is_reported(self):
        r = Run(self)
        r.imp(block("help 5.1", self.FULL))
        res = r.imp(block("help 5.1", "5.1 Thing\n\nz\ny\nx\n", "2026-12-16T09:00:00Z", " | TIMEOUT"))
        self.assertEqual(res["timedout"], ["5.1_thing.txt"])
        self.assertIn(b"d\r\n", r.read("5.1_thing.txt"))
        self.assertTrue(any("timed out, kept" in l for l in r.lines), r.lines)
        self.assertNotIn("cut", self.manifest(r)["5.1_thing.txt"])

    def test_a_timeout_is_filed_only_when_nothing_holds_the_scroll_and_is_marked_cut(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\n", extra=" | TIMEOUT"))
        self.assertTrue(self.manifest(r)["5.1_thing.txt"]["cut"])
        self.assertTrue(any("CUT by a timeout" in l for l in r.lines), r.lines)
        self.assertIn("(CUT by a timeout)", kh.build_index(r.raw))
        r.imp(block("help 5.1", self.FULL, "2026-12-16T09:00:00Z"))  # the whole answer replaces it and clears the mark
        self.assertNotIn("cut", self.manifest(r)["5.1_thing.txt"])

    def test_a_stray_line_before_the_header_is_dropped_and_the_scroll_kept(self):
        r = Run(self)
        res = r.imp(block("help 5.2", "You have recovered equilibrium.\n5.2 Other\n\na\nb\nc\n"))
        self.assertEqual(res["new"], ["5.2_other.txt"])
        self.assertNotIn(b"recovered", r.read("5.2_other.txt"))
        self.assertTrue(any("left out 1 line" in l for l in r.lines), r.lines)

    def test_no_header_in_the_first_three_lines_is_a_stray_named_in_the_report(self):
        r = Run(self)
        res = r.imp(block("help 5.2", "x\ny\nz\n5.2 Late header\n\na\nb\nc\n") + block("help 9", "\n"))
        self.assertEqual(res["new"], [])
        self.assertEqual(sorted(k for _, k, _ in res["unfiled"]), ["empty", "stray"])
        self.assertTrue(any("`help 5.2`" in l and "stray" in l for l in r.lines), r.lines)
        self.assertTrue(any("`help 9`" in l and "empty" in l for l in r.lines), r.lines)

    def test_a_scroll_without_a_number_is_kept_only_when_the_command_names_it(self):
        body = "CONDITIONAL AFFLICTIONS FOR THE ACHAEAN FORMS\n\nbody one\nbody two\n"
        r = Run(self)
        self.assertEqual(r.imp(block("help conditional afflictions", body))["new"], ["conditional-afflictions-for-the-achaean-forms.txt"])
        r2 = Run(self)
        res = r2.imp(block("help 5.2", "You have recovered equilibrium.\nYou are standing.\nOk.\nmore\n"))
        self.assertEqual((res["new"], res["counts"]["stray"]), ([], 1))

    def test_an_ability_record_answer_is_a_stray_and_never_a_new_version_of_another_scroll(self):
        # 2026-12-17: `help envenom` answered with the AB record of Envenom; the importer filed it as
        # conditional-afflictions-for-the-achaean-forms@<date>.txt, the newest version of an unrelated scroll.
        r = Run(self)
        r.imp(block("help conditional afflictions", "CONDITIONAL AFFLICTIONS FOR THE ACHAEAN FORMS\n\nbody one\nbody two\n"))
        ab = "Envenom (Weaponry)  ABADMIN ID: 1467          Known: Yes\n----\nSyntax:            ENVENOM <weapon> with <venom>\nDetails:\ntext\n"
        res = r.imp(block("help envenom", ab, stamp="2026-12-17T05:58:12Z"))
        self.assertEqual((res["new"], res["counts"]["stray"]), ([], 1))
        self.assertEqual(sorted(os.listdir(r.raw)), ["_manifest.json", "conditional-afflictions-for-the-achaean-forms.txt"])

    def test_a_new_unnumbered_scroll_never_takes_the_name_of_another_unnumbered_scroll(self):
        r = Run(self)
        r.imp(block("help conditional afflictions", "CONDITIONAL AFFLICTIONS FOR THE ACHAEAN FORMS\n\nbody one\nbody two\n"))
        res = r.imp(block("help moonlight rules", "MOONLIGHT RULES\n\nalpha\nbeta\n", stamp="2026-12-17T05:00:00Z"))
        self.assertEqual(res["new"], ["moonlight-rules.txt"])

    def test_a_block_with_a_second_numbered_header_is_split_but_an_index_row_is_not_a_header(self):
        r = Run(self)
        res = r.imp(block("help 5", "5 Section\n\nrows\n\n5.9 Second scroll\n\nbody\nmore\n\n5.8 Index row    What it is.\n\ntail\n"))
        self.assertEqual(sorted(res["new"]), ["5.9_second-scroll.txt", "5_section.txt"])
        self.assertIn(b"5.8 Index row", r.read("5.9_second-scroll.txt"))
        self.assertTrue(any("held 2 scrolls" in l for l in r.lines), r.lines)

    def test_a_shorter_capture_does_not_replace_the_filed_text(self):
        r = Run(self)
        r.imp(block("help 5.1", self.FULL))
        res = r.imp(block("help 5.1", "5.1 Thing\n\na\nb\n", "2026-12-16T09:00:00Z"))
        self.assertEqual(res["shorter"], ["5.1_thing.txt"])
        self.assertIn(b"d\r\n", r.read("5.1_thing.txt"))
        self.assertTrue(any("shorter capture, not filed" in l for l in r.lines), r.lines)
        res = r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\nd\ne\n", "2026-12-17T09:00:00Z"))  # longer: filed
        self.assertEqual(res["changed"], ["5.1_thing@2026-12-17.txt"])

    def test_the_manifest_is_written_by_replace_and_a_row_without_a_hash_does_not_raise(self):
        r = Run(self)
        r.imp(block("help 5.1", self.FULL))
        self.assertFalse(os.path.exists(r.man + ".tmp"))
        m = self.manifest(r)
        del m["5.1_thing.txt"]["sha256"]
        kh.save_manifest(m, r.man)
        index = os.path.join(r.dir.name, "INDEX.md")
        buf = []
        self.assertEqual(kh.check_index(r.raw, index, out=buf.append), 1)
        self.assertTrue(any("no sha256" in l for l in buf), buf)

    def test_check_compares_the_manifest_number_and_title_with_the_first_line(self):
        r = Run(self)
        r.imp(block("help 5.1", self.FULL))
        m = self.manifest(r)
        m["5.1_thing.txt"]["title"] = "Another"
        kh.save_manifest(m, r.man)
        buf = []
        kh.check_index(r.raw, os.path.join(r.dir.name, "INDEX.md"), out=buf.append)
        self.assertTrue(any("first line says" in l for l in buf), buf)

    def test_save_manifest_keeps_the_old_file_when_the_write_fails(self):
        r = Run(self)
        r.imp(block("help 5.1", self.FULL))
        before = r.read("_manifest.json")
        with self.assertRaises(TypeError):
            kh.save_manifest({"x": object()}, r.man)
        self.assertEqual(r.read("_manifest.json"), before)


class MutantTests(unittest.TestCase):
    def test_a_changed_title_with_the_same_number_keeps_the_filename(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Old title\n\na\nb\nc\n"))
        res = r.imp(block("help 5.1", "5.1 New title\n\na\nb\nc\nd\n", "2026-12-16T09:00:00Z"))
        self.assertEqual(res["changed"], ["5.1_old-title@2026-12-16.txt"])
        self.assertEqual([f for f in os.listdir(r.raw) if f.endswith(".txt")], ["5.1_old-title.txt", "5.1_old-title@2026-12-16.txt"])
        # two new scrolls under that number: no guess, each gets its own name
        r2 = Run(self)
        r2.imp(block("help 5.1", "5.1 Old title\n\na\nb\nc\n"))
        res = r2.imp(block("help a", "5.1 First\n\na\nb\nc\n") + block("help b", "5.1 Second\n\nd\ne\nf\n"))
        self.assertEqual(sorted(res["new"]), ["5.1_first.txt", "5.1_second.txt"])

    def test_a_file_the_capture_lacks_gets_a_legacy_manifest_row(self):
        r = Run(self)
        os.makedirs(r.raw)
        with open(os.path.join(r.raw, "7.1_legacy.txt"), "wb") as fh:
            fh.write(b"7.1 Legacy scroll\r\nbody\r\n")
        with open(os.path.join(r.raw, "unnumbered.txt"), "wb") as fh:
            fh.write(b"AN UNNUMBERED ONE\r\nbody\r\n")
        res = r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\n"))
        self.assertEqual(res["missing"], ["7.1_legacy.txt", "unnumbered.txt"])
        m = kh.load_manifest(r.man)
        self.assertEqual((m["7.1_legacy.txt"]["number"], m["7.1_legacy.txt"]["title"], m["7.1_legacy.txt"]["captured"],
                          m["7.1_legacy.txt"]["command"]), ("7.1", "Legacy scroll", kh.LEGACY_CAPTURED, "help 7.1"))
        self.assertEqual((m["unnumbered.txt"]["number"], m["unnumbered.txt"]["title"], m["unnumbered.txt"]["command"]),
                         ("", "AN UNNUMBERED ONE", "help an unnumbered one"))
        self.assertEqual(m["7.1_legacy.txt"]["sha256"], kh.sha_of("7.1 Legacy scroll\nbody\n"))
        # a capture older than the legacy row's (undated) text is not "older": the legacy row has no date to compare
        res = r.imp(block("help 7.1", "7.1 Legacy scroll\n\nbody\nmore\nlines\n"))
        self.assertEqual(res["changed"], ["7.1_legacy@2026-12-15.txt"])

    def test_only_the_parent_scrolls_direct_rows_give_a_summary(self):
        r = Run(self)
        r.imp(block("help 5", "5 Section\n\n5.1      Thing      Direct row.\n5.1.1    Deep       Grandchild row.\n5.2      Two        Two.\n")
              + block("help 5.1", "5.1 Thing\n\nProse.\nx\ny\n")
              + block("help 5.1.1", "5.1.1 Deep\n\nDeep prose.\nx\ny\n")
              + block("help 5.2", "5.2 Two\n\na\nb\nc\n"))
        text = kh.build_index(r.raw)
        self.assertIn("| 5.1 | Thing | Direct row. |", text)
        self.assertIn("| 5.1.1 | Deep | Deep prose. |", text)  # not the grandchild row of scroll 5, a depth the parent does not own

    def test_todo_asks_for_the_four_never_captured_scrolls_until_a_capture_holds_them(self):
        r = Run(self)
        r.imp(block("help 5.1", "5.1 Thing\n\na\nb\nc\n"))
        buf = []
        cmds = kh.todo(raw=r.raw, out=buf.append)
        for c in ("help flashclient", "help android", "help paladin artefacts", "help psion artefacts"):
            self.assertIn(c, cmds)
        self.assertEqual(kh.todo("19.10.37", raw=r.raw, out=buf.append), ["help paladin artefacts", "help psion artefacts"])
        r.imp(block("help Paladin Artefacts", "19.10.37 Paladin Artefacts\n\na\nb\nc\n"))
        self.assertEqual(kh.todo("19.10.37", raw=r.raw, out=buf.append), ["help Paladin Artefacts", "help psion artefacts"])


class DatedFileTests(unittest.TestCase):
    def test_changed_words_file_a_dated_copy_and_the_old_file_stays(self):
        r = Run(self)
        r.imp(block("help 4.6.1", QUEUE))
        res = r.imp(block("help 4.6.1", QUEUE.replace("Second line.", "Third line."), stamp="2026-12-16T22:00:00Z"))
        self.assertEqual(res["changed"], ["4.6.1_queueing@2026-12-16.txt"])
        self.assertIn(b"Second line.", r.read("4.6.1_queueing.txt"))
        self.assertIn(b"Third line.", r.read("4.6.1_queueing@2026-12-16.txt"))
        self.assertEqual(kh.in_force(["4.6.1_queueing.txt", "4.6.1_queueing@2026-12-16.txt"]), {"4.6.1_queueing@2026-12-16.txt"})
        # a later run of the same text is unchanged against the newest file, and the old file is not "missing"
        res = r.imp(block("help 4.6.1", QUEUE.replace("Second line.", "Third line."), stamp="2026-12-17T22:00:00Z"))
        self.assertEqual((res["changed"], res["missing"]), ([], []))
        self.assertEqual(kh.check_index(raw=r.raw, index=os.path.join(r.dir.name, "none.md"), out=lambda *_: None), 1)


if __name__ == "__main__":
    unittest.main()
