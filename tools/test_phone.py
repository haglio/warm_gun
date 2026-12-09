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

    def test_warm_gun_runs_when_a_process_comes_from_its_app(self):
        running = ('{"result": {"runningProcesses": [{"executable": "file:///usr/libexec/somethingd"}, '
                   '{"executable": "file:///private/var/containers/Bundle/Application/ABC/Warm%20Gun.app/Warm%20Gun"}'
                   ']}}')

        self.assertTrue(phone.runs_warm_gun(running))
        self.assertFalse(phone.runs_warm_gun('{"result": {"runningProcesses": []}}'))


if __name__ == "__main__":
    unittest.main()
