import SwiftUI

private let solidKinds: Set<String> = ["rectangular-prism", "cylinder", "cone", "pyramid", "sphere"]

struct GeometryCanvas: View {
    var figure: Figure
    @State private var canvasWidth: CGFloat = 320

    var body: some View {
        let planeOnly = !figure.shapes.isEmpty && figure.shapes.allSatisfy { !solidKinds.contains($0.kind) }
        let solidsOnly = !figure.shapes.isEmpty && figure.shapes.allSatisfy { solidKinds.contains($0.kind) }
        let tall = figure.shapes.contains { solidKinds.contains($0.kind) } || figure.shapes.count >= 6
        let canvasHeight = planeOnly
            ? planeCanvasHeight(figure.shapes, width: canvasWidth, tightY: true)
            : (solidsOnly ? solidCanvasHeight(figure.shapes, width: canvasWidth) : (tall ? 300 : 260))
        Canvas { context, size in
            guard !figure.shapes.isEmpty else { return }
            var context = context
            let scene = GeoScene()
            let solids = figure.shapes.filter { solidKinds.contains($0.kind) }
            let planes = figure.shapes.filter { !solidKinds.contains($0.kind) }
            if !planes.isEmpty {
                let map = geometryMap(planes, size: size, tightY: planeOnly)
                planes.forEach { drawPlaneShape(&context, size: size, scene: scene, shape: $0, map: map) }
            }
            if !solids.isEmpty {
                if planes.isEmpty {
                    drawSolidsTight(&context, size: size, scene: scene, solids: solids)
                } else {
                    for (index, shape) in solids.enumerated() {
                        if solids.count == 1 {
                            drawSolid(&context, size: size, scene: scene, shape: shape, center: CGPoint(x: size.width / 2, y: size.height / 2), scale: min(size.width, size.height) * 0.38)
                        } else {
                            let slot = size.height / CGFloat(solids.count)
                            drawSolid(&context, size: size, scene: scene, shape: shape, center: CGPoint(x: size.width / 2, y: slot * CGFloat(index) + slot / 2), scale: min(size.width, slot) * 0.38)
                        }
                    }
                }
            }
            flushGeoLabels(&context, size: size, scene: scene)
        }
        .frame(maxWidth: .infinity)
        .frame(height: canvasHeight)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { canvasWidth = geo.size.width }
                    .onChange(of: geo.size.width) { canvasWidth = $0 }
            }
        )
    }
}

private struct GeoStroke {
    var a: CGPoint
    var b: CGPoint
}

private struct PendingGeoLabel {
    var text: String
    var at: CGPoint
    var color: Color
    var align: FigureAlign
    var prefer: CGPoint
    var stayOnPrefer: Bool = false
    var sideA: CGPoint? = nil
    var sideB: CGPoint? = nil
    var segmentMid: CGPoint? = nil
}

private final class GeoScene {
    var strokes: [GeoStroke] = []
    var labels: [PendingGeoLabel] = []

    func addStroke(_ a: CGPoint, _ b: CGPoint) { strokes.append(GeoStroke(a: a, b: b)) }

    func addCircle(_ center: CGPoint, _ radius: CGFloat, steps: Int = 48) {
        var prev = CGPoint(x: center.x + radius, y: center.y)
        for i in 1...steps {
            let ang = CGFloat(2 * Double.pi * Double(i) / Double(steps))
            let next = CGPoint(x: center.x + radius * cos(ang), y: center.y + radius * sin(ang))
            addStroke(prev, next)
            prev = next
        }
    }

    func addArc(_ center: CGPoint, _ radius: CGFloat, _ startDeg: CGFloat, _ sweepDeg: CGFloat, steps: Int = 24) {
        let count = max(6, steps)
        let prevAngle = Double(startDeg) * .pi / 180
        var prev = CGPoint(x: center.x + radius * CGFloat(cos(prevAngle)), y: center.y + radius * CGFloat(sin(prevAngle)))
        for i in 1...count {
            let ang = Double(startDeg + sweepDeg * CGFloat(i) / CGFloat(count)) * .pi / 180
            let next = CGPoint(x: center.x + radius * CGFloat(cos(ang)), y: center.y + radius * CGFloat(sin(ang)))
            addStroke(prev, next)
            prev = next
        }
    }

    func addOval(_ center: CGPoint, _ rx: CGFloat, _ ry: CGFloat, steps: Int = 40) {
        var prev = CGPoint(x: center.x + rx, y: center.y)
        for i in 1...steps {
            let ang = CGFloat(2 * Double.pi * Double(i) / Double(steps))
            let next = CGPoint(x: center.x + rx * cos(ang), y: center.y + ry * sin(ang))
            addStroke(prev, next)
            prev = next
        }
    }

    func addPolyline(_ points: [CGPoint], closed: Bool) {
        guard points.count >= 2 else { return }
        for i in 0..<points.count - 1 { addStroke(points[i], points[i + 1]) }
        if closed { addStroke(points.last!, points.first!) }
    }
}

private func inkLine(_ context: inout GraphicsContext, scene: GeoScene, color: Color, start: CGPoint, end: CGPoint, width: CGFloat, dash: [CGFloat]? = nil) {
    strokeLine(&context, color, start, end, width, dash: dash)
    scene.addStroke(start, end)
}

private func segmentHitsBox(_ a: CGPoint, _ b: CGPoint, _ box: FigureLabelBox, _ pad: CGFloat) -> Bool {
    let left = box.left - pad
    let top = box.top - pad
    let right = box.right + pad
    let bottom = box.bottom + pad
    if max(a.x, b.x) < left || min(a.x, b.x) > right || max(a.y, b.y) < top || min(a.y, b.y) > bottom { return false }
    func inside(_ p: CGPoint) -> Bool { p.x >= left && p.x <= right && p.y >= top && p.y <= bottom }
    if inside(a) || inside(b) { return true }
    func crosses(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ p4: CGPoint) -> Bool {
        let d = (p2.x - p1.x) * (p4.y - p3.y) - (p2.y - p1.y) * (p4.x - p3.x)
        if abs(d) < 1e-5 { return false }
        let t = ((p3.x - p1.x) * (p4.y - p3.y) - (p3.y - p1.y) * (p4.x - p3.x)) / d
        let u = ((p3.x - p1.x) * (p2.y - p1.y) - (p3.y - p1.y) * (p2.x - p1.x)) / d
        return t >= 0 && t <= 1 && u >= 0 && u <= 1
    }
    let tl = CGPoint(x: left, y: top)
    let tr = CGPoint(x: right, y: top)
    let br = CGPoint(x: right, y: bottom)
    let bl = CGPoint(x: left, y: bottom)
    return crosses(a, b, tl, tr) || crosses(a, b, tr, br) || crosses(a, b, br, bl) || crosses(a, b, bl, tl)
}

private let geoLabelSize: CGFloat = 16
private let geoLabelClearance: CGFloat = 4

private func labelStrokePad() -> CGFloat { geoLabelClearance }

private func flushGeoLabels(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene) {
    var placed: [FigureLabelBox] = []
    for label in scene.labels {
        let chosen = placeGeoLabel(label, strokes: scene.strokes, placed: placed, size: size)
        drawLabel(&context, size: size, text: label.text, at: chosen, color: label.color, align: label.align, textSize: geoLabelSize, halo: false, clamp: true)
        placed.append(measureFigureLabel(label.text, at: chosen, align: label.align, textSize: geoLabelSize))
    }
}

private func placeGeoLabel(_ label: PendingGeoLabel, strokes: [GeoStroke], placed: [FigureLabelBox], size: CGSize) -> CGPoint {
    let originBox = measureFigureLabel(label.text, at: label.at, align: label.align, textSize: geoLabelSize)
    let reach = max(originBox.right - originBox.left, originBox.bottom - originBox.top) + 18
    var candidates = [label.at]
    let preferLen = hypot(label.prefer.x, label.prefer.y)
    let ux = preferLen > 0.1 ? label.prefer.x / preferLen : 0
    let uy = preferLen > 0.1 ? label.prefer.y / preferLen : 0
    if let mid = label.segmentMid {
        // Height labels stay beside their segment. If the preferred side is
        // blocked by a nearby side, try the other side before walking away.
        let baseDist = hypot(label.at.x - mid.x, label.at.y - 3 - mid.y)
        candidates.append(CGPoint(x: mid.x - ux * baseDist, y: mid.y - uy * baseDist + 3))
        if preferLen > 0.1 {
            var extra: CGFloat = 4
            while extra <= 36 {
                candidates.append(CGPoint(x: label.at.x + ux * extra, y: label.at.y + uy * extra))
                candidates.append(CGPoint(x: mid.x - ux * (baseDist + extra), y: mid.y - uy * (baseDist + extra) + 3))
                extra += 4
            }
            let sx = -uy, sy = ux
            for slide: CGFloat in [-24, -16, -8, 8, 16, 24] {
                candidates.append(CGPoint(x: label.at.x + sx * slide, y: label.at.y + sy * slide))
                candidates.append(CGPoint(x: mid.x - ux * baseDist + sx * slide, y: mid.y - uy * baseDist + sy * slide + 3))
            }
        }
    } else if preferLen > 0.1 {
        var dist: CGFloat = 4
        let maxPrefer = label.stayOnPrefer ? reach + 24 : reach + 36
        while dist <= maxPrefer {
            candidates.append(CGPoint(x: label.at.x + ux * dist, y: label.at.y + uy * dist))
            dist += 4
        }
    }
    if !label.stayOnPrefer {
        var dist: CGFloat = 5
        while dist <= reach + 28 {
            for step in 0..<16 {
                let ang = Double(step) * (.pi / 8)
                candidates.append(CGPoint(x: label.at.x + dist * CGFloat(cos(ang)), y: label.at.y + dist * CGFloat(sin(ang))))
            }
            dist += 5
        }
    }
    let origin = clampFigureLabelAt(label.text, at: label.at, align: label.align, textSize: geoLabelSize, canvasWidth: size.width, canvasHeight: size.height)
    let originHitsStroke = strokes.contains {
        segmentHitsBox($0.a, $0.b, measureFigureLabel(label.text, at: origin, align: label.align, textSize: geoLabelSize), labelStrokePad())
    }
    var best = origin
    var bestHits = Int.max
    var bestMove = CGFloat.greatestFiniteMagnitude
    func staysOutsideSide(_ at: CGPoint) -> Bool {
        guard let a = label.sideA, let b = label.sideB else { return true }
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let outward = label.prefer
        let len = hypot(outward.x, outward.y)
        guard len > 0.1 else { return true }
        return ((at.x - mid.x) * outward.x + (at.y - mid.y) * outward.y) / len > 4
    }
    func consider(_ candidate: CGPoint) -> CGPoint? {
        let clamped = clampFigureLabelAt(label.text, at: candidate, align: label.align, textSize: geoLabelSize, canvasWidth: size.width, canvasHeight: size.height)
        let box = measureFigureLabel(label.text, at: clamped, align: label.align, textSize: geoLabelSize)
        let strokeHits = strokes.filter { segmentHitsBox($0.a, $0.b, box, labelStrokePad()) }.count
        let labelHits = placed.filter { box.overlaps($0, pad: 4) }.count
        let crossedStroke = label.segmentMid == nil && !originHitsStroke && strokes.contains { segmentCrossesSegment(origin, clamped, $0.a, $0.b) }
        let outside = staysOutsideSide(clamped)
        // A label must not cut a side.
        if strokeHits == 0 && labelHits == 0 && !crossedStroke && outside { return clamped }
        let hits = strokeHits + labelHits + (crossedStroke ? 1 : 0) + (outside ? 0 : 1)
        let move = hypot(clamped.x - origin.x, clamped.y - origin.y)
        if hits < bestHits || (hits == bestHits && move < bestMove) {
            best = clamped
            bestHits = hits
            bestMove = move
        }
        return nil
    }
    for candidate in candidates {
        if let chosen = consider(candidate) { return chosen }
    }
    if label.segmentMid == nil, preferLen > 0.1 {
        var dist = reach + 40
        while dist <= reach + 80 {
            if let chosen = consider(CGPoint(x: label.at.x + ux * dist, y: label.at.y + uy * dist)) { return chosen }
            dist += 4
        }
    }
    return best
}

private func segmentCrossesSegment(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
    let d1 = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
    let d2 = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x)
    let d3 = (d.x - c.x) * (a.y - c.y) - (d.y - c.y) * (a.x - c.x)
    let d4 = (d.x - c.x) * (b.y - c.y) - (d.y - c.y) * (b.x - c.x)
    return d1 * d2 < 0 && d3 * d4 < 0
}

private struct GeoMap {
    var left: CGFloat
    var top: CGFloat
    var width: CGFloat
    var height: CGFloat
    var xMin: Double
    var xMax: Double
    var yMin: Double
    var yMax: Double

    func toScreen(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(
            x: left + CGFloat((x - xMin) / (xMax - xMin)) * width,
            y: top + CGFloat((yMax - y) / (yMax - yMin)) * height
        )
    }
}

private struct PlaneBounds {
    var xMin: Double
    var xMax: Double
    var yMin: Double
    var yMax: Double
    var xSpan: Double { max(xMax - xMin, 1) }
    var ySpan: Double { max(yMax - yMin, 1) }
}

private let geoPadLeft: CGFloat = 28
private let geoPadRight: CGFloat = 28
private let geoPadTop: CGFloat = 32
private let geoPadBottom: CGFloat = 34
private let solidPadLeft: CGFloat = 26
private let solidPadRight: CGFloat = 30
private let solidPadTop: CGFloat = 34
private let solidPadBottom: CGFloat = 24
private let solidStackGap: CGFloat = 28
private let solidLabelRoom: CGFloat = 22
private let solidMaxWidthFraction: CGFloat = 0.72

private func planeBounds(_ shapes: [GeometryShape], tightY: Bool = false) -> PlaneBounds {
    var xs: [Double] = []
    var ys: [Double] = []
    func add(_ x: Double?, _ y: Double?) {
        if let x, let y { xs.append(x); ys.append(y) }
    }
    for shape in shapes {
        switch shape.kind {
        case "parallel-transversal", "crossing-lines", "pythagorean-square", "right-triangle":
            xs += [0, 10]; ys += [0, 8]
        case "circle", "sector", "arc":
            let r = shape.radius ?? 1
            add((shape.x ?? 0) - r, (shape.y ?? 0) - r)
            add((shape.x ?? 0) + r, (shape.y ?? 0) + r)
        case "polygon":
            shape.vertices.forEach { add($0.x, $0.y) }
        default:
            add(shape.x, shape.y)
            add(shape.x1, shape.y1)
            add(shape.x2, shape.y2)
            add(shape.x3, shape.y3)
        }
    }
    if xs.isEmpty { xs = [0, 10]; ys = [0, 8] }
    var xMin = xs.min() ?? 0
    var xMax = xs.max() ?? 10
    var yMin = ys.min() ?? 0
    var yMax = ys.max() ?? 8
    if xMax - xMin < 1 { xMin -= 0.5; xMax += 0.5 }
    if yMax - yMin < 1 { yMin -= 0.5; yMax += 0.5 }
    let padX = (xMax - xMin) * (tightY ? 0.10 : 0.16)
    let padY = (yMax - yMin) * (tightY ? 0.08 : 0.18)
    return PlaneBounds(xMin: xMin - padX, xMax: xMax + padX, yMin: yMin - padY, yMax: yMax + padY)
}

private func planeCanvasHeight(_ shapes: [GeometryShape], width: CGFloat, tightY: Bool) -> CGFloat {
    let bounds = planeBounds(shapes, tightY: tightY)
    let availW = max(width - geoPadLeft - geoPadRight, 1)
    let scale = availW / CGFloat(bounds.xSpan)
    return max(scale * CGFloat(bounds.ySpan) + geoPadTop + geoPadBottom, 148)
}

private func solidHalfWidth(_ kind: String) -> CGFloat {
    switch kind {
    case "rectangular-prism": return 1.15 / 2 + 0.55
    case "cylinder": return 0.85
    case "cone": return 0.90
    case "pyramid": return 1.20 / 2 + 0.45
    case "sphere": return 0.95
    default: return 1
    }
}

private func solidTop(_ kind: String) -> CGFloat {
    switch kind {
    case "rectangular-prism": return 0.85 / 2 + 0.55
    case "cylinder": return 1.15 / 2 + 0.52
    case "cone": return 0.85
    case "pyramid": return 0.85
    case "sphere": return 0.95
    default: return 1
    }
}

private func solidBottom(_ kind: String) -> CGFloat {
    switch kind {
    case "rectangular-prism": return 0.85 / 2
    case "cylinder": return 1.15 / 2 + 0.52
    case "cone": return 0.55 + 0.28
    case "pyramid": return 0.45
    case "sphere": return 0.95
    default: return 1
    }
}

private func solidBottomPx(_ shape: GeometryShape, scale: CGFloat) -> CGFloat {
    let drawn = solidBottom(shape.kind) * scale
    let labelRoom: CGFloat = shape.kind == "pyramid" && !shape.labels.isEmpty ? solidLabelRoom : 0
    return drawn + labelRoom
}

private func solidDrawHeight(_ shape: GeometryShape, scale: CGFloat) -> CGFloat {
    solidTop(shape.kind) * scale + solidBottomPx(shape, scale: scale)
}

private func solidScale(_ shapes: [GeometryShape], width: CGFloat) -> CGFloat {
    let maxHalfW = max(shapes.map { solidHalfWidth($0.kind) }.max() ?? 1, 0.1)
    let avail = max(min(width - solidPadLeft - solidPadRight, width * solidMaxWidthFraction), 1)
    return max(avail / (maxHalfW * 2), 1)
}

private func solidCanvasHeight(_ shapes: [GeometryShape], width: CGFloat) -> CGFloat {
    let scale = solidScale(shapes, width: width)
    let drawH = shapes.reduce(CGFloat(0)) { $0 + solidDrawHeight($1, scale: scale) }
    let gap = shapes.count > 1 ? solidStackGap * CGFloat(shapes.count - 1) : 0
    return solidPadTop + solidPadBottom + drawH + gap
}

private func drawSolidsTight(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, solids: [GeometryShape]) {
    let scale = solidScale(solids, width: size.width)
    var y = solidPadTop
    for (index, shape) in solids.enumerated() {
        let top = solidTop(shape.kind) * scale
        let bot = solidBottomPx(shape, scale: scale)
        drawSolid(&context, size: size, scene: scene, shape: shape, center: CGPoint(x: size.width / 2, y: y + top), scale: scale)
        y += top + bot
        if index < solids.count - 1 { y += solidStackGap }
    }
}

private func geometryMap(_ shapes: [GeometryShape], size: CGSize, tightY: Bool = false) -> GeoMap {
    let bounds = planeBounds(shapes, tightY: tightY)
    let availW = size.width - geoPadLeft - geoPadRight
    let availH = size.height - geoPadTop - geoPadBottom
    let scale = min(availW / CGFloat(bounds.xSpan), availH / CGFloat(bounds.ySpan))
    let plotW = scale * CGFloat(bounds.xSpan)
    let plotH = scale * CGFloat(bounds.ySpan)
    return GeoMap(left: geoPadLeft + (availW - plotW) / 2, top: geoPadTop + (availH - plotH) / 2, width: plotW, height: plotH, xMin: bounds.xMin, xMax: bounds.xMax, yMin: bounds.yMin, yMax: bounds.yMax)
}

private func drawPlaneShape(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, shape: GeometryShape, map: GeoMap) {
    let color = colorNamed(shape.color, fallback: Palette.navy)
    switch shape.kind {
    case "point":
        let pos = map.toScreen(shape.x ?? 0, shape.y ?? 0)
        fillCircle(&context, color, pos, 3.5)
        fillCircle(&context, Palette.card, pos, 1.5)
        if let label = shape.label {
            drawGeoLabel(scene, label, CGPoint(x: pos.x + 8, y: pos.y - 8), Palette.ink, .left, CGPoint(x: 1, y: -1))
        }
    case "segment":
        drawSegmentShape(&context, scene: scene, shape: shape, map: map, color: color, extendStart: false, extendEnd: false, arrowEnd: false)
    case "ray":
        drawSegmentShape(&context, scene: scene, shape: shape, map: map, color: color, extendStart: false, extendEnd: true, arrowEnd: true)
    case "line":
        drawSegmentShape(&context, scene: scene, shape: shape, map: map, color: color, extendStart: true, extendEnd: true, arrowEnd: true)
    case "angle":
        drawAngleShape(&context, scene: scene, shape: shape, map: map, color: color)
    case "polygon":
        drawPolygonShape(&context, scene: scene, shape: shape, map: map, color: color)
    case "circle":
        drawCircleShape(&context, scene: scene, shape: shape, map: map, color: color)
    case "sector":
        drawSectorShape(&context, scene: scene, shape: shape, map: map, color: color, fill: true)
    case "arc":
        drawSectorShape(&context, scene: scene, shape: shape, map: map, color: color, fill: false)
    case "label":
        if let label = shape.label {
            drawGeoLabel(scene, label, map.toScreen(shape.x ?? 0, shape.y ?? 0), colorNamed(shape.color, fallback: Palette.ink), .center, .zero)
        }
    case "parallel-transversal":
        drawParallelTransversal(&context, size: size, scene: scene, shape: shape)
    case "crossing-lines":
        drawCrossingLines(&context, size: size, scene: scene, shape: shape)
    case "right-triangle":
        drawRightTrianglePreset(&context, size: size, scene: scene, shape: shape)
    case "pythagorean-square":
        drawPythagoreanSquare(&context, size: size, scene: scene, shape: shape)
    default:
        break
    }
}

private func drawGeoLabel(_ scene: GeoScene, _ text: String, _ at: CGPoint, _ color: Color, _ align: FigureAlign, _ prefer: CGPoint, stayOnPrefer: Bool = false, sideA: CGPoint? = nil, sideB: CGPoint? = nil, segmentMid: CGPoint? = nil) {
    scene.labels.append(PendingGeoLabel(text: text, at: at, color: color, align: align, prefer: prefer, stayOnPrefer: stayOnPrefer, sideA: sideA, sideB: sideB, segmentMid: segmentMid))
}

private func drawSegmentShape(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, map: GeoMap, color: Color, extendStart: Bool, extendEnd: Bool, arrowEnd: Bool) {
    let a = map.toScreen(shape.x1 ?? 0, shape.y1 ?? 0)
    let b = map.toScreen(shape.x2 ?? 1, shape.y2 ?? 0)
    let start = extendStart ? extendPoint(b, a, 21) : a
    let end = extendEnd ? extendPoint(a, b, 21) : b
    inkLine(&context, scene: scene, color: color, start: start, end: end, width: 2, dash: shape.dashed ? [5, 4] : nil)
    if extendStart || shape.arrows { drawArrowHead(&context, scene: scene, tip: start, from: b, color: color) }
    if arrowEnd || shape.arrows { drawArrowHead(&context, scene: scene, tip: end, from: a, color: color) }
    if !extendStart { fillCircle(&context, color, a, 3) }
    if !extendEnd { fillCircle(&context, color, b, 3) }
    if shape.ticks > 0 { drawTicks(&context, scene: scene, a: a, b: b, count: shape.ticks, color: color) }
    if let label = shape.label {
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let n = normal(a, b)
        let box = measureFigureLabel(label, at: .zero, align: .center, textSize: geoLabelSize)
        let dist = max(hypot(box.right - box.left, box.bottom - box.top) * 0.35 + labelStrokePad(), 13)
        drawGeoLabel(scene, label, CGPoint(x: mid.x + n.x * dist, y: mid.y + n.y * dist + 3), Palette.ink, .center, n, stayOnPrefer: true, segmentMid: mid)
    }
}

private func drawAngleShape(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, map: GeoMap, color: Color) {
    let v = map.toScreen(shape.x ?? 0, shape.y ?? 0)
    let p1 = map.toScreen(shape.x1 ?? 1, shape.y1 ?? 0)
    let p2 = map.toScreen(shape.x2 ?? 0, shape.y2 ?? 1)
    if shape.rays {
        inkLine(&context, scene: scene, color: color, start: v, end: extendPoint(v, p1, 4), width: 2)
        inkLine(&context, scene: scene, color: color, start: v, end: extendPoint(v, p2, 4), width: 2)
        fillCircle(&context, color, v, 3)
    }
    if shape.rightAngle {
        drawRightAngleMark(&context, scene: scene, v: v, p1: p1, p2: p2, color: Palette.coral)
    } else {
        drawAngleArc(&context, scene: scene, v: v, p1: p1, p2: p2, radius: 14, color: Palette.coral)
    }
    let bis = bisector(v, p1, p2)
    let labelColor = colorNamed(shape.color, fallback: Palette.coral)
    if let measure = shape.measure {
        drawGeoLabel(scene, measure, CGPoint(x: v.x + bis.x * 29, y: v.y + bis.y * 29 + 4), Palette.coral, .center, bis, stayOnPrefer: true)
    }
    if let label = shape.label {
        let minDist: CGFloat = shape.measure != nil ? 43 : 41
        let dist = angleLabelDistance(v, p1, p2, label, minDist)
        drawGeoLabel(scene, label, CGPoint(x: v.x + bis.x * dist, y: v.y + bis.y * dist + 4), labelColor, .center, bis, stayOnPrefer: true)
    }
}

private func angleLabelDistance(_ v: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ text: String, _ minDist: CGFloat) -> CGFloat {
    let bis = bisector(v, p1, p2)
    let ray1 = extendPoint(v, p1, 240)
    let ray2 = extendPoint(v, p2, 240)
    var dist = minDist
    for _ in 0..<18 {
        let at = CGPoint(x: v.x + bis.x * dist, y: v.y + bis.y * dist + 4)
        let box = measureFigureLabel(text, at: at, align: .center, textSize: 16)
        let hitsSide = segmentHitsBox(v, ray1, box, 6) || segmentHitsBox(v, ray2, box, 6)
        if !hitsSide { return dist + 4 }
        dist += 7
    }
    return dist
}

private func drawPolygonShape(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, map: GeoMap, color: Color) {
    guard shape.vertices.count >= 2 else { return }
    let pts = shape.vertices.map { map.toScreen($0.x, $0.y) }
    var path = Path()
    path.move(to: pts[0])
    pts.dropFirst().forEach { path.addLine(to: $0) }
    path.closeSubpath()
    if shape.fill { context.fill(path, with: .color(color.opacity(0.16))) }
    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    scene.addPolyline(pts, closed: true)
    let centroid = CGPoint(x: pts.map(\.x).reduce(0, +) / CGFloat(pts.count), y: pts.map(\.y).reduce(0, +) / CGFloat(pts.count))
    for (index, vertex) in shape.vertices.enumerated() {
        let pos = pts[index]
        fillCircle(&context, color, pos, 2.8)
        if let label = vertex.label {
            let dir = CGPoint(x: pos.x - centroid.x, y: pos.y - centroid.y)
            let len = max(hypot(dir.x, dir.y), 1)
            let outward = CGPoint(x: dir.x / len, y: dir.y / len)
            drawGeoLabel(scene, label, CGPoint(x: pos.x + outward.x * 14, y: pos.y + outward.y * 14 + 3), Palette.ink, .center, outward)
        }
        if shape.rightAngle && index == 0 && pts.count >= 3 {
            let prev = pts[(index - 1 + pts.count) % pts.count]
            let next = pts[(index + 1) % pts.count]
            drawRightAngleMark(&context, scene: scene, v: pos, p1: prev, p2: next, color: Palette.coral)
        }
    }
    for (index, label) in shape.sideLabels.enumerated() where !label.isEmpty && index < pts.count {
        let a = pts[index]
        let b = pts[(index + 1) % pts.count]
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let n = outwardNormal(a, b, centroid)
        let box = measureFigureLabel(label, at: .zero, align: .center, textSize: 16)
        let dist = max(box.right - box.left, box.bottom - box.top) * 0.55 + 11
        drawGeoLabel(scene, label, CGPoint(x: mid.x + n.x * dist, y: mid.y + n.y * dist + 3), Palette.teal, .center, n, sideA: a, sideB: b)
    }
}

private func drawCircleShape(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, map: GeoMap, color: Color) {
    let c = map.toScreen(shape.x ?? 0, shape.y ?? 0)
    let edge = map.toScreen((shape.x ?? 0) + (shape.radius ?? 1), shape.y ?? 0)
    let r = hypot(edge.x - c.x, edge.y - c.y)
    strokeCircle(&context, color, c, r, 2)
    scene.addCircle(c, r)
    if shape.showCenter {
        fillCircle(&context, color, c, 3)
        drawGeoLabel(scene, "O", CGPoint(x: c.x - 13, y: c.y - 10), Palette.ink, .center, CGPoint(x: -1, y: -1))
    }
    if shape.showDiameter {
        inkLine(&context, scene: scene, color: Palette.teal, start: CGPoint(x: c.x - r, y: c.y), end: CGPoint(x: c.x + r, y: c.y), width: 1.8)
        drawGeoLabel(scene, shape.labels.dropFirst().first ?? "diameter", CGPoint(x: c.x, y: c.y + 18), Palette.teal, .center, CGPoint(x: 0, y: 1))
    }
    if shape.showRadius {
        let end = CGPoint(x: c.x + r * 0.72, y: c.y - r * 0.70)
        inkLine(&context, scene: scene, color: Palette.coral, start: c, end: end, width: 1.8)
        let mid = CGPoint(x: (c.x + end.x) / 2, y: (c.y + end.y) / 2)
        let dir = unit(c, end)
        let perp = CGPoint(x: -dir.y, y: dir.x)
        let away = perp.y < 0 ? perp : CGPoint(x: -perp.x, y: -perp.y)
        drawGeoLabel(scene, shape.labels.first ?? shape.label ?? "r", CGPoint(x: mid.x + away.x * 14, y: mid.y + away.y * 14 + 3), Palette.coral, .center, away)
    } else if let label = shape.label {
        drawGeoLabel(scene, label, CGPoint(x: c.x, y: c.y - r - 8), Palette.ink, .center, CGPoint(x: 0, y: -1))
    }
}

private func drawSectorShape(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, map: GeoMap, color: Color, fill: Bool) {
    let c = map.toScreen(shape.x ?? 0, shape.y ?? 0)
    let edge = map.toScreen((shape.x ?? 0) + (shape.radius ?? 1), shape.y ?? 0)
    let r = hypot(edge.x - c.x, edge.y - c.y)
    let start = CGFloat(-(shape.startDeg ?? 0))
    let sweep = CGFloat(-(shape.sweepDeg ?? 60))
    strokeCircle(&context, Palette.muted, c, r, 1.5)
    scene.addCircle(c, r)
    scene.addArc(c, r, start, sweep)
    if fill {
        var path = Path()
        path.move(to: c)
        path.addArc(center: c, radius: r, startAngle: .degrees(Double(start)), endAngle: .degrees(Double(start + sweep)), clockwise: sweep < 0)
        path.closeSubpath()
        context.fill(path, with: .color(color.opacity(0.22)))
    }
    var arc = Path()
    arc.addArc(center: c, radius: r, startAngle: .degrees(Double(start)), endAngle: .degrees(Double(start + sweep)), clockwise: sweep < 0)
    context.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    let a1 = (shape.startDeg ?? 0) * .pi / 180
    let a2 = ((shape.startDeg ?? 0) + (shape.sweepDeg ?? 60)) * .pi / 180
    let p1 = CGPoint(x: c.x + r * CGFloat(cos(a1)), y: c.y - r * CGFloat(sin(a1)))
    let p2 = CGPoint(x: c.x + r * CGFloat(cos(a2)), y: c.y - r * CGFloat(sin(a2)))
    inkLine(&context, scene: scene, color: color, start: c, end: p1, width: 1.8)
    inkLine(&context, scene: scene, color: color, start: c, end: p2, width: 1.8)
    fillCircle(&context, color, c, 3)
    if let measure = shape.measure {
        let mid = ((shape.startDeg ?? 0) + (shape.sweepDeg ?? 60) / 2) * .pi / 180
        let along = CGPoint(x: CGFloat(cos(mid)), y: CGFloat(-sin(mid)))
        drawGeoLabel(scene, measure, CGPoint(x: c.x + r * 0.42 * CGFloat(cos(mid)), y: c.y - r * 0.42 * CGFloat(sin(mid)) + 3), Palette.coral, .center, along)
    }
    if let label = shape.label {
        drawGeoLabel(scene, label, CGPoint(x: c.x, y: c.y + r + 13), Palette.ink, .center, CGPoint(x: 0, y: 1))
    }
}

private func drawParallelTransversal(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, shape: GeometryShape) {
    let left: CGFloat = 36
    let right = size.width - 36
    let y1 = size.height * 0.32
    let y2 = size.height * 0.68
    let tTop = CGPoint(x: size.width * 0.38, y: 18)
    let tBot = CGPoint(x: size.width * 0.62, y: size.height - 18)
    inkLine(&context, scene: scene, color: Palette.navy, start: CGPoint(x: left, y: y1), end: CGPoint(x: right, y: y1), width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: CGPoint(x: left, y: y2), end: CGPoint(x: right, y: y2), width: 2)
    inkLine(&context, scene: scene, color: Palette.teal, start: tTop, end: tBot, width: 2)
    drawArrowHead(&context, scene: scene, tip: CGPoint(x: left, y: y1), from: CGPoint(x: right, y: y1), color: Palette.navy)
    drawArrowHead(&context, scene: scene, tip: CGPoint(x: right, y: y1), from: CGPoint(x: left, y: y1), color: Palette.navy)
    drawArrowHead(&context, scene: scene, tip: CGPoint(x: left, y: y2), from: CGPoint(x: right, y: y2), color: Palette.navy)
    drawArrowHead(&context, scene: scene, tip: CGPoint(x: right, y: y2), from: CGPoint(x: left, y: y2), color: Palette.navy)
    drawGeoLabel(scene, shape.labels.first ?? "l", CGPoint(x: left + 4, y: y1 - 9), Palette.navy, .left, CGPoint(x: 0, y: -1))
    drawGeoLabel(scene, shape.labels.dropFirst().first ?? "m", CGPoint(x: left + 4, y: y2 - 9), Palette.navy, .left, CGPoint(x: 0, y: -1))
    if shape.labels.dropFirst(2).first != "plain" {
        let upper = intersection(tTop, tBot, CGPoint(x: left, y: y1), CGPoint(x: right, y: y1))
        let lower = intersection(tTop, tBot, CGPoint(x: left, y: y2), CGPoint(x: right, y: y2))
        let offsets = [CGPoint(x: -23, y: -17), CGPoint(x: 23, y: -17), CGPoint(x: 25, y: 20), CGPoint(x: -25, y: 20)]
        var n = 1
        for cross in [upper, lower] {
            for off in offsets {
                let text = (shape.givenIndex == n && !(shape.given ?? "").isEmpty) ? "\(n)  \(shape.given!)" : "\(n)"
                drawGeoLabel(scene, text, CGPoint(x: cross.x + off.x, y: cross.y + off.y), shape.givenIndex == n ? Palette.coral : Palette.ink, .center, .zero)
                n += 1
            }
        }
    }
}

private func drawCrossingLines(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, shape: GeometryShape) {
    let c = CGPoint(x: size.width / 2, y: size.height / 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: CGPoint(x: 28, y: size.height * 0.28), end: CGPoint(x: size.width - 28, y: size.height * 0.72), width: 2)
    inkLine(&context, scene: scene, color: Palette.teal, start: CGPoint(x: 28, y: size.height * 0.72), end: CGPoint(x: size.width - 28, y: size.height * 0.28), width: 2)
    let labels = shape.labels.count >= 4 ? shape.labels : ["1", "2", "1", "2"]
    // Two slanted lines make top, right, bottom, and left angles. Place each
    // label on the bisector of that opening so it sits inside the angle.
    let spots = [
        CGPoint(x: c.x, y: c.y - 36),
        CGPoint(x: c.x + 44, y: c.y + 5),
        CGPoint(x: c.x, y: c.y + 42),
        CGPoint(x: c.x - 44, y: c.y + 5),
    ]
    for (index, label) in labels.prefix(4).enumerated() {
        let text = (shape.givenIndex == index + 1 && !(shape.given ?? "").isEmpty) ? shape.given! : label
        drawGeoLabel(scene, text, spots[index], shape.givenIndex == index + 1 ? Palette.coral : Palette.ink, .center, .zero)
    }
}

private func drawRightTrianglePreset(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, shape: GeometryShape) {
    let legA = CGFloat(shape.width ?? 3)
    let legB = CGFloat(shape.height ?? 4)
    let scale = min((size.width - 60) / max(legA, 1), (size.height - 55) / max(legB, 1))
    let ox = (size.width - legA * scale) / 2
    let oy = (size.height + legB * scale) / 2 - 4
    let a = CGPoint(x: ox, y: oy)
    let b = CGPoint(x: ox + legA * scale, y: oy)
    let c = CGPoint(x: ox, y: oy - legB * scale)
    var path = Path()
    path.move(to: a); path.addLine(to: b); path.addLine(to: c); path.closeSubpath()
    context.fill(path, with: .color(Palette.navy.opacity(0.12)))
    context.stroke(path, with: .color(Palette.navy), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    scene.addPolyline([a, b, c], closed: true)
    drawRightAngleMark(&context, scene: scene, v: a, p1: b, p2: c, color: Palette.coral)
    let labels = shape.sideLabels.isEmpty ? shape.labels : shape.sideLabels
    let centroid = CGPoint(x: (a.x + b.x + c.x) / 3, y: (a.y + b.y + c.y) / 3)
    func placeSide(_ label: String, _ p: CGPoint, _ q: CGPoint, _ color: Color) {
        let mid = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
        let n = outwardNormal(p, q, centroid)
        let box = measureFigureLabel(label, at: .zero, align: .center, textSize: 16)
        let dist = max(box.right - box.left, box.bottom - box.top) * 0.55 + 11
        drawGeoLabel(scene, label, CGPoint(x: mid.x + n.x * dist, y: mid.y + n.y * dist + 3), color, .center, n, sideA: p, sideB: q)
    }
    if let first = labels.first { placeSide(first, a, b, Palette.teal) }
    if labels.count > 1 { placeSide(labels[1], a, c, Palette.teal) }
    if labels.count > 2 { placeSide(labels[2], b, c, Palette.coral) }
    if let label = shape.label { drawGeoLabel(scene, label, CGPoint(x: size.width / 2, y: 16), Palette.ink, .center, .zero) }
}

private func drawPythagoreanSquare(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, shape: GeometryShape) {
    let side = min(size.width, size.height) * 0.62
    let left = (size.width - side) / 2
    let top = (size.height - side) / 2
    let a = CGFloat(shape.width ?? 3)
    let b = CGFloat(shape.height ?? 4)
    let t = a / (a + b)
    let p1 = CGPoint(x: left + side * t, y: top)
    let p2 = CGPoint(x: left + side, y: top + side * t)
    let p3 = CGPoint(x: left + side * (1 - t), y: top + side)
    let p4 = CGPoint(x: left, y: top + side * (1 - t))
    context.stroke(Path(CGRect(x: left, y: top, width: side, height: side)), with: .color(Palette.navy), lineWidth: 2)
    scene.addPolyline([CGPoint(x: left, y: top), CGPoint(x: left + side, y: top), CGPoint(x: left + side, y: top + side), CGPoint(x: left, y: top + side)], closed: true)
    var inner = Path()
    inner.move(to: p1); inner.addLine(to: p2); inner.addLine(to: p3); inner.addLine(to: p4); inner.closeSubpath()
    context.fill(inner, with: .color(Palette.teal.opacity(0.16)))
    context.stroke(inner, with: .color(Palette.teal), lineWidth: 1.8)
    scene.addPolyline([p1, p2, p3, p4], closed: true)
    drawGeoLabel(scene, shape.labels.first ?? "a", CGPoint(x: left - 8, y: top + side * t / 2 + 3), Palette.ink, .right, CGPoint(x: -1, y: 0))
    drawGeoLabel(scene, shape.labels.dropFirst().first ?? "b", CGPoint(x: left + side * t / 2, y: top + side + 14), Palette.ink, .center, CGPoint(x: 0, y: 1))
    drawGeoLabel(scene, shape.labels.dropFirst(2).first ?? "c", CGPoint(x: size.width / 2, y: size.height / 2 + 3), Palette.coral, .center, .zero)
}

private func drawSolid(_ context: inout GraphicsContext, size: CGSize, scene: GeoScene, shape: GeometryShape, center: CGPoint, scale: CGFloat) {
    switch shape.kind {
    case "rectangular-prism": drawPrism(&context, scene: scene, shape: shape, center: center, scale: scale)
    case "cylinder": drawCylinder(&context, scene: scene, shape: shape, center: center, scale: scale)
    case "cone": drawCone(&context, scene: scene, shape: shape, center: center, scale: scale)
    case "pyramid": drawPyramid(&context, scene: scene, shape: shape, center: center, scale: scale)
    case "sphere": drawSphere(&context, scene: scene, shape: shape, center: center, scale: scale)
    default: break
    }
}

private func drawPrism(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, center: CGPoint, scale: CGFloat) {
    let w = scale * 1.15, h = scale * 0.85, d = scale * 0.55
    let fl = CGPoint(x: center.x - w / 2, y: center.y + h / 2)
    let fr = CGPoint(x: center.x + w / 2, y: center.y + h / 2)
    let ftr = CGPoint(x: center.x + w / 2, y: center.y - h / 2)
    let ftl = CGPoint(x: center.x - w / 2, y: center.y - h / 2)
    let bl = CGPoint(x: fl.x + d, y: fl.y - d)
    let br = CGPoint(x: fr.x + d, y: fr.y - d)
    let btr = CGPoint(x: ftr.x + d, y: ftr.y - d)
    let btl = CGPoint(x: ftl.x + d, y: ftl.y - d)
    let dash: [CGFloat] = [4, 3.5]
    inkLine(&context, scene: scene, color: Palette.muted, start: fl, end: bl, width: 1.5, dash: dash)
    inkLine(&context, scene: scene, color: Palette.muted, start: bl, end: br, width: 1.5, dash: dash)
    inkLine(&context, scene: scene, color: Palette.muted, start: bl, end: btl, width: 1.5, dash: dash)
    context.fill(Path(CGRect(x: ftl.x, y: ftl.y, width: w, height: h)), with: .color(Palette.navy.opacity(0.10)))
    inkLine(&context, scene: scene, color: Palette.navy, start: fl, end: fr, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: fr, end: ftr, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: ftr, end: ftl, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: ftl, end: fl, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: fr, end: br, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: ftr, end: btr, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: ftl, end: btl, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: br, end: btr, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: btr, end: btl, width: 2)
    if let first = shape.labels.first { drawGeoLabel(scene, first, CGPoint(x: (fl.x + fr.x) / 2, y: fl.y + 14), Palette.teal, .center, CGPoint(x: 0, y: 1)) }
    if shape.labels.count > 1 {
        let heightMid = CGPoint(x: br.x, y: (br.y + btr.y) / 2)
        drawGeoLabel(scene, shape.labels[1], CGPoint(x: heightMid.x + 14, y: heightMid.y), Palette.teal, .center, CGPoint(x: 1, y: 0), stayOnPrefer: true, segmentMid: heightMid)
    }
    if shape.labels.count > 2 { drawGeoLabel(scene, shape.labels[2], CGPoint(x: (fr.x + br.x) / 2 + 8, y: (fr.y + br.y) / 2 + 11), Palette.teal, .center, CGPoint(x: 1, y: 1)) }
    if shape.showDiameter {
        inkLine(&context, scene: scene, color: Palette.coral, start: fl, end: btr, width: 1.5, dash: dash)
        let text = shape.label ?? "space diagonal"
        drawGeoLabel(scene, text, CGPoint(x: (fl.x + btr.x) / 2, y: btr.y - 22), Palette.coral, .center, CGPoint(x: 0, y: -1), stayOnPrefer: true)
    } else if let label = shape.label {
        drawGeoLabel(scene, label, CGPoint(x: center.x, y: center.y - h / 2 - d - 7), Palette.ink, .center, CGPoint(x: 0, y: -1))
    }
}

private func drawCylinder(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, center: CGPoint, scale: CGFloat) {
    let rx = scale * 0.85, ry = scale * 0.52, h = scale * 1.15
    let top = center.y - h / 2
    let bot = center.y + h / 2
    context.fill(Path(ellipseIn: CGRect(x: center.x - rx, y: top - ry, width: rx * 2, height: ry * 2)), with: .color(Palette.navy.opacity(0.10)))
    context.stroke(Path(ellipseIn: CGRect(x: center.x - rx, y: top - ry, width: rx * 2, height: ry * 2)), with: .color(Palette.navy), lineWidth: 2)
    scene.addOval(CGPoint(x: center.x, y: top), rx, ry)
    inkLine(&context, scene: scene, color: Palette.navy, start: CGPoint(x: center.x - rx, y: top), end: CGPoint(x: center.x - rx, y: bot), width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: CGPoint(x: center.x + rx, y: top), end: CGPoint(x: center.x + rx, y: bot), width: 2)
    let base = CGPoint(x: center.x, y: bot)
    context.stroke(ellipseArc(center: base, rx: rx, ry: ry, startDeg: 0, sweepDeg: 180), with: .color(Palette.navy), lineWidth: 2)
    context.stroke(ellipseArc(center: base, rx: rx, ry: ry, startDeg: 180, sweepDeg: 180), with: .color(Palette.muted), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3.5]))
    scene.addOval(CGPoint(x: center.x, y: bot), rx, ry)
    let topCenter = CGPoint(x: center.x, y: top)
    let radiusEnd = CGPoint(x: center.x + rx, y: top)
    inkLine(&context, scene: scene, color: Palette.coral, start: topCenter, end: radiusEnd, width: 1.8)
    fillCircle(&context, Palette.navy, topCenter, 2.5)
    if let first = shape.labels.first {
        let radiusMid = CGPoint(x: center.x + rx / 2, y: top)
        let box = measureFigureLabel(first, at: .zero, align: .center, textSize: geoLabelSize)
        let dist = max((box.bottom - box.top) * 0.55 + geoLabelClearance, 11)
        drawGeoLabel(scene, first, CGPoint(x: radiusMid.x, y: radiusMid.y - dist), Palette.coral, .center, CGPoint(x: 0, y: -1), stayOnPrefer: true, segmentMid: radiusMid)
    }
    if shape.labels.count > 1 {
        let heightMid = CGPoint(x: center.x + rx, y: center.y)
        drawGeoLabel(scene, shape.labels[1], CGPoint(x: heightMid.x + 14, y: heightMid.y), Palette.teal, .center, CGPoint(x: 1, y: 0), stayOnPrefer: true, segmentMid: heightMid)
    }
    if let label = shape.label { drawGeoLabel(scene, label, CGPoint(x: center.x, y: top - ry - 9), Palette.ink, .center, CGPoint(x: 0, y: -1)) }
}

private func drawCone(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, center: CGPoint, scale: CGFloat) {
    let rx = scale * 0.9, ry = scale * 0.28
    let apex = CGPoint(x: center.x, y: center.y - scale * 0.85)
    let base = CGPoint(x: center.x, y: center.y + scale * 0.55)
    inkLine(&context, scene: scene, color: Palette.navy, start: apex, end: CGPoint(x: center.x - rx, y: base.y), width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: apex, end: CGPoint(x: center.x + rx, y: base.y), width: 2)
    context.stroke(Path(ellipseIn: CGRect(x: center.x - rx, y: base.y - ry, width: rx * 2, height: ry * 2)), with: .color(Palette.navy), lineWidth: 2)
    scene.addOval(base, rx, ry)
    inkLine(&context, scene: scene, color: Palette.coral, start: apex, end: base, width: 1.5, dash: [4, 3.5])
    inkLine(&context, scene: scene, color: Palette.teal, start: base, end: CGPoint(x: center.x + rx, y: base.y), width: 1.5)
    drawRightAngleMark(&context, scene: scene, v: base, p1: apex, p2: CGPoint(x: center.x + rx, y: base.y), color: Palette.coral)
    if let first = shape.labels.first { drawGeoLabel(scene, first, CGPoint(x: center.x + rx / 2, y: base.y + 14), Palette.teal, .center, CGPoint(x: 0, y: 1)) }
    if shape.labels.count > 1 {
        let heightMid = CGPoint(x: center.x, y: (apex.y + base.y) / 2)
        drawGeoLabel(scene, shape.labels[1], CGPoint(x: heightMid.x - 14, y: heightMid.y), Palette.coral, .center, CGPoint(x: -1, y: 0), stayOnPrefer: true, segmentMid: heightMid)
    }
    let slantEnd = CGPoint(x: center.x + rx, y: base.y)
    let slantMid = CGPoint(x: (apex.x + slantEnd.x) / 2, y: (apex.y + slantEnd.y) / 2)
    let slantDir = unit(apex, slantEnd)
    var slantAway = CGPoint(x: -slantDir.y, y: slantDir.x)
    if slantAway.x < 0 { slantAway = CGPoint(x: -slantAway.x, y: -slantAway.y) }
    if shape.labels.count > 2 { drawGeoLabel(scene, shape.labels[2], CGPoint(x: slantMid.x + slantAway.x * 13, y: slantMid.y + slantAway.y * 13), Palette.ink, .center, slantAway) }
    if let label = shape.label { drawGeoLabel(scene, label, CGPoint(x: center.x, y: apex.y - 9), Palette.ink, .center, CGPoint(x: 0, y: -1)) }
}

private func drawPyramid(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, center: CGPoint, scale: CGFloat) {
    let w = scale * 1.2, d = scale * 0.45
    let baseShift = d / 2
    let apex = CGPoint(x: center.x, y: center.y - scale * 0.85)
    let fl = CGPoint(x: center.x - w / 2 - baseShift, y: center.y + scale * 0.45)
    let fr = CGPoint(x: center.x + w / 2 - baseShift, y: center.y + scale * 0.45)
    let br = CGPoint(x: fr.x + d, y: fr.y - d)
    let bl = CGPoint(x: fl.x + d, y: fl.y - d)
    let baseCenter = CGPoint(x: center.x, y: (fl.y + br.y) / 2)
    let dash: [CGFloat] = [4, 3.5]
    inkLine(&context, scene: scene, color: Palette.muted, start: fl, end: bl, width: 1.5, dash: dash)
    inkLine(&context, scene: scene, color: Palette.muted, start: bl, end: br, width: 1.5, dash: dash)
    inkLine(&context, scene: scene, color: Palette.muted, start: apex, end: bl, width: 1.5, dash: dash)
    inkLine(&context, scene: scene, color: Palette.navy, start: fl, end: fr, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: fr, end: br, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: apex, end: fl, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: apex, end: fr, width: 2)
    inkLine(&context, scene: scene, color: Palette.navy, start: apex, end: br, width: 2)
    inkLine(&context, scene: scene, color: Palette.coral, start: apex, end: baseCenter, width: 1.5, dash: dash)
    if let first = shape.labels.first { drawGeoLabel(scene, first, CGPoint(x: (fl.x + fr.x) / 2, y: fl.y + 14), Palette.teal, .center, CGPoint(x: 0, y: 1)) }
    if shape.labels.count > 1 {
        let heightMid = CGPoint(x: center.x, y: (apex.y + baseCenter.y) / 2)
        drawGeoLabel(scene, shape.labels[1], CGPoint(x: heightMid.x + 14, y: heightMid.y), Palette.coral, .center, CGPoint(x: 1, y: 0), stayOnPrefer: true, segmentMid: heightMid)
    }
    if let label = shape.label { drawGeoLabel(scene, label, CGPoint(x: center.x, y: apex.y - 9), Palette.ink, .center, CGPoint(x: 0, y: -1)) }
}

private func drawSphere(_ context: inout GraphicsContext, scene: GeoScene, shape: GeometryShape, center: CGPoint, scale: CGFloat) {
    let r = scale * 0.95
    fillCircle(&context, Palette.navy.opacity(0.10), center, r)
    strokeCircle(&context, Palette.navy, center, r, 2)
    scene.addCircle(center, r)
    context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r * 0.28, width: r * 2, height: r * 0.56)), with: .color(Palette.muted), lineWidth: 1.5)
    scene.addOval(center, r, r * 0.28)
    inkLine(&context, scene: scene, color: Palette.coral, start: center, end: CGPoint(x: center.x + r, y: center.y), width: 1.8)
    fillCircle(&context, Palette.navy, center, 2.5)
    if let first = shape.labels.first {
        let radiusMid = CGPoint(x: center.x + r / 2, y: center.y)
        let box = measureFigureLabel(first, at: .zero, align: .center, textSize: geoLabelSize)
        let dist = max((box.bottom - box.top) * 0.55 + geoLabelClearance, 11)
        drawGeoLabel(scene, first, CGPoint(x: radiusMid.x, y: radiusMid.y - dist), Palette.coral, .center, CGPoint(x: 0, y: -1), stayOnPrefer: true, segmentMid: radiusMid)
    }
    if let label = shape.label { drawGeoLabel(scene, label, CGPoint(x: center.x, y: center.y - r - 9), Palette.ink, .center, CGPoint(x: 0, y: -1)) }
}

private func drawArrowHead(_ context: inout GraphicsContext, scene: GeoScene, tip: CGPoint, from: CGPoint, color: Color) {
    let dx = tip.x - from.x, dy = tip.y - from.y
    let len = max(hypot(dx, dy), 1)
    let ux = dx / len, uy = dy / len
    let px = -uy, py = ux
    let left = CGPoint(x: tip.x - ux * 8 + px * 4, y: tip.y - uy * 8 + py * 4)
    let right = CGPoint(x: tip.x - ux * 8 - px * 4, y: tip.y - uy * 8 - py * 4)
    inkLine(&context, scene: scene, color: color, start: tip, end: left, width: 2)
    inkLine(&context, scene: scene, color: color, start: tip, end: right, width: 2)
}

private func drawTicks(_ context: inout GraphicsContext, scene: GeoScene, a: CGPoint, b: CGPoint, count: Int, color: Color) {
    let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    let n = normal(a, b)
    let dir = CGPoint(x: b.x - a.x, y: b.y - a.y)
    let len = max(hypot(dir.x, dir.y), 1)
    let ux = dir.x / len, uy = dir.y / len
    let start = -CGFloat(count - 1) * 2.5
    for i in 0..<count {
        let shift = start + CGFloat(i) * 5
        let c = CGPoint(x: mid.x + ux * shift, y: mid.y + uy * shift)
        inkLine(&context, scene: scene, color: color, start: CGPoint(x: c.x - n.x * 4, y: c.y - n.y * 4), end: CGPoint(x: c.x + n.x * 4, y: c.y + n.y * 4), width: 1.5)
    }
}

private func drawRightAngleMark(_ context: inout GraphicsContext, scene: GeoScene, v: CGPoint, p1: CGPoint, p2: CGPoint, color: Color) {
    let u1 = unit(v, p1), u2 = unit(v, p2)
    let s: CGFloat = 8
    let a = CGPoint(x: v.x + u1.x * s, y: v.y + u1.y * s)
    let b = CGPoint(x: v.x + (u1.x + u2.x) * s, y: v.y + (u1.y + u2.y) * s)
    let c = CGPoint(x: v.x + u2.x * s, y: v.y + u2.y * s)
    inkLine(&context, scene: scene, color: color, start: a, end: b, width: 1.5)
    inkLine(&context, scene: scene, color: color, start: b, end: c, width: 1.5)
}

private func drawAngleArc(_ context: inout GraphicsContext, scene: GeoScene, v: CGPoint, p1: CGPoint, p2: CGPoint, radius: CGFloat, color: Color) {
    let a1 = atan2(p1.y - v.y, p1.x - v.x)
    let a2 = atan2(p2.y - v.y, p2.x - v.x)
    var sweep = a2 - a1
    while sweep <= -.pi { sweep += 2 * .pi }
    while sweep > .pi { sweep -= 2 * .pi }
    let startAngle = a1 * 180 / .pi
    let sweepAngle = sweep * 180 / .pi
    var path = Path()
    path.addArc(center: v, radius: radius, startAngle: .degrees(Double(startAngle)), endAngle: .degrees(Double(startAngle + sweepAngle)), clockwise: sweepAngle < 0)
    context.stroke(path, with: .color(color), lineWidth: 1.5)
    scene.addArc(v, radius, startAngle, sweepAngle)
}

private func ellipseArc(center: CGPoint, rx: CGFloat, ry: CGFloat, startDeg: CGFloat, sweepDeg: CGFloat, steps: Int = 32) -> Path {
    var path = Path()
    for i in 0...steps {
        let deg = startDeg + sweepDeg * CGFloat(i) / CGFloat(steps)
        let rad = deg * .pi / 180
        let point = CGPoint(x: center.x + rx * CGFloat(cos(rad)), y: center.y + ry * CGFloat(sin(rad)))
        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
}

private func extendPoint(_ from: CGPoint, _ through: CGPoint, _ extra: CGFloat) -> CGPoint {
    let dx = through.x - from.x, dy = through.y - from.y
    let len = max(hypot(dx, dy), 1)
    return CGPoint(x: through.x + dx / len * extra, y: through.y + dy / len * extra)
}

private func normal(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
    let dx = b.x - a.x, dy = b.y - a.y
    let len = max(hypot(dx, dy), 1)
    return CGPoint(x: -dy / len, y: dx / len)
}

private func outwardNormal(_ a: CGPoint, _ b: CGPoint, _ centroid: CGPoint) -> CGPoint {
    let n = normal(a, b)
    let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    let toCenter = CGPoint(x: centroid.x - mid.x, y: centroid.y - mid.y)
    return n.x * toCenter.x + n.y * toCenter.y > 0 ? CGPoint(x: -n.x, y: -n.y) : n
}

private func unit(_ from: CGPoint, _ to: CGPoint) -> CGPoint {
    let dx = to.x - from.x, dy = to.y - from.y
    let len = max(hypot(dx, dy), 1)
    return CGPoint(x: dx / len, y: dy / len)
}

private func bisector(_ v: CGPoint, _ p1: CGPoint, _ p2: CGPoint) -> CGPoint {
    let u1 = unit(v, p1), u2 = unit(v, p2)
    let bx = u1.x + u2.x, by = u1.y + u2.y
    let len = hypot(bx, by)
    return len < 0.15 ? CGPoint(x: -u1.y, y: u1.x) : CGPoint(x: bx / len, y: by / len)
}

private func intersection(_ a1: CGPoint, _ a2: CGPoint, _ b1: CGPoint, _ b2: CGPoint) -> CGPoint {
    let d = (a1.x - a2.x) * (b1.y - b2.y) - (a1.y - a2.y) * (b1.x - b2.x)
    if abs(d) < 1e-4 { return CGPoint(x: (a1.x + a2.x) / 2, y: (a1.y + a2.y) / 2) }
    let t = ((a1.x - b1.x) * (b1.y - b2.y) - (a1.y - b1.y) * (b1.x - b2.x)) / d
    return CGPoint(x: a1.x + t * (a2.x - a1.x), y: a1.y + t * (a2.y - a1.y))
}
