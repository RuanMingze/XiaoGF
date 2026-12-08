#!/usr/bin/env python3
"""CI 与本地都能跑的工程自检。

守四件事：
1. project.pbxproj 括号平衡、每个对象引用都能找到定义；
2. 源码里出现的每个 .swift 文件都被对应 target 的 Sources 阶段收录；
3. Assets 与 Info.plist 齐全，图标是无 alpha 的 1024；
4. 整个工程不出现 WebKit / WKWebView / UIWebView，纯原生组件。
"""
import pathlib
import plistlib
import re
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PBX = ROOT / "SmallPoints.xcodeproj" / "project.pbxproj"

errors = []
notes = []


def fail(msg):
    errors.append(msg)


def ok(msg):
    notes.append(msg)


def check_pbxproj():
    if not PBX.exists():
        fail("找不到 %s，先运行 Scripts/gen_pbxproj.py" % PBX)
        return
    text = PBX.read_text(encoding="utf-8")

    depth = 0
    for ch in text:
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        if depth < 0:
            fail("project.pbxproj 花括号不配对（多了一个 }）")
            return
    if depth != 0:
        fail("project.pbxproj 花括号不配对，剩余深度 %d" % depth)
        return

    ids = re.findall(r"\b([0-9A-F]{24})\b", text)
    defined = re.findall(r"^\t\t([0-9A-F]{24})", text, re.M)
    if len(set(defined)) != len(defined):
        fail("project.pbxproj 存在重复的对象 id")
    for ident in set(ids):
        if ident not in set(defined):
            fail("project.pbxproj 引用了未定义的对象 %s" % ident)
    for ident in set(defined):
        if ids.count(ident) < 2:
            fail("project.pbxproj 定义的对象 %s 没有被任何地方引用" % ident)
    ok("project.pbxproj 结构完整：%d 个对象" % len(defined))


def check_sources():
    import hashlib

    text = PBX.read_text(encoding="utf-8")
    groups = {"Shared": ROOT / "Shared", "Parent": ROOT / "Parent", "Child": ROOT / "Child"}

    for folder, path in groups.items():
        if not path.is_dir():
            fail("缺少目录 %s" % path)
            continue
        for swift in sorted(path.glob("*.swift")):
            ident = hashlib.md5(("ref/%s/%s" % (folder, swift.name)).encode()).hexdigest()[:24].upper()
            if ident not in text:
                fail("源文件未被工程收录：%s/%s" % (folder, swift.name))

    shared = {p.name for p in (ROOT / "Shared").glob("*.swift")}
    for name in ("Parent", "Child"):
        pairs = set()
        for folder in ("Shared", name):
            directory = ROOT / folder
            if not directory.is_dir():
                fail("缺少目录 %s" % directory)
                continue
            for p in directory.glob("*.swift"):
                pairs.add((folder, p.name))
        for folder, fname in sorted(pairs):
            ident = hashlib.md5(("bf/%s/%s/%s" % (name, folder, fname)).encode()).hexdigest()[:24].upper()
            if ident not in text:
                fail("target %s 的 Sources 缺 %s/%s" % (name, folder, fname))

    ok("源码收录检查通过：Shared %d 个" % len(shared))


def check_no_webview():
    patterns = ["WKWebView", "UIWebView", "WebKit", "SFSafariViewController", "WKWebViewConfiguration"]
    hits = []
    for swift in ROOT.rglob("*.swift"):
        body = swift.read_text(encoding="utf-8", errors="ignore")
        for pat in patterns:
            if pat in body:
                hits.append("%s 出现 %s" % (swift.relative_to(ROOT), pat))
    if hits:
        for h in hits:
            fail("发现网页容器痕迹：" + h)
    else:
        ok("全工程无 WebKit / WKWebView / UIWebView / SafariViewController")


def check_resources():
    for side in ("Parent", "Child"):
        plist = ROOT / "Resources" / side / "Info.plist"
        if not plist.exists():
            fail("缺少 %s" % plist)
            continue
        try:
            with plist.open("rb") as fh:
                data = plistlib.load(fh)
        except Exception as exc:
            fail("%s 不是合法 plist：%s" % (plist, exc))
            continue
        for key in ("CFBundleIdentifier", "CFBundleDisplayName", "UILaunchScreen"):
            if key not in data:
                fail("%s 缺少 %s" % (plist, key))

        catalog = ROOT / "Resources" / side / "Assets.xcassets"
        icon = catalog / "AppIcon.appiconset" / "AppIcon-1024.png"
        if not icon.exists():
            fail("缺少应用图标 %s" % icon)
            continue
        head = icon.read_bytes()[:32]
        if head[:8] != b"\x89PNG\r\n\x1a\n":
            fail("%s 不是 PNG" % icon)
            continue
        width, height = struct.unpack(">II", head[16:24])
        color_type = head[25]
        if (width, height) != (1024, 1024):
            fail("%s 尺寸是 %dx%d，必须是 1024x1024" % (icon, width, height))
        if color_type == 6:
            fail("%s 带 alpha 通道，App Store 与许多自签工具不接受" % icon)
        accent = catalog / "AccentColor.colorset" / "Contents.json"
        if not accent.exists():
            fail("缺少 AccentColor.colorset")
    ok("资源检查通过")


def main():
    check_pbxproj()
    check_sources()
    check_no_webview()
    check_resources()

    for line in notes:
        print("  ok  " + line)
    for line in errors:
        print("  FAIL " + line, file=sys.stderr)
    if errors:
        print("\n%d 项未通过" % len(errors), file=sys.stderr)
        return 1
    print("\n全部通过")
    return 0


if __name__ == "__main__":
    sys.exit(main())
