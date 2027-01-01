import SwiftUI

enum FigureAlign { case left, center, right }

struct FigureLabelBox {
    var left: CGFloat
    var top: CGFloat
    var right: CGFloat
    var bottom: CGFloat

    func overlaps(_ other: FigureLabelBox, pad: CGFloat = 0) -> Bool {
        left - pad < other.right &&
            right + pad > other.left &&
            top - pad < other.bottom &&
            bottom + pad > other.top
    }
}

func plainFigureLabel(_ text: String) -> String {
    var label = text.replacingOccurrences(of: "$$", with: "").replacingOccurrences(of: "$", with: "")
    if let regex = try? NSRegularExpression(pattern: #"\\frac\{([^{}]+)\}\{([^{}]+)\}"#) {
        let ns = label as NSString
        let matches = regex.matches(in: label, range: NSRange(location: 0, length: ns.length)).reversed()
        var mutable = label
        for match in matches {
            let a = ns.substring(with: match.range(at: 1))
            let b = ns.substring(with: match.range(at: 2))
            mutable = (mutable as NSString).replacingCharacters(in: match.range, with: "\(a)/\(b)")
        }
        label = mutable
    }
    return label
        .replacingOccurrences(of: "^{\\circ}", with: "°")
        .replacingOccurrences(of: "^\\circ", with: "°")
        .replacingOccurrences(of: "\\circ", with: "°")
        .replacingOccurrences(of: "\\times", with: "×")
        .replacingOccurrences(of: "\\div", with: "÷")
        .replacingOccurrences(of: "\\pi", with: "π")
        .replacingOccurrences(of: "\\ldots", with: "…")
        .replacingOccurrences(of: "{", with: "")
        .replacingOccurrences(of: "}", with: "")
        .replacingOccurrences(of: "\\", with: "")
}

func measureFigureLabel(_ text: String, at: CGPoint, align: FigureAlign, textSize: CGFloat) -> FigureLabelBox {
    let shown = plainFigureLabel(text)
    let font = UIFont.systemFont(ofSize: textSize)
    let width = (shown as NSString).size(withAttributes: [.font: font]).width
    let left: CGFloat
    switch align {
    case .left: left = at.x
    case .right: left = at.x - width
    case .center: left = at.x - width / 2
    }
    return FigureLabelBox(left: left, top: at.y - textSize, right: left + width, bottom: at.y + 4)
}

func clampFigureLabelAt(
    _ text: String,
    at: CGPoint,
    align: FigureAlign,
    textSize: CGFloat,
    canvasWidth: CGFloat,
    canvasHeight: CGFloat,
    pad: CGFloat = 6
) -> CGPoint {
    let box = measureFigureLabel(text, at: at, align: align, textSize: textSize)
    var dx: CGFloat = 0
    var dy: CGFloat = 0
    if box.left < pad { dx = pad - box.left }
    if box.right + dx > canvasWidth - pad { dx = canvasWidth - pad - box.right }
    if box.top < pad { dy = pad - box.top }
    if box.bottom + dy > canvasHeight - pad { dy = canvasHeight - pad - box.bottom }
    return CGPoint(x: at.x + dx, y: at.y + dy)
}

func drawLabel(
    _ context: inout GraphicsContext,
    size: CGSize,
    text: String,
    at: CGPoint,
    color: Color,
    align: FigureAlign = .center,
    textSize: CGFloat = 13,
    clamp: Bool = false
) {
    let shown = plainFigureLabel(text)
    let placed = clamp ? clampFigureLabelAt(shown, at: at, align: align, textSize: textSize, canvasWidth: size.width, canvasHeight: size.height) : at
    let anchor: UnitPoint
    switch align {
    case .left: anchor = .leading
    case .right: anchor = .trailing
    case .center: anchor = .center
    }
    context.draw(
        Text(shown).font(.system(size: textSize)).foregroundColor(color),
        at: placed,
        anchor: anchor
    )
}

struct LessonFigure: View {
    var figure: Figure

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            figureCanvas
            if let caption = figure.caption, !caption.isEmpty {
                MathText(text: caption, textSize: 13, textColor: "#5C6778")
                    .padding(.horizontal, 4)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(Palette.card)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var figureCanvas: some View {
        switch figure.type {
        case "number-line":
            NumberLineCanvas(figure: figure)
        case "bar":
            BarCanvas(figure: figure, touching: false)
        case "histogram":
            BarCanvas(figure: figure, touching: true)
        case "line-graph":
            LineGraphCanvas(figure: figure)
        case "circle":
            CircleCanvas(figure: figure)
        case "scatter":
            ScatterCanvas(figure: figure)
        case "geometry":
            GeometryCanvas(figure: figure)
        default:
            CoordinateCanvas(figure: figure)
        }
    }
}

private struct PlotMap {
    var left: CGFloat
    var top: CGFloat
    var width: CGFloat
    var height: CGFloat
    var xMin: Double
    var xMax: Double
    var yMin: Double
    var yMax: Double

    func toScreen(_ x: Double, _ y: Double) -> CGPoint {
        let px = left + CGFloat((x - xMin) / (xMax - xMin)) * width
        let py = top + CGFloat((yMax - y) / (yMax - yMin)) * height
        return CGPoint(x: px, y: py)
    }
}

private func equalPlot(_ figure: Figure, size: CGSize) -> PlotMap {
    let padLeft: CGFloat = 36
    let padRight: CGFloat = 18
    let padTop: CGFloat = 16
    let padBottom: CGFloat = 40
    let availW = size.width - padLeft - padRight
    let availH = size.height - padTop - padBottom
    let xSpan = max(figure.xMax - figure.xMin, 1)
    let ySpan = max(figure.yMax - figure.yMin, 1)
    let scale = min(availW / CGFloat(xSpan), availH / CGFloat(ySpan))
    let plotW = scale * CGFloat(xSpan)
    let plotH = scale * CGFloat(ySpan)
    return PlotMap(
        left: padLeft + (availW - plotW) / 2,
        top: padTop + (availH - plotH) / 2,
        width: plotW,
        height: plotH,
        xMin: figure.xMin,
        xMax: figure.xMax,
        yMin: figure.yMin,
        yMax: figure.yMax
    )
}

private struct CoordinateCanvas: View {
    var figure: Figure
    var body: some View {
        Canvas { context, size in
            var context = context
            let plot = equalPlot(figure, size: size)
            drawGrid(&context, figure: figure, plot: plot)
            drawAxes(&context, figure: figure, plot: plot)
            figure.lines.forEach { drawLineSpec(&context, line: $0, figure: figure, plot: plot) }
            figure.verticalGuides.forEach { x in
                strokeLine(&context, Palette.coral, plot.toScreen(x, figure.yMax), plot.toScreen(x, figure.yMin), 1.5, dash: [6, 5])
            }
            figure.segments.forEach { segment in
                strokeLine(
                    &context,
                    colorNamed(segment.color, fallback: Palette.coral),
                    plot.toScreen(segment.x1, segment.y1),
                    plot.toScreen(segment.x2, segment.y2),
                    1.8,
                    dash: segment.dashed ? [5, 4] : nil
                )
            }
            figure.rightAngles.forEach { mark in
                drawCoordinateRightAngle(
                    &context,
                    vertex: plot.toScreen(mark.x, mark.y),
                    p1: plot.toScreen(mark.x1, mark.y1),
                    p2: plot.toScreen(mark.x2, mark.y2)
                )
            }
            if let rise = figure.riseRun {
                let start = plot.toScreen(rise.x1, rise.y1)
                let corner = plot.toScreen(rise.x2, rise.y1)
                let end = plot.toScreen(rise.x2, rise.y2)
                strokeLine(&context, Palette.coral, start, corner, 1.8, dash: [5, 4])
                strokeLine(&context, Palette.teal, corner, end, 1.8, dash: [5, 4])
            }
            figure.points.forEach { point in
                let pos = plot.toScreen(point.x, point.y)
                fillCircle(&context, colorNamed(point.color, fallback: Palette.navy), pos, 4)
                fillCircle(&context, Palette.card, pos, 1.8)
            }
            drawAxesLabels(&context, size: size, figure: figure, plot: plot)
            figure.lines.forEach { drawLineSpecLabels(&context, size: size, line: $0, figure: figure, plot: plot) }
            if let rise = figure.riseRun {
                let start = plot.toScreen(rise.x1, rise.y1)
                let corner = plot.toScreen(rise.x2, rise.y1)
                let end = plot.toScreen(rise.x2, rise.y2)
                drawLabel(&context, size: size, text: "run", at: CGPoint(x: (start.x + corner.x) / 2, y: start.y + 14), color: Palette.coral, clamp: true)
                drawLabel(&context, size: size, text: "rise", at: CGPoint(x: corner.x + 14, y: (corner.y + end.y) / 2), color: Palette.teal, clamp: true)
            }
            let strokes = coordinateLabelStrokes(figure, plot: plot)
            var occupied: [FigureLabelBox] = figure.points.map { point in
                let pos = plot.toScreen(point.x, point.y)
                return FigureLabelBox(left: pos.x - 6, top: pos.y - 6, right: pos.x + 6, bottom: pos.y + 6)
            }
            figure.points.forEach { point in
                if let label = point.label, !label.isEmpty {
                    let pos = plot.toScreen(point.x, point.y)
                    let placed = placeCoordinatePointLabel(
                        label,
                        pos: pos,
                        strokes: strokes,
                        occupied: occupied,
                        canvasSize: size
                    )
                    drawLabel(&context, size: size, text: label, at: placed.at, color: Palette.ink, align: placed.align, clamp: true)
                    occupied.append(measureFigureLabel(label, at: placed.at, align: placed.align, textSize: 13))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 300)
    }
}

private struct NumberLineCanvas: View {
    var figure: Figure
    var body: some View {
        Canvas { context, size in
            guard let line = figure.numberLine else { return }
            var context = context
            let left: CGFloat = 28
            let right = size.width - 28
            let y = size.height * 0.42
            func xOf(_ value: Double) -> CGFloat {
                let span = max(line.max - line.min, 1)
                return left + CGFloat((value - line.min) / span) * (right - left)
            }
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: y), CGPoint(x: right, y: y), 1.8)
            let startTick = Int(ceil(line.min))
            let endTick = Int(floor(line.max))
            if startTick <= endTick {
                for tick in startTick...endTick {
                    let x = xOf(Double(tick))
                    strokeLine(&context, Palette.ink, CGPoint(x: x, y: y - 5), CGPoint(x: x, y: y + 5), 1.2)
                    drawLabel(&context, size: size, text: "\(tick)", at: CGPoint(x: x, y: y + 16), color: Palette.muted)
                }
            }
            line.rays.forEach { ray in
                let from = xOf(ray.from)
                let to = ray.direction == "left" ? left : right
                strokeLine(&context, Palette.navy, CGPoint(x: from, y: y), CGPoint(x: to, y: y), 4)
                let arrow: CGFloat = ray.direction == "left" ? -1 : 1
                strokeLine(&context, Palette.navy, CGPoint(x: to, y: y), CGPoint(x: to - arrow * 8, y: y - 5), 2.5)
                strokeLine(&context, Palette.navy, CGPoint(x: to, y: y), CGPoint(x: to - arrow * 8, y: y + 5), 2.5)
                if ray.open {
                    fillCircle(&context, Palette.card, CGPoint(x: from, y: y), 5.5)
                    strokeCircle(&context, Palette.navy, CGPoint(x: from, y: y), 5.5, 2)
                } else {
                    fillCircle(&context, Palette.navy, CGPoint(x: from, y: y), 5.5)
                }
            }
            line.marks.forEach { mark in
                let x = xOf(mark.value)
                if mark.open {
                    fillCircle(&context, Palette.card, CGPoint(x: x, y: y), 5)
                    strokeCircle(&context, Palette.navy, CGPoint(x: x, y: y), 5, 2)
                } else {
                    fillCircle(&context, Palette.navy, CGPoint(x: x, y: y), 5)
                }
                if let label = mark.label, !label.isEmpty {
                    drawLabel(&context, size: size, text: label, at: CGPoint(x: x, y: y - 11), color: Palette.ink)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 96)
    }
}

private struct BarCanvas: View {
    var figure: Figure
    var touching: Bool
    var body: some View {
        Canvas { context, size in
            guard !figure.bars.isEmpty else { return }
            var context = context
            let left: CGFloat = 42
            let right = size.width - 16
            let top: CGFloat = 18
            let bottom = size.height - 42
            let maxValue = max(figure.bars.map(\.value).max() ?? 1, 1)
            let yMax = niceMax(maxValue)
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: top), CGPoint(x: left, y: bottom), 1.5)
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: bottom), CGPoint(x: right, y: bottom), 1.5)
            for i in 0...4 {
                let value = yMax * Double(i) / 4
                let y = bottom - CGFloat(value / yMax) * (bottom - top)
                strokeLine(&context, Palette.line, CGPoint(x: left, y: y), CGPoint(x: right, y: y), 1)
                drawLabel(&context, size: size, text: formatTick(value), at: CGPoint(x: left - 4, y: y + 3), color: Palette.muted, align: .right)
            }
            let gap: CGFloat = touching ? 0 : 14
            let slot = (right - left) / CGFloat(figure.bars.count)
            for (index, bar) in figure.bars.enumerated() {
                let barWidth = max(slot - gap, 8)
                let x = left + CGFloat(index) * slot + gap / 2
                let height = CGFloat(bar.value / yMax) * (bottom - top)
                context.fill(Path(CGRect(x: x, y: bottom - height, width: barWidth, height: height)), with: .color(index % 2 == 0 ? Palette.navy : Palette.teal))
                drawLabel(&context, size: size, text: bar.label, at: CGPoint(x: x + barWidth / 2, y: bottom + 14), color: Palette.ink)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
    }
}

private struct LineGraphCanvas: View {
    var figure: Figure
    var body: some View {
        Canvas { context, size in
            guard !figure.series.isEmpty else { return }
            var context = context
            let left: CGFloat = 42
            let right = size.width - 16
            let top: CGFloat = 18
            let bottom = size.height - 42
            let xMin = figure.series.map(\.x).min() ?? 0
            let rawMax = figure.series.map(\.x).max() ?? 1
            let xMax = rawMax == xMin ? xMin + 1 : rawMax
            let yMax = niceMax(max(figure.series.map(\.y).max() ?? 1, 1))
            func px(_ x: Double) -> CGFloat { left + CGFloat((x - xMin) / (xMax - xMin)) * (right - left) }
            func py(_ y: Double) -> CGFloat { bottom - CGFloat(y / yMax) * (bottom - top) }
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: top), CGPoint(x: left, y: bottom), 1.5)
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: bottom), CGPoint(x: right, y: bottom), 1.5)
            var path = Path()
            for (index, point) in figure.series.enumerated() {
                let pos = CGPoint(x: px(point.x), y: py(point.y))
                if index == 0 { path.move(to: pos) } else { path.addLine(to: pos) }
                fillCircle(&context, Palette.navy, pos, 3.5)
                drawLabel(&context, size: size, text: point.label ?? formatTick(point.x), at: CGPoint(x: pos.x, y: bottom + 14), color: Palette.ink)
            }
            context.stroke(path, with: .color(Palette.navy), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            if let yLabel = figure.yLabel {
                drawLabel(&context, size: size, text: yLabel, at: CGPoint(x: left, y: 12), color: Palette.muted, align: .left)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
    }
}

private struct CircleCanvas: View {
    var figure: Figure
    var body: some View {
        Canvas { context, size in
            var context = context
            let total = max(figure.slices.map(\.value).reduce(0, +), 0.0001)
            let radius = min(size.width, size.height) * 0.32
            let center = CGPoint(x: size.width * 0.38, y: size.height * 0.50)
            var start = -90.0
            let palette = [Palette.navy, Palette.teal, Palette.coral, Palette.good, Color(red: 108/255, green: 92/255, blue: 231/255)]
            for (index, slice) in figure.slices.enumerated() {
                let sweep = slice.value / total * 360
                var path = Path()
                path.move(to: center)
                path.addArc(center: center, radius: radius, startAngle: .degrees(start), endAngle: .degrees(start + sweep), clockwise: false)
                path.closeSubpath()
                context.fill(path, with: .color(colorNamed(slice.color, fallback: palette[index % palette.count])))
                start += sweep
            }
            for (index, slice) in figure.slices.enumerated() {
                let y = 36 + CGFloat(index) * 28
                let color = colorNamed(slice.color, fallback: palette[index % palette.count])
                fillCircle(&context, color, CGPoint(x: size.width * 0.72, y: y), 4)
                drawLabel(&context, size: size, text: slice.label, at: CGPoint(x: size.width * 0.76, y: y + 3), color: Palette.ink, align: .left)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 230)
    }
}

private struct ScatterCanvas: View {
    var figure: Figure
    var body: some View {
        Canvas { context, size in
            var context = context
            let left: CGFloat = 42
            let right = size.width - 16
            let top: CGFloat = 18
            let bottom = size.height - 42
            func px(_ x: Double) -> CGFloat { left + CGFloat((x - figure.xMin) / (figure.xMax - figure.xMin)) * (right - left) }
            func py(_ y: Double) -> CGFloat { bottom - CGFloat((y - figure.yMin) / (figure.yMax - figure.yMin)) * (bottom - top) }
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: top), CGPoint(x: left, y: bottom), 1.5)
            strokeLine(&context, Palette.ink, CGPoint(x: left, y: bottom), CGPoint(x: right, y: bottom), 1.5)
            if let line = figure.fitLine, let m = line.m {
                let b = line.b ?? 0
                strokeLine(&context, Palette.coral, CGPoint(x: px(figure.xMin), y: py(m * figure.xMin + b)), CGPoint(x: px(figure.xMax), y: py(m * figure.xMax + b)), 1.8)
            }
            figure.series.forEach { point in
                fillCircle(&context, Palette.navy, CGPoint(x: px(point.x), y: py(point.y)), 3.5)
            }
            if let xLabel = figure.xLabel {
                drawLabel(&context, size: size, text: xLabel, at: CGPoint(x: (left + right) / 2, y: size.height - 4), color: Palette.muted)
            }
            if let yLabel = figure.yLabel {
                drawLabel(&context, size: size, text: yLabel, at: CGPoint(x: left, y: 12), color: Palette.muted, align: .left)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 240)
    }
}

func strokeLine(_ context: inout GraphicsContext, _ color: Color, _ start: CGPoint, _ end: CGPoint, _ width: CGFloat, dash: [CGFloat]? = nil) {
    var path = Path()
    path.move(to: start)
    path.addLine(to: end)
    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, dash: dash ?? []))
}

func fillCircle(_ context: inout GraphicsContext, _ color: Color, _ center: CGPoint, _ radius: CGFloat) {
    context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
}

func strokeCircle(_ context: inout GraphicsContext, _ color: Color, _ center: CGPoint, _ radius: CGFloat, _ width: CGFloat) {
    context.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(color), lineWidth: width)
}

private func drawGrid(_ context: inout GraphicsContext, figure: Figure, plot: PlotMap) {
    let xStart = Int(ceil(figure.xMin))
    let xEnd = Int(floor(figure.xMax))
    let yStart = Int(ceil(figure.yMin))
    let yEnd = Int(floor(figure.yMax))
    if xStart <= xEnd {
        for x in xStart...xEnd {
            strokeLine(&context, Palette.line, plot.toScreen(Double(x), figure.yMin), plot.toScreen(Double(x), figure.yMax), 1)
        }
    }
    if yStart <= yEnd {
        for y in yStart...yEnd {
            strokeLine(&context, Palette.line, plot.toScreen(figure.xMin, Double(y)), plot.toScreen(figure.xMax, Double(y)), 1)
        }
    }
}

private func drawAxes(_ context: inout GraphicsContext, figure: Figure, plot: PlotMap) {
    let originX = figure.xMin <= 0 && figure.xMax >= 0
    let originY = figure.yMin <= 0 && figure.yMax >= 0
    if originY {
        strokeLine(&context, Palette.ink, plot.toScreen(figure.xMin, 0), plot.toScreen(figure.xMax, 0), 1.8)
    }
    if originX {
        strokeLine(&context, Palette.ink, plot.toScreen(0, figure.yMin), plot.toScreen(0, figure.yMax), 1.8)
    }
    let xStart = Int(ceil(figure.xMin))
    let xEnd = Int(floor(figure.xMax))
    let yStart = Int(ceil(figure.yMin))
    let yEnd = Int(floor(figure.yMax))
    let step = figure.xMax - figure.xMin > 12 ? 2 : 1
    if originY, xStart <= xEnd {
        for x in stride(from: xStart, through: xEnd, by: step) where x != 0 {
            let pos = plot.toScreen(Double(x), 0)
            strokeLine(&context, Palette.ink, CGPoint(x: pos.x, y: pos.y - 3), CGPoint(x: pos.x, y: pos.y + 3), 1.2)
        }
    }
    if originX, yStart <= yEnd {
        for y in stride(from: yStart, through: yEnd, by: step) where y != 0 {
            let pos = plot.toScreen(0, Double(y))
            strokeLine(&context, Palette.ink, CGPoint(x: pos.x - 3, y: pos.y), CGPoint(x: pos.x + 3, y: pos.y), 1.2)
        }
    }
}

private func drawCoordinateRightAngle(_ context: inout GraphicsContext, vertex: CGPoint, p1: CGPoint, p2: CGPoint) {
    let u1 = coordinateUnit(vertex, p1)
    let u2 = coordinateUnit(vertex, p2)
    let s: CGFloat = 8
    let a = CGPoint(x: vertex.x + u1.x * s, y: vertex.y + u1.y * s)
    let b = CGPoint(x: vertex.x + (u1.x + u2.x) * s, y: vertex.y + (u1.y + u2.y) * s)
    let c = CGPoint(x: vertex.x + u2.x * s, y: vertex.y + u2.y * s)
    strokeLine(&context, Palette.coral, a, b, 1.5)
    strokeLine(&context, Palette.coral, b, c, 1.5)
}

private func coordinateLabelStrokes(_ figure: Figure, plot: PlotMap) -> [(CGPoint, CGPoint)] {
    var strokes: [(CGPoint, CGPoint)] = []
    figure.lines.forEach { line in
        if let x = line.x {
            strokes.append((plot.toScreen(x, figure.yMin), plot.toScreen(x, figure.yMax)))
        } else if let m = line.m, let clipped = clipLine(m, line.b ?? 0, figure.xMin, figure.xMax, figure.yMin, figure.yMax) {
            strokes.append((
                plot.toScreen(clipped.0.0, clipped.0.1),
                plot.toScreen(clipped.1.0, clipped.1.1)
            ))
        }
    }
    figure.verticalGuides.forEach { x in
        strokes.append((plot.toScreen(x, figure.yMax), plot.toScreen(x, figure.yMin)))
    }
    figure.segments.forEach { segment in
        strokes.append((plot.toScreen(segment.x1, segment.y1), plot.toScreen(segment.x2, segment.y2)))
    }
    if let rise = figure.riseRun {
        strokes.append((plot.toScreen(rise.x1, rise.y1), plot.toScreen(rise.x2, rise.y1)))
        strokes.append((plot.toScreen(rise.x2, rise.y1), plot.toScreen(rise.x2, rise.y2)))
    }
    figure.rightAngles.forEach { mark in
        let v = plot.toScreen(mark.x, mark.y)
        let p1 = plot.toScreen(mark.x1, mark.y1)
        let p2 = plot.toScreen(mark.x2, mark.y2)
        let u1 = coordinateUnit(v, p1)
        let u2 = coordinateUnit(v, p2)
        let s: CGFloat = 8
        let a = CGPoint(x: v.x + u1.x * s, y: v.y + u1.y * s)
        let b = CGPoint(x: v.x + (u1.x + u2.x) * s, y: v.y + (u1.y + u2.y) * s)
        let c = CGPoint(x: v.x + u2.x * s, y: v.y + u2.y * s)
        strokes.append((a, b))
        strokes.append((b, c))
    }
    if figure.yMin <= 0 && figure.yMax >= 0 {
        strokes.append((plot.toScreen(figure.xMin, 0), plot.toScreen(figure.xMax, 0)))
    }
    if figure.xMin <= 0 && figure.xMax >= 0 {
        strokes.append((plot.toScreen(0, figure.yMin), plot.toScreen(0, figure.yMax)))
    }
    return strokes
}

private func coordinateUnit(_ from: CGPoint, _ to: CGPoint) -> CGPoint {
    let dx = to.x - from.x
    let dy = to.y - from.y
    let len = max(hypot(dx, dy), 1)
    return CGPoint(x: dx / len, y: dy / len)
}

private func placeCoordinatePointLabel(
    _ text: String,
    pos: CGPoint,
    strokes: [(CGPoint, CGPoint)],
    occupied: [FigureLabelBox],
    canvasSize: CGSize
) -> (at: CGPoint, align: FigureAlign) {
    let candidates: [(CGPoint, FigureAlign)] = [
        (CGPoint(x: pos.x + 8, y: pos.y - 9), .left),
        (CGPoint(x: pos.x + 8, y: pos.y + 12), .left),
        (CGPoint(x: pos.x - 8, y: pos.y - 9), .right),
        (CGPoint(x: pos.x - 8, y: pos.y + 12), .right),
        (CGPoint(x: pos.x + 11, y: pos.y + 3), .left),
        (CGPoint(x: pos.x - 11, y: pos.y + 3), .right),
        (CGPoint(x: pos.x, y: pos.y - 14), .center),
        (CGPoint(x: pos.x, y: pos.y + 17), .center),
        (CGPoint(x: pos.x + 14, y: pos.y - 14), .left),
        (CGPoint(x: pos.x - 14, y: pos.y - 14), .right),
        (CGPoint(x: pos.x + 14, y: pos.y + 16), .left),
        (CGPoint(x: pos.x - 14, y: pos.y + 16), .right),
        (CGPoint(x: pos.x + 20, y: pos.y - 18), .left),
        (CGPoint(x: pos.x - 20, y: pos.y - 18), .right),
        (CGPoint(x: pos.x + 20, y: pos.y + 20), .left),
        (CGPoint(x: pos.x - 20, y: pos.y + 20), .right),
        (CGPoint(x: pos.x, y: pos.y - 21), .center),
        (CGPoint(x: pos.x, y: pos.y + 23), .center),
    ]
    var best = candidates[0]
    var bestScore = CGFloat.greatestFiniteMagnitude
    for candidate in candidates {
        let at = clampFigureLabelAt(text, at: candidate.0, align: candidate.1, textSize: 13, canvasWidth: canvasSize.width, canvasHeight: canvasSize.height)
        let box = measureFigureLabel(text, at: at, align: candidate.1, textSize: 13)
        let hitsStroke = strokes.contains { coordinateSegmentHitsBox($0.0, $0.1, box, pad: 4) }
        let hitsLabel = occupied.contains { $0.overlaps(box, pad: 3) }
        let dist = hypot(at.x - candidate.0.x, at.y - candidate.0.y)
        let score = (hitsStroke ? 1000 : 0) + (hitsLabel ? 400 : 0) + dist
        if score < bestScore {
            bestScore = score
            best = (at, candidate.1)
        }
        if !hitsStroke && !hitsLabel && dist < 1 {
            return (at, candidate.1)
        }
    }
    return (best.0, best.1)
}

private func coordinateSegmentHitsBox(_ a: CGPoint, _ b: CGPoint, _ box: FigureLabelBox, pad: CGFloat) -> Bool {
    let left = box.left - pad
    let top = box.top - pad
    let right = box.right + pad
    let bottom = box.bottom + pad
    if max(a.x, b.x) < left || min(a.x, b.x) > right || max(a.y, b.y) < top || min(a.y, b.y) > bottom {
        return false
    }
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

private func drawAxesLabels(_ context: inout GraphicsContext, size: CGSize, figure: Figure, plot: PlotMap) {
    let originX = figure.xMin <= 0 && figure.xMax >= 0
    let originY = figure.yMin <= 0 && figure.yMax >= 0
    let xStart = Int(ceil(figure.xMin))
    let xEnd = Int(floor(figure.xMax))
    let yStart = Int(ceil(figure.yMin))
    let yEnd = Int(floor(figure.yMax))
    let step = figure.xMax - figure.xMin > 12 ? 2 : 1
    if originY, xStart <= xEnd {
        for x in stride(from: xStart, through: xEnd, by: step) where x != 0 {
            let pos = plot.toScreen(Double(x), 0)
            drawLabel(&context, size: size, text: "\(x)", at: CGPoint(x: pos.x, y: pos.y + 18), color: Palette.muted, clamp: true)
        }
    }
    if originX, yStart <= yEnd {
        for y in stride(from: yStart, through: yEnd, by: step) where y != 0 {
            let pos = plot.toScreen(0, Double(y))
            drawLabel(&context, size: size, text: "\(y)", at: CGPoint(x: pos.x - 7, y: pos.y + 3), color: Palette.muted, align: .right, clamp: true)
        }
    }
    if originX && originY {
        let origin = plot.toScreen(0, 0)
        drawLabel(&context, size: size, text: "0", at: CGPoint(x: origin.x - 7, y: origin.y + 18), color: Palette.muted, align: .right, clamp: true)
    }
    let xEndPos = plot.toScreen(figure.xMax, 0)
    drawLabel(&context, size: size, text: figure.xLabel ?? "x", at: CGPoint(x: xEndPos.x - 2, y: xEndPos.y - 8), color: Palette.ink, clamp: true)
    let yEndPos = plot.toScreen(0, figure.yMax)
    drawLabel(&context, size: size, text: figure.yLabel ?? "y", at: CGPoint(x: yEndPos.x + 8, y: yEndPos.y + 7), color: Palette.ink, clamp: true)
}

private func drawLineSpec(_ context: inout GraphicsContext, line: FigureLine, figure: Figure, plot: PlotMap) {
    let color = colorNamed(line.color, fallback: Palette.navy)
    if let x = line.x {
        strokeLine(&context, color, plot.toScreen(x, figure.yMin), plot.toScreen(x, figure.yMax), 2)
        return
    }
    guard let m = line.m else { return }
    let b = line.b ?? 0
    guard let clipped = clipLine(m, b, figure.xMin, figure.xMax, figure.yMin, figure.yMax) else { return }
    strokeLine(&context, color, plot.toScreen(clipped.0.0, clipped.0.1), plot.toScreen(clipped.1.0, clipped.1.1), 2)
}

private func drawLineSpecLabels(_ context: inout GraphicsContext, size: CGSize, line: FigureLine, figure: Figure, plot: PlotMap) {
    let color = colorNamed(line.color, fallback: Palette.navy)
    if let x = line.x {
        if let label = line.label {
            let pos = plot.toScreen(x, figure.yMax)
            drawLabel(&context, size: size, text: label, at: CGPoint(x: pos.x + 6, y: pos.y + 10), color: color, align: .left, clamp: true)
        }
        return
    }
    guard let m = line.m else { return }
    let b = line.b ?? 0
    guard let clipped = clipLine(m, b, figure.xMin, figure.xMax, figure.yMin, figure.yMax), let label = line.label else { return }
    let midX = (clipped.0.0 + clipped.1.0) / 2
    let midY = (clipped.0.1 + clipped.1.1) / 2
    let pos = plot.toScreen(midX, midY)
    drawLabel(&context, size: size, text: label, at: CGPoint(x: pos.x + 7, y: pos.y - 8), color: color, align: .left, clamp: true)
}

private func clipLine(_ m: Double, _ b: Double, _ xMin: Double, _ xMax: Double, _ yMin: Double, _ yMax: Double) -> ((Double, Double), (Double, Double))? {
    var points: [(Double, Double)] = []
    func add(_ x: Double, _ y: Double) {
        if x >= xMin - 1e-6 && x <= xMax + 1e-6 && y >= yMin - 1e-6 && y <= yMax + 1e-6 {
            if !points.contains(where: { abs($0.0 - x) < 1e-6 && abs($0.1 - y) < 1e-6 }) {
                points.append((x, y))
            }
        }
    }
    add(xMin, m * xMin + b)
    add(xMax, m * xMax + b)
    if m != 0 {
        add((yMin - b) / m, yMin)
        add((yMax - b) / m, yMax)
    } else if b >= yMin && b <= yMax {
        add(xMin, b)
        add(xMax, b)
    }
    guard points.count >= 2 else { return nil }
    return (points[0], points[1])
}

func niceMax(_ value: Double) -> Double {
    let exp = Int(floor(log10(value)))
    let base = pow(10.0, Double(exp))
    let n = value / base
    let nice: Double
    if n <= 1 { nice = 1 }
    else if n <= 2 { nice = 2 }
    else if n <= 5 { nice = 5 }
    else { nice = 10 }
    return nice * base
}

func formatTick(_ value: Double) -> String {
    abs(value - Double(Int(value))) < 1e-6 ? "\(Int(value))" : String(format: "%.1f", value)
}
