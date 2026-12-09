import unittest

from tools.voice_parity import disagreements

SWIFT = '''
        say(.next, "next", "next video")
        say(.play, "play", "un pause")
        if quits { say(.quit, "quit") }
    private static let asHeReadsIt: [(heard: String, read: String)] = [
        ("un pause", "unpause"),
    ]
'''

FUNESTRA_WORDS = '''
_say("next", "next", "next video")
'''

FUNESTRA_SPELLINGS = '''
_AS_VOSK_HEARS_IT_AND_AS_HE_READS_IT = {
    "un pause": "unpause",
}
'''


class VoiceParityTests(unittest.TestCase):
    def test_tables_that_agree_have_nothing_to_say(self):
        self.assertEqual(disagreements(SWIFT, FUNESTRA_WORDS, FUNESTRA_SPELLINGS), [])

    def test_a_phrase_funestra_gained_is_named(self):
        gained = FUNESTRA_WORDS + '_say("next", "onward")\n'

        self.assertEqual(disagreements(SWIFT, gained, FUNESTRA_SPELLINGS),
                         ['Funestra hears "onward" as next; Warm Gun has nothing'])

    def test_a_phrase_warm_gun_gave_another_meaning_is_named(self):
        moved = SWIFT.replace('say(.next, "next", "next video")', 'say(.next, "next")\n        say(.trash, "next video")')

        self.assertIn('Funestra hears "next video" as next; Warm Gun has .trash', disagreements(moved, FUNESTRA_WORDS, FUNESTRA_SPELLINGS))

    def test_a_spelling_shown_differently_is_named(self):
        respelled = FUNESTRA_SPELLINGS.replace('"unpause"', '"un-pause"')

        self.assertEqual(disagreements(SWIFT, FUNESTRA_WORDS, respelled),
                         ['Funestra shows "un pause" as "un-pause"; Warm Gun shows it as "unpause"'])


if __name__ == "__main__":
    unittest.main()
