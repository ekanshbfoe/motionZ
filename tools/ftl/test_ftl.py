"""Unit tests for the Test Lab runner's pure helpers (run by tools/check.sh)."""
import unittest

import ftl

FORMS = {"RMX3231": "PHYSICAL", "TECNO-BF6": "PHYSICAL", "a12": "PHYSICAL", "MediumPhone.arm": "VIRTUAL"}
STANDINS = {"RMX3231": [{"model": "TECNO-BF6", "version": "31"}, {"model": "gone", "version": "1"},
                        {"model": "a12", "version": "31"}, {"model": "MediumPhone.arm", "version": "30"}]}


class StandinTest(unittest.TestCase):
    def test_first_available_in_order(self):
        used = {"VIRTUAL": 0, "PHYSICAL": 0}
        self.assertEqual(ftl.standin("RMX3231", STANDINS, FORMS, used, set())["model"], "TECNO-BF6")

    def test_skips_unavailable_and_missing_from_catalog(self):
        used = {"VIRTUAL": 0, "PHYSICAL": 0}
        self.assertEqual(ftl.standin("RMX3231", STANDINS, FORMS, used, {"TECNO-BF6"})["model"], "a12")

    def test_falls_back_to_virtual_when_physical_budget_is_spent(self):
        used = {"VIRTUAL": 0, "PHYSICAL": ftl.BUDGET["PHYSICAL"]}
        self.assertEqual(ftl.standin("RMX3231", STANDINS, FORMS, used, set())["model"], "MediumPhone.arm")

    def test_none_without_standins_or_budget(self):
        self.assertIsNone(ftl.standin("SC-51E", STANDINS, FORMS, {"VIRTUAL": 0, "PHYSICAL": 0}, set()))
        spent = {"VIRTUAL": ftl.BUDGET["VIRTUAL"], "PHYSICAL": ftl.BUDGET["PHYSICAL"]}
        self.assertIsNone(ftl.standin("RMX3231", STANDINS, FORMS, spent, set()))


class StalledTest(unittest.TestCase):
    def test_stalled_only_when_nothing_started(self):
        self.assertTrue(ftl.stalled(["PENDING"]))
        self.assertTrue(ftl.stalled(["VALIDATING", "PENDING"]))
        self.assertFalse(ftl.stalled(["PENDING", "RUNNING"]))
        self.assertFalse(ftl.stalled(["FINISHED"]))
        self.assertFalse(ftl.stalled([]))

    def test_execution_states(self):
        self.assertEqual(ftl.execution_states({"testExecutions": [{"state": "PENDING"}, {}]}), ["PENDING", ""])

    def test_matrices_standins_are_in_matrix_format(self):
        import json
        data = json.loads((ftl.HERE / "matrices.json").read_text())["_standins"]
        for model, subs in data.items():
            if not model.startswith("_"):
                self.assertTrue(all({"model", "version"} <= set(d) for d in subs), model)


if __name__ == "__main__":
    unittest.main()
