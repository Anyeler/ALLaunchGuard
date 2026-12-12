import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 坐标来自当前视图，保留区域已包含系统建议的边距。
struct RepairLayout {
    let intro: CGRect?
    let actions: CGRect

    init(safe: CGRect, division: CGRect?, occlusions: [CGRect]) {
        let space = Self.avoiding(occlusions, in: safe)
        guard let fold = division, space.intersects(fold) else {
            intro = nil
            actions = Self.centered(space)
            return
        }

        let vertical = fold.height > fold.width
        var first = space
        var second = space
        if vertical {
            first.size.width = max(0, fold.minX - space.minX)
            second.origin.x = fold.maxX
            second.size.width = max(0, space.maxX - fold.maxX)
        } else {
            first.size.height = max(0, fold.minY - space.minY)
            second.origin.y = fold.maxY
            second.size.height = max(0, space.maxY - fold.maxY)
        }

        // 分屏边界贴近折痕时，把两组内容放到空间更大的一侧。
        let minimum: CGFloat = vertical ? 200 : 144
        let a = vertical ? first.width : first.height
        let b = vertical ? second.width : second.height
        if min(a, b) < minimum {
            intro = nil
            actions = Self.centered(a > b ? first : second)
        } else {
            intro = Self.centered(first)
            actions = Self.centered(second)
        }
    }

    private static func centered(_ rect: CGRect) -> CGRect {
        rect.insetBy(dx: max(0, (rect.width - 640) / 2), dy: 0)
    }

    /// 逐个裁掉遮挡，选择剩余面积最大的一块，保留非对称边距。
    private static func avoiding(_ regions: [CGRect], in safe: CGRect) -> CGRect {
        regions.reduce(safe) { rect, region in
            let cut = rect.intersection(region)
            guard !cut.isEmpty else { return rect }
            let candidates = [
                rect.divided(atDistance: cut.minX - rect.minX, from: .minXEdge).slice,
                rect.divided(atDistance: rect.maxX - cut.maxX, from: .maxXEdge).slice,
                rect.divided(atDistance: cut.minY - rect.minY, from: .minYEdge).slice,
                rect.divided(atDistance: rect.maxY - cut.maxY, from: .maxYEdge).slice
            ]
            return candidates.max { $0.width * $0.height < $1.width * $1.height } ?? rect
        }
    }
}
