"""Tests of tools/lua_tests_alone.py: a file that lives on what an earlier file left behind fails, and no file is left out."""
import contextlib
import io
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lua_tests_alone as T  # noqa: E402

GOOD = 'describe("x", function() it("stands alone", function() myOwn = 1; expect(myOwn).toBe(1) end) end)\n'
LEANS = 'describe("x", function() it("needs the file before", function() expect(leftBehind()).toBe(1) end) end)\n'


class Alone(unittest.TestCase):
    def setUp(self):
        os.chdir(T.R.ROOT)
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.dir = d.name.replace("\\", "/")

    def run_on(self, **files):
        for name, text in files.items():
            with open("%s/%s.lua" % (self.dir, name), "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = T.main(["%s/%s.lua" % (self.dir, n) for n in files])
        return code, out.getvalue()

    def test_a_file_that_leans_on_an_earlier_one_fails(self):
        code, said = self.run_on(test_a="function leftBehind() return 1 end\n" + GOOD, test_b=LEANS)   # in the suite b passes behind a
        self.assertEqual(code, 1)
        self.assertIn("test_b.lua: Passed: 0  Failed: 1", said)
        self.assertIn("leftBehind", said)
        self.assertIn("1 of 2 files pass alone", said)

    def test_good_files_pass(self):
        code, said = self.run_on(test_a=GOOD, test_b=GOOD)
        self.assertEqual((code, "OK -- 2 of 2 files" in said), (0, True), said)

    def test_a_file_with_no_test_or_that_does_not_load_is_no_pass(self):
        self.assertEqual(self.run_on(test_a="local x = 1\n")[0], 1)
        self.assertEqual(self.run_on(test_a="this is not Lua\n")[0], 1)

    def test_no_file_to_run_is_not_run_and_never_ok(self):
        out, was = io.StringIO(), T.TESTS
        self.addCleanup(setattr, T, "TESTS", was)
        T.TESTS = "src_new/none"
        with contextlib.redirect_stdout(out):
            self.assertEqual((T.main([]), T.main(["--part", "3/3", "test_a.lua"])), (2, 2))
        self.assertNotIn("OK", out.getvalue())

    def test_a_file_that_the_one_before_wrote_is_gone(self):
        say = 'local p = os.getenv("TEMP") .. "/left.txt"\n'
        code, said = self.run_on(test_a=say + 'describe("x", function() it("writes", function() local f = io.open(p, "w"); f:write("1"); f:close(); expect(1).toBe(1) end) end)\n',
                                 test_b=say + 'describe("x", function() it("needs it", function() expect(io.open(p, "r") ~= nil).toBeTrue() end) end)\n')
        self.assertEqual(code, 1, said)
        self.assertIn("test_b.lua: Passed: 0  Failed: 1", said)

    def test_only_a_folder_of_our_own_is_ever_emptied(self):
        with open(self.dir + "/keep.txt", "w", encoding="utf-8") as f:
            f.write("x")
        with self.assertRaises(ValueError):
            T.empty(self.dir)
        self.assertTrue(os.path.exists(self.dir + "/keep.txt"))
        self.assertTrue(os.path.basename(T.R.own_temp().folder).startswith(T.R.TEMP_PREFIX))

    def test_the_parts_hold_each_file_once(self):
        files = ["f%d" % i for i in range(11)]
        for n in (1, 3, 4):
            self.assertEqual(sorted(f for k in range(1, n + 1) for f in T.part_of(files, "%d/%d" % (k, n))), sorted(files))
        with self.assertRaises(SystemExit):
            T.part_of(files, "4/3")

    def test_the_steps_of_the_gate_are_all_the_parts(self):
        import json
        with open("tools/ci_steps.json", encoding="utf-8") as f:
            parts = [r["argv"][2] for r in json.load(f)["steps"] if r.get("argv", [""])[0] == "tools/lua_tests_alone.py"]
        self.assertTrue(parts)
        self.assertEqual(sorted(parts), ["%d/%d" % (k, len(parts)) for k in range(1, len(parts) + 1)])


if __name__ == "__main__":
    unittest.main()
