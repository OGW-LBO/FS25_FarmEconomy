"""Starts the mod on every side and checks that nothing is missing."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import new_game, run_tests

NO_WARNINGS = 'return #warnings == 0 and true or table.concat(warnings, " / ")'

TESTS = [
    ("host starts without warnings", NO_WARNINGS),
    ("dedicated server starts without warnings", NO_WARNINGS, "dedicated"),
    ("client starts without warnings", NO_WARNINGS, "client"),
    ("dedicated server loads no pages", "return next(dialogs) == nil and #actionEvents == 0", "dedicated"),
]

if __name__ == "__main__":
    sys.exit(run_tests(TESTS))
