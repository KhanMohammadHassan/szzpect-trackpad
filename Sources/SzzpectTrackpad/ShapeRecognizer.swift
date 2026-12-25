import Foundation
import CoreGraphics

enum DrawnShape: String, CaseIterable, Identifiable {
    case circle
    case square
    case swipeRight
    case swipeLeft
    case swipeUp
    case swipeDown
    case checkV
    case caretUp
    case zigzagZ
    case shapeL

    var id: String { rawValue }

    var glyph: String {
        switch self {
        case .circle: return "○"
        case .square: return "□"
        case .swipeRight: return "→"
        case .swipeLeft: return "←"
        case .swipeUp: return "↑"
        case .swipeDown: return "↓"
        case .checkV: return "∨"
        case .caretUp: return "∧"
        case .zigzagZ: return "Z"
        case .shapeL: return "L"
        }
    }

    var displayName: String {
        switch self {
        case .circle: return "Circle (○)"
        case .square: return "Square (□)"
        case .swipeRight: return "Line Right (→)"
        case .swipeLeft: return "Line Left (←)"
        case .swipeUp: return "Line Up (↑)"
        case .swipeDown: return "Line Down (↓)"
        case .checkV: return "Check / V (∨)"
        case .caretUp: return "Caret (∧)"
        case .zigzagZ: return "Zigzag (Z)"
        case .shapeL: return "L-Shape (L)"
        }
    }

    var defaultAction: TrackpadAction {
        switch self {
        case .circle: return .missionControl
        case .square: return .cycleInkColor
        case .swipeRight: return .nextSpace
        case .swipeLeft: return .previousSpace
        case .swipeUp: return .showDesktop
        case .swipeDown: return .appExpose
        case .checkV: return .playPause
        case .caretUp: return .spotlight
        case .zigzagZ: return .toggleMute
        case .shapeL: return .screenshotSelection
        }
    }
}

enum ShapeRecognizer {
    /// Recognizes clean single-stroke shapes in normalized [0, 1] x [0, 1] canvas space
    /// (origin at bottom-left). Resamples to 32 equidistant points so fast and slow strokes match identically.
    static func recognize(_ rawPoints: [CGPoint]) -> DrawnShape? {
        guard rawPoints.count >= 5 else { return nil }

        let totalRaw = pathLength(rawPoints)
        guard totalRaw >= 0.14 else { return nil }

        let boundsRaw = boundingBox(rawPoints)
        guard hypot(boundsRaw.width, boundsRaw.height) >= 0.11 else { return nil }

        let points = resample(smooth(simplify(rawPoints, minDistance: 0.010)), count: 32)
        guard points.count >= 12 else { return nil }

        let totalLength = pathLength(points)
        let bounds = boundingBox(points)
        let diagonal = hypot(bounds.width, bounds.height)
        guard diagonal >= 0.11, totalLength >= 0.14 else { return nil }

        let start = points.first!
        let end = points.last!
        let startToEnd = hypot(end.x - start.x, end.y - start.y)

        // 1. Closed loop -> Circle vs Square
        let centroid = computeCentroid(points)
        let winding = abs(totalWindingAngle(points, center: centroid))
        if startToEnd < diagonal * 0.44 && winding >= (240.0 * .pi / 180.0) {
            let cornerRatio = squarenessScore(points, bounds: bounds)
            let circularity = radiusStdDevRatio(points, center: centroid)
            if cornerRatio > 0.72 && circularity > 0.13 {
                return .square
            }
            if circularity < 0.46 {
                return .circle
            }
        }

        // 2. Z / Zigzag: top-left -> right -> down-left -> right
        if detectZ(points, bounds: bounds, totalLength: totalLength) {
            return .zigzagZ
        }

        // 3. L-Shape: vertical down leg + horizontal right leg
        if detectL(points, bounds: bounds) {
            return .shapeL
        }

        // 4. V / Check: descends to clear valley, rises up-right
        if let lowestIdx = points.indices.min(by: { points[$0].y < points[$1].y }),
           lowestIdx >= 3 && lowestIdx <= points.count - 4 {
            let lowest = points[lowestIdx]
            let dropLeft = start.y - lowest.y
            let riseRight = end.y - lowest.y
            let goesRight = (end.x - start.x) > 0.05
            if dropLeft > 0.10 && riseRight > 0.10 && goesRight {
                let firstHalf = hypot(lowest.x - start.x, lowest.y - start.y)
                let secondHalf = hypot(end.x - lowest.x, end.y - lowest.y)
                if (firstHalf + secondHalf) > totalLength * 0.75 {
                    return .checkV
                }
            }
        }

        // 5. Caret (^): climbs to clear peak, descends down-right
        if let highestIdx = points.indices.max(by: { points[$0].y < points[$1].y }),
           highestIdx >= 3 && highestIdx <= points.count - 4 {
            let peak = points[highestIdx]
            let riseLeft = peak.y - start.y
            let dropRight = peak.y - end.y
            let goesRight = (end.x - start.x) > 0.05
            if riseLeft > 0.10 && dropRight > 0.10 && goesRight {
                let firstHalf = hypot(peak.x - start.x, peak.y - start.y)
                let secondHalf = hypot(end.x - peak.x, end.y - peak.y)
                if (firstHalf + secondHalf) > totalLength * 0.75 {
                    return .caretUp
                }
            }
        }

        // 6. Straight directional swipe
        let dx = end.x - start.x
        let dy = end.y - start.y
        let directDist = hypot(dx, dy)
        let straightness = directDist / totalLength
        if straightness >= 0.76 && directDist >= 0.16 {
            if abs(dx) >= abs(dy) {
                return dx > 0 ? .swipeRight : .swipeLeft
            } else {
                return dy > 0 ? .swipeUp : .swipeDown
            }
        }

        return nil
    }

    private static func resample(_ points: [CGPoint], count: Int) -> [CGPoint] {
        guard points.count >= 2, count >= 4 else { return points }
        let total = pathLength(points)
        guard total > 0 else { return points }
        let interval = total / CGFloat(count - 1)
        var D: CGFloat = 0
        var src = points
        var out = [src[0]]
        var i = 1
        while i < src.count {
            let d = hypot(src[i].x - src[i - 1].x, src[i].y - src[i - 1].y)
            if D + d >= interval && d > 0 {
                let t = (interval - D) / d
                let q = CGPoint(
                    x: src[i - 1].x + t * (src[i].x - src[i - 1].x),
                    y: src[i - 1].y + t * (src[i].y - src[i - 1].y)
                )
                out.append(q)
                src.insert(q, at: i)
                D = 0
            } else {
                D += d
            }
            i += 1
        }
        if out.count < count, let last = points.last {
            out.append(last)
        }
        return out
    }

    private static func squarenessScore(_ points: [CGPoint], bounds: CGRect) -> CGFloat {
        guard bounds.width > 0.08, bounds.height > 0.08 else { return 0 }
        let aspect = min(bounds.width, bounds.height) / max(bounds.width, bounds.height)
        guard aspect > 0.45 else { return 0 }
        var nearEdge = 0
        let tolX = bounds.width * 0.16
        let tolY = bounds.height * 0.16
        for p in points {
            let onEdge =
                abs(p.x - bounds.minX) <= tolX ||
                abs(p.x - bounds.maxX) <= tolX ||
                abs(p.y - bounds.minY) <= tolY ||
                abs(p.y - bounds.maxY) <= tolY
            if onEdge { nearEdge += 1 }
        }
        return CGFloat(nearEdge) / CGFloat(points.count)
    }

    private static func detectZ(_ points: [CGPoint], bounds: CGRect, totalLength: CGFloat) -> Bool {
        guard bounds.width > 0.11, bounds.height > 0.11, totalLength > 0.32 else { return false }
        let topBand = points.indices.filter { points[$0].y > bounds.maxY - bounds.height * 0.30 }
        let botBand = points.indices.filter { points[$0].y < bounds.minY + bounds.height * 0.30 }
        guard let trIdx = topBand.max(by: { points[$0].x < points[$1].x }),
              let blIdx = botBand.min(by: { points[$0].x < points[$1].x }),
              trIdx > 2, blIdx > trIdx + 2, blIdx < points.count - 3 else {
            return false
        }
        let start = points.first!
        let tr = points[trIdx]
        let bl = points[blIdx]
        let end = points.last!
        return (tr.x - start.x) > bounds.width * 0.46
            && (tr.x - bl.x) > bounds.width * 0.44
            && (tr.y - bl.y) > bounds.height * 0.50
            && (end.x - bl.x) > bounds.width * 0.46
    }

    private static func detectL(_ points: [CGPoint], bounds: CGRect) -> Bool {
        guard bounds.width > 0.11, bounds.height > 0.11 else { return false }
        let start = points.first!
        let end = points.last!
        guard start.y - end.y > bounds.height * 0.55,
              end.x - start.x > bounds.width * 0.55 else {
            return false
        }
        let targetCorner = CGPoint(x: start.x, y: end.y)
        guard let cornerIdx = points.indices.min(by: {
            hypot(points[$0].x - targetCorner.x, points[$0].y - targetCorner.y) <
            hypot(points[$1].x - targetCorner.x, points[$1].y - targetCorner.y)
        }), cornerIdx > 3, cornerIdx < points.count - 4 else {
            return false
        }
        let corner = points[cornerIdx]
        let firstLegVertical = abs(corner.x - start.x) < bounds.width * 0.26 && (start.y - corner.y) > bounds.height * 0.52
        let secondLegHorizontal = abs(end.y - corner.y) < bounds.height * 0.26 && (end.x - corner.x) > bounds.width * 0.52
        return firstLegVertical && secondLegHorizontal
    }

    private static func simplify(_ points: [CGPoint], minDistance: CGFloat) -> [CGPoint] {
        guard let first = points.first else { return [] }
        var result = [first]
        for p in points.dropFirst() {
            if let last = result.last, hypot(p.x - last.x, p.y - last.y) >= minDistance {
                result.append(p)
            }
        }
        if let last = points.last, let resLast = result.last, resLast != last {
            result.append(last)
        }
        return result
    }

    private static func smooth(_ points: [CGPoint]) -> [CGPoint] {
        guard points.count >= 4 else { return points }
        var out = [points[0]]
        for i in 1..<(points.count - 1) {
            let prev = points[i - 1]
            let curr = points[i]
            let next = points[i + 1]
            out.append(CGPoint(
                x: (prev.x + curr.x * 2 + next.x) / 4.0,
                y: (prev.y + curr.y * 2 + next.y) / 4.0
            ))
        }
        out.append(points.last!)
        return out
    }

    private static func pathLength(_ points: [CGPoint]) -> CGFloat {
        var total: CGFloat = 0
        for i in 1..<points.count {
            total += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
        }
        return total
    }

    private static func boundingBox(_ points: [CGPoint]) -> CGRect {
        var minX = CGFloat.greatestFiniteMagnitude
        var maxX = -CGFloat.greatestFiniteMagnitude
        var minY = CGFloat.greatestFiniteMagnitude
        var maxY = -CGFloat.greatestFiniteMagnitude
        for p in points {
            minX = min(minX, p.x)
            maxX = max(maxX, p.x)
            minY = min(minY, p.y)
            maxY = max(maxY, p.y)
        }
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    private static func computeCentroid(_ points: [CGPoint]) -> CGPoint {
        var sx: CGFloat = 0
        var sy: CGFloat = 0
        for p in points {
            sx += p.x
            sy += p.y
        }
        let c = CGFloat(points.count)
        return CGPoint(x: sx / c, y: sy / c)
    }

    private static func totalWindingAngle(_ points: [CGPoint], center: CGPoint) -> CGFloat {
        var total: CGFloat = 0
        for i in 1..<points.count {
            let a1 = atan2(points[i - 1].y - center.y, points[i - 1].x - center.x)
            let a2 = atan2(points[i].y - center.y, points[i].x - center.x)
            var delta = a2 - a1
            while delta > .pi { delta -= 2 * .pi }
            while delta < -.pi { delta += 2 * .pi }
            total += delta
        }
        return total
    }

    private static func radiusStdDevRatio(_ points: [CGPoint], center: CGPoint) -> CGFloat {
        let radii = points.map { hypot($0.x - center.x, $0.y - center.y) }
        guard let avg = radii.isEmpty ? nil : radii.reduce(0, +) / CGFloat(radii.count),
              avg > 0.035 else {
            return 1.0
        }
        let variance = radii.reduce(0) { $0 + pow($1 - avg, 2) } / CGFloat(radii.count)
        return sqrt(variance) / avg
    }
}
