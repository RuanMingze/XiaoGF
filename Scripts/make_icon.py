#!/usr/bin/env python3
"""生成两个 App 的 1024 图标，只用标准库（zlib + struct）。

为什么要脚本而不是提交 png：GitHub 的文件推送接口是文本通道，二进制
图片进去容易被改写；而图标本身是纯色几何图形，用脚本生成反而可复现、
可改色。CI 在构建前跑本脚本，产物落到 Assets.xcassets 里。

画法：像素级距离场抗锯齿。每个像素算到圆心的距离，超出半径的部分按
1 像素过渡带做覆盖率，因此 1024 尺寸下边缘是干净的，不需要超采样。
"""
import math
import pathlib
import struct
import zlib

SIZE = 1024

PAPER = (0xF3, 0xED, 0xE0)
INK = (0x2F, 0x6B, 0x52)
BRIGHT = (0x6F, 0xB4, 0x8D)
DARK = (0x1C, 0x2A, 0x22)


def blend(base, color, coverage):
    if coverage <= 0:
        return base
    if coverage >= 1:
        return color
    return tuple(int(round(base[i] + (color[i] - base[i]) * coverage)) for i in range(3))


def coverage(distance, radius, feather=1.2):
    """距离半径 radius 多近，返回 0..1 的覆盖率，边缘 feather 像素过渡。"""
    return max(0.0, min(1.0, (radius - distance) / feather + 0.5))


def render(ring_color, core_color, arc_color):
    cx = cy = SIZE / 2.0
    radius = SIZE * 0.355
    half_width = SIZE * 0.032 / 2.0
    core_radius = SIZE * 0.098
    dot_radius = SIZE * 0.0115
    dot_orbit = radius + SIZE * 0.058

    dots = []
    for degrees in (42, 138, 222, 318):
        rad = math.radians(degrees)
        dots.append((cx + dot_orbit * math.cos(rad), cy + dot_orbit * math.sin(rad)))

    # 进度弧：从 296° 顺时针越过 0° 到 130°
    arc_start = math.radians(296)
    arc_end = math.radians(130)

    rows = []
    for y in range(SIZE):
        row = bytearray()
        py = y + 0.5
        for x in range(SIZE):
            px = x + 0.5
            dx = px - cx
            dy = py - cy
            dist = math.hypot(dx, dy)
            color = PAPER

            ring = coverage(abs(dist - radius), half_width)
            if ring > 0:
                angle = math.atan2(dy, dx)
                if angle < 0:
                    angle += math.pi * 2
                in_arc = angle >= arc_start or angle <= arc_end
                color = blend(color, arc_color if in_arc else ring_color, ring)

            if dist < core_radius + 1:
                color = blend(color, core_color, coverage(dist, core_radius))

            for dot_x, dot_y in dots:
                dot_dist = math.hypot(px - dot_x, py - dot_y)
                if dot_dist < dot_radius + 1:
                    color = blend(color, DARK, coverage(dot_dist, dot_radius))

            row.extend(color)
        rows.append(bytes(row))

    raw = b"".join(b"\x00" + row for row in rows)

    def chunk(tag, data):
        # PNG 的 chunk 布局是 长度(4) -> 类型(4) -> 数据 -> CRC(4)，长度在前。
        # CRC 只覆盖「类型 + 数据」，不包含长度字段。
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", header)
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    return png


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    print("wrote %s (%d bytes)" % (path, len(data)))


def main():
    root = pathlib.Path(__file__).resolve().parent.parent
    write(root / "Resources/Parent/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", render(INK, INK, BRIGHT))
    write(root / "Resources/Child/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", render(BRIGHT, INK, INK))


if __name__ == "__main__":
    main()
