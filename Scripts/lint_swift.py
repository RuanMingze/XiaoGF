#!/usr/bin/env python3
"""没有 swiftc 时的轻量静态检查。

它不能代替编译，只做三件低成本但能抓到手写错误的事：
1. 去掉注释与字符串字面量后，括号是否配对；
2. 每个文件是否都有 import；
3. 是否出现全角标点混进代码（写成中文括号/逗号会导致编译失败）。

真正的类型检查只能在 macOS 上用 xcodebuild 做，CI 里已经跑。
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = sorted(ROOT.glob("Shared/*.swift")) + sorted(ROOT.glob("Parent/*.swift")) + sorted(ROOT.glob("Child/*.swift"))

PAIRS = {")": "(", "]": "[", "}": "{"}


def strip_code(text: str) -> str:
    """去掉注释和字符串内容，保留结构字符。"""
    out = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "/" and i + 1 < n and text[i + 1] == "/":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
            continue
        if text.startswith('"""', i):
            i += 3
            while i + 2 < len(text) and not text.startswith('"""', i):
                i += 1
            i += 3
            continue
        if ch == '"':
            i += 1
            while i < n:
                if text[i] == "\\":
                    i += 2
                    continue
                if text[i] == '"':
                    i += 1
                    break
                if text[i] == "\n":
                    break
                i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_file(path: pathlib.Path) -> list[str]:
    problems = []
    raw = path.read_text(encoding="utf-8")
    code = strip_code(raw)

    if "import " not in raw:
        problems.append("%s 没有 import" % path.relative_to(ROOT))

    for bad in ("，", "。", "；", "（", "）", "：", "“", "”"):
        if bad in code:
            problems.append("%s 代码区出现全角标点 %s" % (path.relative_to(ROOT), bad))

    stack = []
    line = 1
    for ch in code:
        if ch == "\n":
            line += 1
        elif ch in "([{":
            stack.append((ch, line))
        elif ch in ")]}":
            if not stack:
                problems.append("%s 第 %d 行多了 %s" % (path.relative_to(ROOT), line, ch))
                break
            open_ch, open_line = stack.pop()
            if PAIRS[ch] != open_ch:
                problems.append(
                    "%s 第 %d 行 %s 与第 %d 行 %s 不配对" % (path.relative_to(ROOT), line, ch, open_line, open_ch)
                )
                break
    for open_ch, open_line in stack:
        problems.append("%s 第 %d 行 %s 没有闭合" % (path.relative_to(ROOT), open_line, open_ch))
    return problems


def main() -> int:
    if not SOURCES:
        print("没有找到 Swift 源文件", file=sys.stderr)
        return 1
    all_problems = []
    for path in SOURCES:
        all_problems.extend(check_file(path))
    if all_problems:
        for problem in all_problems:
            print("  FAIL " + problem, file=sys.stderr)
        return 1
    print("括号与标点检查通过：%d 个 Swift 文件" % len(SOURCES))
    return 0


if __name__ == "__main__":
    sys.exit(main())
