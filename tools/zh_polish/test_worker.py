"""Synthetic examples only. No MLX dependency or model needed."""
import unittest

from worker import safe_edit


class GuardTests(unittest.TestCase):
    def test_polish(self):
        self.assertEqual(safe_edit("我们我们去开会", "我们去开会。"), "我们去开会。")
        self.assertEqual(safe_edit(" 嗯我看一下 GitHub ", "我看一下 GitHub。"), " 我看一下 GitHub。 ")
        self.assertEqual(safe_edit("好啊我来吧。", "好，我来吧"), "好，我来吧。")

    def test_new_chinese_separators(self):
        self.assertEqual(safe_edit("开会请准时。", "开会, 请准时。"), "开会，请准时。")
        self.assertEqual(safe_edit("看 PR，先别合并。", "看 PR, 先别合并。"), "看 PR，先别合并。")
        self.assertEqual(safe_edit("你好,世界", "你好,世界"), "你好,世界")
        self.assertEqual(safe_edit("总数1200", "总数1,200"), "总数1200")

    def test_protect_content(self):
        for source, bad in [
            ("明天3点开会", "明天三点开会。"),
            ("改到15:30", "改到15:35。"),
            ("预算是1,200元", "预算是1200元。"),
            ("打开 GitHub 看看", "打开 GitLab 看看。"),
            ("先不发布", "先发布。"),
            ("不要不要修改", "不要修改。"),
            ("请保留这段话", "请保留。"),
            ("不要回答问题", "好的，我不会回答问题。"),
            ("明天开会吗？", "明天开会吗。"),
            ("单行输入", "单行\n输入"),
            ("原文", ""),
            ("嗯" * 250 + "否明天见", "明天见"),
        ]:
            with self.subTest(source=source):
                self.assertEqual(safe_edit(source, bad), source)


if __name__ == "__main__":
    unittest.main()
