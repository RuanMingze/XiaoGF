import SwiftUI
import UIKit

/* 背景层。玻璃要「折射」就得背后真有东西，所以壁纸必须画在最底层，
   卡片透明地叠在上面，系统材质自己去采样这张图。
   没有壁纸时用主题底色 + 一层极淡的点阵，模仿纸面，避免整片死平。 */
struct AppBackground: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            theme.background
            if let image = WallpaperStore.shared.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                theme.background
                    .opacity(theme.name == .dark ? 0.42 : 0.26)
                    .ignoresSafeArea()
            } else {
                DotGrid()
                    .opacity(theme.name == .dark ? 0.05 : 0.06)
                    .ignoresSafeArea()
                LinearGradient(
                    colors: [theme.background, theme.backgroundDeep],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .opacity(0.55)
                .ignoresSafeArea()
            }
        }
    }
}

private struct DotGrid: View {
    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let step: CGFloat = 22
                let dot = CGSize(width: 1.6, height: 1.6)
                var y: CGFloat = 0
                while y < size.height {
                    var x: CGFloat = 0
                    while x < size.width {
                        let rect = CGRect(x: x, y: y, width: dot.width, height: dot.height)
                        context.fill(Path(ellipseIn: rect), with: .color(.black))
                        x += step
                    }
                    y += step
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

/* 壁纸单例：只在切换壁纸或启动时读一次磁盘。
   直接放 UIImage 而不是每次现读，避免每帧解码一张几 MB 的图。 */
final class WallpaperStore {
    static let shared = WallpaperStore()

    private var cached: UIImage?
    private var loaded = false

    var image: UIImage? {
        if !loaded {
            loaded = true
            if AppConfig.wallpaperEnabled, let url = AppConfig.wallpaperURL {
                cached = UIImage(contentsOfFile: url.path)
            }
        }
        return cached
    }

    func replace(with data: Data) -> Bool {
        guard let image = UIImage(data: data) else { return false }
        guard let url = AppConfig.wallpaperURL else { return false }
        // 统一压到 1600px 长边，iPad 上铺满足够清晰，又不会让背景层占太多内存。
        let resized = image.downscaled(maxSide: 1600)
        guard let jpeg = resized.jpegData(compressionQuality: 0.82) else { return false }
        do {
            try jpeg.write(to: url, options: .atomic)
            cached = UIImage(data: jpeg)
            loaded = true
            AppConfig.wallpaperEnabled = true
            return true
        } catch {
            return false
        }
    }

    func clear() {
        cached = nil
        loaded = true
        AppConfig.clearWallpaper()
    }
}

extension UIImage {
    func downscaled(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let ratio = maxSide / longest
        let target = CGSize(width: size.width * ratio, height: size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
