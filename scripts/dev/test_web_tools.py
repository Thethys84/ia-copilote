#!/usr/bin/env python3
"""Unit tests for the search server and the skills (iris_ai_web.py), without any network."""
import os
import sys
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ai"))
import iris_ai_web as web


class TestSkills(unittest.TestCase):
    def setUp(self):
        self.skills = web.Skills("http://server/", "k")
        with patch.object(web, "_call", return_value=[{"id": "homelab", "name": "Homelab"}, {"id": "off", "name": "Off", "is_active": False}]):
            self.skills.load()

    def test_only_active_skills(self):
        self.assertEqual([s["id"] for s in self.skills.items], ["homelab"])

    def test_called_only_at_the_start(self):
        self.assertEqual(self.skills.called("/homelab check the disk")["id"], "homelab")
        for question in ("look in /homelab", "/homelab/disk is full", "/home", "", None):
            self.assertIsNone(self.skills.called(question))

    def test_author(self):
        for mine, own in (({"items": [{"id": "homelab"}]}, True), ({"items": []}, False), (None, False)):
            with patch.object(web, "_call", side_effect=[{"content": "---\nname: x\n---\nDo it"}, mine]):
                self.assertEqual(self.skills.read(self.skills.items[0]), ("Do it", own))


class TestWebServer(unittest.TestCase):
    def test_ready_needs_a_tested_address(self):
        self.assertFalse(web.WebServer(None).ready)
        self.assertFalse(web.WebServer({"url": "http://a"}).ready)
        self.assertFalse(web.WebServer({"url": "file:///etc/passwd", "kind": "tools"}).ready)
        self.assertTrue(web.WebServer({"url": "http://a/", "kind": "searxng"}).ready)

    def test_read_cuts_and_finds(self):
        server = web.WebServer({"url": "http://a", "kind": "tools"})
        with patch.object(web, "_call", return_value="x" * 5000 + " Needle " + "y" * 5000) as call:
            self.assertLess(len(server.read("https://p", most=3000)), 3200)
            self.assertIn("Needle", server.read("https://p", find="needle"))
            self.assertEqual(call.call_count, 1)
        with self.assertRaises(web.ServerError):
            server.read("file:///etc/passwd")


if __name__ == "__main__":
    unittest.main()
