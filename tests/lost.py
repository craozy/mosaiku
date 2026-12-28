"""textos sin traducir, uno por línea en JSON: python3 tests/lost.py"""
import json
import unittest
import test_shell as s


class L(s.Texts):
    def assertEqual(self, a, b, msg=None):
        if isinstance(a, list) and a and isinstance(a[0], tuple):
            for k, f in a:
                print(json.dumps(k, ensure_ascii=False))
            raise SystemExit


unittest.TextTestRunner(stream=open("/dev/null", "w")).run(L("test_all_translated"))
