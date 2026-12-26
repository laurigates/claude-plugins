import unittest

from slugger import slug


class SlugTest(unittest.TestCase):
    def test_lowercases(self):
        self.assertEqual(slug("Hello"), "hello")

    def test_joins_words(self):
        self.assertEqual(slug("Hello, World"), "hello-world")

    def test_trims(self):
        self.assertEqual(slug("  a  "), "a")

    @unittest.skip("transliteration is not decided")
    def test_umlauts(self):
        self.assertEqual(slug("Mökki"), "mokki")
