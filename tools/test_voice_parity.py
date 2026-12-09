import unittest

from tools.voice_parity import disagreements

SWIFT = '''
        say(.next, "next", "next video")
        say(.resumeSoon, "un pause")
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
                         ['Fun Time hears "onward" as next; Warm Gun has nothing'])

    def test_a_phrase_warm_gun_gave_another_meaning_is_named(self):
        moved = SWIFT.replace('say(.next, "next", "next video")', 'say(.next, "next")\n        say(.trash, "next video")')

        self.assertIn('Fun Time hears "next video" as next; Warm Gun has .trash', disagreements(moved, FUNESTRA_WORDS, FUNESTRA_SPELLINGS))

    def test_a_spelling_shown_differently_is_named(self):
        respelled = FUNESTRA_SPELLINGS.replace('"unpause"', '"un-pause"')

        self.assertEqual(disagreements(SWIFT, FUNESTRA_WORDS, respelled),
                         ['Funestra shows "un pause" as "un-pause"; Warm Gun shows it as "unpause"'])


class FunTimeWordsTests(unittest.TestCase):
    def test_fun_times_own_table_and_its_spelled_out_lists_are_read(self):
        source = '''
SAID_AS_GENAU = ("genau", "go now")
IN_A_HURRY = "stop"
def build():
    commands: dict[str, str] = {
        "pause": "pause",
        IN_A_HURRY: "relief_omnipause",
        **{phrase: "genau_activate" for said in SAID_AS_GENAU for phrase in (said, f"{said} mode")},
    }
'''
        swift = '''
        say(.pause, "pause", "stop")
        say(.flicks(true), "genau", "genau mode", "go now")
'''

        self.assertEqual(disagreements(swift, "", "", source),
                         ['Fun Time hears "go now mode" as genau_activate; Warm Gun has nothing'])

    def test_funestras_words_said_in_a_loop_are_read(self):
        source = '''
for _kind in ("favorites",):
    _say(f"{_kind}_off", f"{_kind} off")
'''

        self.assertEqual(disagreements('        say(.favorites(false), "favorites off")', source, ""), [])
        self.assertEqual(disagreements("", source, ""),
                         ['Fun Time hears "favorites off" as favorites_off; Warm Gun has nothing'])


if __name__ == "__main__":
    unittest.main()
