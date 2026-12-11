import unittest

from tools import phone


class WhatDevicectlSays(unittest.TestCase):
    def test_the_first_iphone_listed_is_the_one_installed_onto(self):
        listed = '{"result": {"devices": [{"identifier": "PHONE-ONE"}, {"identifier": "PHONE-TWO"}]}}'

        self.assertEqual(phone.device(listed), "PHONE-ONE")

    def test_no_iphone_listed_is_no_device(self):
        self.assertEqual(phone.device('{"result": {"devices": []}}'), "")

    def test_a_phone_is_unlocked_only_when_it_says_no_passcode_is_required(self):
        self.assertFalse(phone.locked('{"result": {"passcodeRequired": false}}'))
        self.assertTrue(phone.locked('{"result": {"passcodeRequired": true}}'))
        self.assertTrue(phone.locked(""))

    def test_an_app_is_found_at_the_place_the_phone_installed_it(self):
        listed = '{"result": {"apps": [{"url": "file:///private/var/containers/Bundle/Application/ABC/Warm%20Gun.app/"}]}}'

        self.assertEqual(phone.installed_at(listed),
                         "file:///private/var/containers/Bundle/Application/ABC/Warm%20Gun.app/")
        self.assertEqual(phone.installed_at('{"result": {"apps": []}}'), "")

    def test_an_app_runs_when_a_process_comes_from_where_it_is_installed(self):
        production = "file:///private/var/containers/Bundle/Application/ABC/Warm%20Gun.app/"
        preview = "file:///private/var/containers/Bundle/Application/XYZ/Warm%20Gun.app/"
        running = ('{"result": {"runningProcesses": [{"executable": "file:///usr/libexec/somethingd"}, '
                   '{"executable": "file:///private/var/containers/Bundle/Application/XYZ/Warm%20Gun.app/Warm%20Gun"}'
                   ']}}')

        self.assertTrue(phone.runs(running, preview))
        self.assertFalse(phone.runs(running, production))
        self.assertFalse(phone.runs(running, ""))

if __name__ == "__main__":
    unittest.main()


class WhetherThePreviewHasShipped(unittest.TestCase):
    def test_a_preview_has_shipped_once_every_one_of_its_commits_is_on_main(self):
        self.assertTrue(phone.shipped(["Play the originals", "Name the icon"], {"Name the icon", "Play the originals"}))

    def test_a_preview_with_a_commit_main_lacks_has_not_shipped(self):
        self.assertFalse(phone.shipped(["Play the originals", "Still in review"], {"Play the originals"}))

    def test_a_preview_built_from_main_itself_has_shipped(self):
        self.assertTrue(phone.shipped([], set()))
