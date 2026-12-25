"""Run: python3 -m unittest discover -s skills/publish-video/tests"""
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent.parent / "scripts"))
import check_post as cp

GOOD = {"path": "/v/gift-2.mp4", "bytes": 94632414, "seconds": 51.327, "width": 1080, "height": 1920, "sound": True}


class CheckPost(unittest.TestCase):
    def test_a_normal_export_has_no_problems(self):
        self.assertEqual(cp.problems(GOOD, ["tiktok", "instagram", "youtube"]), [])

    def test_sideways_or_silent_video_is_reported(self):
        found = " ".join(cp.problems({**GOOD, "width": 1920, "height": 1080, "sound": False}, ["tiktok"]))
        self.assertIn("not 9:16", found)
        self.assertIn("no sound", found)

    def test_platform_limits_apply_only_to_that_platform(self):
        long = {**GOOD, "seconds": 200, "bytes": 1_100_000_000}
        self.assertEqual(len(cp.problems(long, ["youtube"])), 1)
        self.assertEqual(len(cp.problems(long, ["tiktok"])), 1)
        self.assertEqual(cp.problems(long, ["facebook"]), [])

    def test_a_second_export_of_the_same_video_counts_as_posted(self):
        with tempfile.TemporaryDirectory() as folder:
            log = pathlib.Path(folder) / "posted.jsonl"
            self.assertEqual(cp.already_posted(GOOD, ["tiktok"], log), [])
            cp.record(GOOD, "tiktok", "post-1", log)
            again = {**GOOD, "path": "/v/gift-3.mp4"}
            self.assertEqual(cp.already_posted(again, ["tiktok"], log)[0]["post_id"], "post-1")
            self.assertEqual(cp.already_posted(again, ["youtube"], log), [])
            other = {**GOOD, "bytes": 73927684, "seconds": 41.0}
            self.assertEqual(cp.already_posted(other, ["tiktok"], log), [])

    def test_reads_what_avmediainfo_prints(self):
        text = "Duration: 51.327 seconds (1/2)\nTrack 1: Video 'vide'\n\tDimensions: 1080 x 1920\n\tPresentation Dimensions: 1080 x 1920\nTrack 2: Sound 'soun'\n"
        self.assertEqual(cp.parse(text), {"seconds": 51.327, "width": 1080, "height": 1920, "sound": True})


if __name__ == "__main__":
    unittest.main()
