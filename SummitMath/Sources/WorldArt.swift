import SwiftUI

func worldTitle(_ unitId: String) -> String {
    switch unitId {
    case "number-sense": return "Numbers World"
    case "fractions-decimals": return "Fractions World"
    case "integers": return "Integers World"
    case "ratios-percent": return "Ratios World"
    case "exponents": return "Exponents World"
    case "algebra": return "Algebra World"
    case "geometry": return "Geometry World"
    case "data-probability": return "Data World"
    default: return "Math World"
    }
}

struct ChallengeBanner: View {
    var height: CGFloat = 108

    var body: some View {
        Canvas { context, size in
            drawChallengeScene(context: &context, size: size)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct TodayBanner: View {
    var height: CGFloat = 108

    var body: some View {
        Canvas { context, size in
            drawTodayScene(context: &context, size: size)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct WeekBanner: View {
    var height: CGFloat = 108

    var body: some View {
        Canvas { context, size in
            drawWeekScene(context: &context, size: size)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct WarmupBanner: View {
    var height: CGFloat = 108

    var body: some View {
        Canvas { context, size in
            drawWarmupScene(context: &context, size: size)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct QuizBanner: View {
    var height: CGFloat = 108

    var body: some View {
        Canvas { context, size in
            drawQuizScene(context: &context, size: size)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct MathWorldBanner: View {
    var height: CGFloat = 132

    var body: some View {
        Canvas { context, size in
            drawMathWorldScene(context: &context, size: size)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct WorldBanner: View {
    var unitId: String
    var height: CGFloat = 156
    var rounded: Bool = true

    var body: some View {
        let look = unitLook(unitId)
        Canvas { context, size in
            drawWorldScene(context: &context, size: size, unitId: unitId, color: look.color, soft: look.soft)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: rounded ? 22 : 0, style: .continuous))
    }
}

struct WorldMapStop: View {
    var unitId: String
    var title: String
    var subtitle: String
    var progress: Double
    var done: Bool
    var here: Bool
    var alignEnd: Bool
    var grades: [Int]
    var onClick: () -> Void

    var body: some View {
        let look = unitLook(unitId)
        HStack {
            if alignEnd { Spacer(minLength: 28) }
            Button(action: onClick) {
                VStack(alignment: .leading, spacing: 0) {
                    WorldBanner(unitId: unitId, height: 112, rounded: false)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(title)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(look.color)
                            Spacer()
                            if done {
                                Text("Cleared").font(.system(size: 14, weight: .semibold)).foregroundColor(look.color)
                            } else if here {
                                Text("You are here").font(.system(size: 14, weight: .semibold)).foregroundColor(look.color)
                            }
                        }
                        Text(subtitle).font(.system(size: 14)).foregroundColor(Palette.muted)
                        if !grades.isEmpty {
                            GradeChip(grades: grades).padding(.top, 6)
                        }
                        ProgressBar(value: progress, color: look.color).padding(.top, 6)
                    }
                    .padding(14)
                }
                .background(Palette.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(here ? look.color : Palette.line, lineWidth: here ? 2 : 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if !alignEnd { Spacer(minLength: 28) }
        }
    }
}

struct WorldPathJoin: View {
    var color: Color
    var body: some View {
        Capsule()
            .fill(color.opacity(0.45))
            .frame(width: 6, height: 22)
            .frame(maxWidth: .infinity)
    }
}

struct SkillLesson: Identifiable {
    var id: String
    var number: Int
    var done: Bool
}

struct SkillWorld: Identifiable {
    var unitId: String
    var title: String
    var lessons: [SkillLesson]
    var id: String { unitId }
}

struct SkillPath: View {
    var worlds: [SkillWorld]
    var onOpenLesson: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(worlds) { world in
                let look = unitLook(world.unitId)
                VStack(alignment: .leading, spacing: 8) {
                    Text(world.title).font(.system(size: 16, weight: .semibold)).foregroundColor(look.color)
                    SkillWorldTrail(lessons: world.lessons, look: look, onOpenLesson: onOpenLesson)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SkillWorldTrail: View {
    var lessons: [SkillLesson]
    var look: UnitLook
    var onOpenLesson: (String) -> Void

    private let node: CGFloat = 36
    private let gapX: CGFloat = 18
    private let gapY: CGFloat = 20
    private let pad: CGFloat = 7
    @State private var width: CGFloat = 320

    var body: some View {
        let readyId = lessons.first(where: { !$0.done })?.id
        let cols = max(1, Int((width - pad * 2 + gapX) / (node + gapX)))
        let rows = lessons.isEmpty ? 0 : (lessons.count + cols - 1) / cols
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                func center(_ index: Int) -> CGPoint {
                    let col = index % cols
                    let row = index / cols
                    return CGPoint(
                        x: pad + CGFloat(col) * (node + gapX) + node / 2,
                        y: pad + CGFloat(row) * (node + gapY) + node / 2
                    )
                }
                if lessons.count > 1 {
                    for index in 0..<(lessons.count - 1) {
                        let from = center(index)
                        let to = center(index + 1)
                        let lit = lessons[index].done
                        var path = Path()
                        path.move(to: from)
                        if index / cols == (index + 1) / cols {
                            path.addLine(to: to)
                        } else {
                            let midY = (from.y + to.y) / 2
                            path.addLine(to: CGPoint(x: from.x, y: midY))
                            path.addLine(to: CGPoint(x: to.x, y: midY))
                            path.addLine(to: to)
                        }
                        context.stroke(
                            path,
                            with: .color(lit ? look.color : look.color.opacity(0.28)),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                        )
                    }
                }
                for (index, lesson) in lessons.enumerated() where lesson.id == readyId {
                    let c = center(index)
                    context.fill(
                        Path(ellipseIn: CGRect(x: c.x - node / 2 - 6, y: c.y - node / 2 - 6, width: node + 12, height: node + 12)),
                        with: .color(look.color.opacity(0.20))
                    )
                    context.stroke(
                        Path(ellipseIn: CGRect(x: c.x - node / 2 - 3, y: c.y - node / 2 - 3, width: node + 6, height: node + 6)),
                        with: .color(look.color.opacity(0.55)),
                        lineWidth: 2
                    )
                }
            }
            ForEach(Array(lessons.enumerated()), id: \.element.id) { index, lesson in
                let col = index % cols
                let row = index / cols
                let ready = lesson.id == readyId
                Button {
                    onOpenLesson(lesson.id)
                } label: {
                    Text("\(lesson.number)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(lesson.done ? .white : look.color)
                        .frame(width: node, height: node)
                        .background(lesson.done ? look.color : look.soft)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(ready ? look.color : Color.clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .offset(
                    x: pad + CGFloat(col) * (node + gapX),
                    y: pad + CGFloat(row) * (node + gapY)
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: trailHeight(rows: rows), alignment: .topLeading)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { width = geo.size.width }
                    .onChange(of: geo.size.width) { width = $0 }
            }
        )
    }

    private func trailHeight(rows: Int) -> CGFloat {
        rows == 0 ? 0 : pad * 2 + node * CGFloat(rows) + gapY * CGFloat(max(0, rows - 1))
    }
}

private func drawChallengeScene(context: inout GraphicsContext, size: CGSize) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 251/255, green: 234/255, blue: 223/255)))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.18, y: size.height * 0.22 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.70))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.11, y: size.height * 0.22 - size.minSide * 0.11, width: size.minSide * 0.22, height: size.minSide * 0.22)),
        with: .color(Color(red: 248/255, green: 240/255, blue: 216/255))
    )

    var farHill = Path()
    farHill.move(to: CGPoint(x: 0, y: size.height * 0.64))
    farHill.addQuadCurve(to: CGPoint(x: size.width * 0.52, y: size.height * 0.62), control: CGPoint(x: size.width * 0.26, y: size.height * 0.42))
    farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.54), control: CGPoint(x: size.width * 0.76, y: size.height * 0.80))
    farHill.addLine(to: CGPoint(x: size.width, y: size.height))
    farHill.addLine(to: CGPoint(x: 0, y: size.height))
    farHill.closeSubpath()
    context.fill(farHill, with: .color(Color(red: 224/255, green: 122/255, blue: 61/255).opacity(0.55)))

    var nearHill = Path()
    nearHill.move(to: CGPoint(x: 0, y: size.height * 0.80))
    nearHill.addQuadCurve(to: CGPoint(x: size.width * 0.60, y: size.height * 0.82), control: CGPoint(x: size.width * 0.32, y: size.height * 0.60))
    nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72), control: CGPoint(x: size.width * 0.82, y: size.height * 0.98))
    nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
    nearHill.addLine(to: CGPoint(x: 0, y: size.height))
    nearHill.closeSubpath()
    context.fill(nearHill, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))

    let clock = CGPoint(x: size.width * 0.30, y: size.height * 0.46)
    let radius = size.minSide * 0.26
    context.fill(Path(ellipseIn: CGRect(x: clock.x - radius - 6, y: clock.y - radius - 6, width: (radius + 6) * 2, height: (radius + 6) * 2)), with: .color(.white))
    context.stroke(Path(ellipseIn: CGRect(x: clock.x - radius, y: clock.y - radius, width: radius * 2, height: radius * 2)), with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)), lineWidth: 6)
    context.fill(
        Path(roundedRect: CGRect(x: clock.x - 10, y: clock.y - radius - 16, width: 20, height: 16), cornerRadius: 4),
        with: .color(Color(red: 31/255, green: 78/255, blue: 121/255))
    )
    var minute = Path()
    minute.move(to: clock)
    minute.addLine(to: CGPoint(x: clock.x, y: clock.y - radius * 0.55))
    context.stroke(minute, with: .color(Color(red: 224/255, green: 122/255, blue: 61/255)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    var hour = Path()
    hour.move(to: clock)
    hour.addLine(to: CGPoint(x: clock.x + radius * 0.42, y: clock.y + radius * 0.18))
    context.stroke(hour, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
    context.fill(Path(ellipseIn: CGRect(x: clock.x - 6, y: clock.y - 6, width: 12, height: 12)), with: .color(Color(red: 224/255, green: 122/255, blue: 61/255)))

    let flagX = size.width * 0.62
    let flagTop = size.height * 0.22
    var pole = Path()
    pole.move(to: CGPoint(x: flagX, y: flagTop))
    pole.addLine(to: CGPoint(x: flagX, y: size.height * 0.70))
    context.stroke(pole, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    var flag = Path()
    flag.move(to: CGPoint(x: flagX, y: flagTop))
    flag.addLine(to: CGPoint(x: flagX + size.width * 0.18, y: flagTop + size.height * 0.10))
    flag.addLine(to: CGPoint(x: flagX, y: flagTop + size.height * 0.20))
    flag.closeSubpath()
    context.fill(flag, with: .color(.white))
    context.stroke(flag, with: .color(Color(red: 224/255, green: 122/255, blue: 61/255)), lineWidth: 4)
    context.fill(
        Path(ellipseIn: CGRect(x: flagX + size.width * 0.07 - 7, y: flagTop + size.height * 0.10 - 7, width: 14, height: 14)),
        with: .color(Color(red: 248/255, green: 240/255, blue: 216/255))
    )
}

private func drawTodayScene(context: inout GraphicsContext, size: CGSize) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 229/255, green: 244/255, blue: 239/255)))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.18, y: size.height * 0.22 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.70))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.11, y: size.height * 0.22 - size.minSide * 0.11, width: size.minSide * 0.22, height: size.minSide * 0.22)),
        with: .color(Color(red: 248/255, green: 240/255, blue: 216/255))
    )

    var farHill = Path()
    farHill.move(to: CGPoint(x: 0, y: size.height * 0.64))
    farHill.addQuadCurve(to: CGPoint(x: size.width * 0.52, y: size.height * 0.62), control: CGPoint(x: size.width * 0.26, y: size.height * 0.42))
    farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.54), control: CGPoint(x: size.width * 0.76, y: size.height * 0.80))
    farHill.addLine(to: CGPoint(x: size.width, y: size.height))
    farHill.addLine(to: CGPoint(x: 0, y: size.height))
    farHill.closeSubpath()
    context.fill(farHill, with: .color(Color(red: 31/255, green: 138/255, blue: 112/255).opacity(0.55)))

    var nearHill = Path()
    nearHill.move(to: CGPoint(x: 0, y: size.height * 0.80))
    nearHill.addQuadCurve(to: CGPoint(x: size.width * 0.60, y: size.height * 0.82), control: CGPoint(x: size.width * 0.32, y: size.height * 0.60))
    nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72), control: CGPoint(x: size.width * 0.82, y: size.height * 0.98))
    nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
    nearHill.addLine(to: CGPoint(x: 0, y: size.height))
    nearHill.closeSubpath()
    context.fill(nearHill, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))

    let target = CGPoint(x: size.width * 0.30, y: size.height * 0.46)
    let radius = size.minSide * 0.26
    context.fill(Path(ellipseIn: CGRect(x: target.x - radius - 6, y: target.y - radius - 6, width: (radius + 6) * 2, height: (radius + 6) * 2)), with: .color(.white))
    context.fill(Path(ellipseIn: CGRect(x: target.x - radius, y: target.y - radius, width: radius * 2, height: radius * 2)), with: .color(Color(red: 31/255, green: 138/255, blue: 112/255)))
    context.fill(Path(ellipseIn: CGRect(x: target.x - radius * 0.68, y: target.y - radius * 0.68, width: radius * 1.36, height: radius * 1.36)), with: .color(.white))
    context.fill(Path(ellipseIn: CGRect(x: target.x - radius * 0.40, y: target.y - radius * 0.40, width: radius * 0.80, height: radius * 0.80)), with: .color(Color(red: 224/255, green: 122/255, blue: 61/255)))
    context.fill(Path(ellipseIn: CGRect(x: target.x - radius * 0.16, y: target.y - radius * 0.16, width: radius * 0.32, height: radius * 0.32)), with: .color(.white))

    let flameX = size.width * 0.64
    let flameTop = size.height * 0.18
    var flame = Path()
    flame.move(to: CGPoint(x: flameX, y: flameTop))
    flame.addCurve(
        to: CGPoint(x: flameX, y: size.height * 0.70),
        control1: CGPoint(x: flameX + size.width * 0.10, y: flameTop + size.height * 0.16),
        control2: CGPoint(x: flameX + size.width * 0.09, y: size.height * 0.62)
    )
    flame.addCurve(
        to: CGPoint(x: flameX, y: flameTop),
        control1: CGPoint(x: flameX - size.width * 0.09, y: size.height * 0.62),
        control2: CGPoint(x: flameX - size.width * 0.10, y: flameTop + size.height * 0.16)
    )
    flame.closeSubpath()
    context.fill(flame, with: .color(Color(red: 224/255, green: 122/255, blue: 61/255)))

    var inner = Path()
    inner.move(to: CGPoint(x: flameX, y: flameTop + size.height * 0.18))
    inner.addCurve(
        to: CGPoint(x: flameX, y: size.height * 0.64),
        control1: CGPoint(x: flameX + size.width * 0.05, y: flameTop + size.height * 0.28),
        control2: CGPoint(x: flameX + size.width * 0.04, y: size.height * 0.60)
    )
    inner.addCurve(
        to: CGPoint(x: flameX, y: flameTop + size.height * 0.18),
        control1: CGPoint(x: flameX - size.width * 0.04, y: size.height * 0.60),
        control2: CGPoint(x: flameX - size.width * 0.05, y: flameTop + size.height * 0.28)
    )
    inner.closeSubpath()
    context.fill(inner, with: .color(Color(red: 248/255, green: 240/255, blue: 216/255)))
}

private func drawWeekScene(context: inout GraphicsContext, size: CGSize) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 231/255, green: 238/255, blue: 245/255)))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.18, y: size.height * 0.22 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.70))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.11, y: size.height * 0.22 - size.minSide * 0.11, width: size.minSide * 0.22, height: size.minSide * 0.22)),
        with: .color(Color(red: 248/255, green: 240/255, blue: 216/255))
    )

    var farHill = Path()
    farHill.move(to: CGPoint(x: 0, y: size.height * 0.64))
    farHill.addQuadCurve(to: CGPoint(x: size.width * 0.52, y: size.height * 0.62), control: CGPoint(x: size.width * 0.26, y: size.height * 0.42))
    farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.54), control: CGPoint(x: size.width * 0.76, y: size.height * 0.80))
    farHill.addLine(to: CGPoint(x: size.width, y: size.height))
    farHill.addLine(to: CGPoint(x: 0, y: size.height))
    farHill.closeSubpath()
    context.fill(farHill, with: .color(Color(red: 43/255, green: 108/255, blue: 176/255).opacity(0.45)))

    var nearHill = Path()
    nearHill.move(to: CGPoint(x: 0, y: size.height * 0.80))
    nearHill.addQuadCurve(to: CGPoint(x: size.width * 0.60, y: size.height * 0.82), control: CGPoint(x: size.width * 0.32, y: size.height * 0.60))
    nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72), control: CGPoint(x: size.width * 0.82, y: size.height * 0.98))
    nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
    nearHill.addLine(to: CGPoint(x: 0, y: size.height))
    nearHill.closeSubpath()
    context.fill(nearHill, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))

    var trail = Path()
    trail.move(to: CGPoint(x: size.width * 0.10, y: size.height * 0.52))
    trail.addQuadCurve(to: CGPoint(x: size.width * 0.46, y: size.height * 0.50), control: CGPoint(x: size.width * 0.28, y: size.height * 0.30))
    trail.addQuadCurve(to: CGPoint(x: size.width * 0.90, y: size.height * 0.42), control: CGPoint(x: size.width * 0.64, y: size.height * 0.70))
    context.stroke(trail, with: .color(.white.opacity(0.90)), style: StrokeStyle(lineWidth: 8, lineCap: .round))

    let stops: [(CGFloat, CGFloat)] = [
        (0.12, 0.50), (0.24, 0.41), (0.36, 0.42), (0.48, 0.52),
        (0.60, 0.58), (0.74, 0.55), (0.88, 0.44),
    ]
    for stop in stops {
        let center = CGPoint(x: size.width * stop.0, y: size.height * stop.1)
        context.fill(Path(ellipseIn: CGRect(x: center.x - 13, y: center.y - 13, width: 26, height: 26)), with: .color(.white))
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - 9, y: center.y - 9, width: 18, height: 18)),
            with: .color(Color(red: 31/255, green: 138/255, blue: 112/255))
        )
    }
}

private func drawWarmupScene(context: inout GraphicsContext, size: CGSize) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 248/255, green: 240/255, blue: 216/255)))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.18, y: size.height * 0.22 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.70))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.11, y: size.height * 0.22 - size.minSide * 0.11, width: size.minSide * 0.22, height: size.minSide * 0.22)),
        with: .color(Color(red: 255/255, green: 246/255, blue: 216/255))
    )

    var farHill = Path()
    farHill.move(to: CGPoint(x: 0, y: size.height * 0.64))
    farHill.addQuadCurve(to: CGPoint(x: size.width * 0.52, y: size.height * 0.62), control: CGPoint(x: size.width * 0.26, y: size.height * 0.42))
    farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.54), control: CGPoint(x: size.width * 0.76, y: size.height * 0.80))
    farHill.addLine(to: CGPoint(x: size.width, y: size.height))
    farHill.addLine(to: CGPoint(x: 0, y: size.height))
    farHill.closeSubpath()
    context.fill(farHill, with: .color(Color(red: 224/255, green: 122/255, blue: 61/255).opacity(0.45)))

    var nearHill = Path()
    nearHill.move(to: CGPoint(x: 0, y: size.height * 0.80))
    nearHill.addQuadCurve(to: CGPoint(x: size.width * 0.60, y: size.height * 0.82), control: CGPoint(x: size.width * 0.32, y: size.height * 0.60))
    nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72), control: CGPoint(x: size.width * 0.82, y: size.height * 0.98))
    nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
    nearHill.addLine(to: CGPoint(x: 0, y: size.height))
    nearHill.closeSubpath()
    context.fill(nearHill, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))

    let cardW = size.width * 0.16
    let cardH = size.height * 0.42
    let cards: [(CGFloat, CGFloat, Color)] = [
        (0.16, 0.28, Color(red: 224/255, green: 122/255, blue: 61/255)),
        (0.30, 0.22, Color(red: 31/255, green: 138/255, blue: 112/255)),
        (0.44, 0.28, Color(red: 31/255, green: 78/255, blue: 121/255)),
    ]
    for card in cards {
        let rect = CGRect(x: size.width * card.0, y: size.height * card.1, width: cardW, height: cardH)
        context.fill(Path(roundedRect: rect, cornerRadius: 10), with: .color(.white))
        context.stroke(Path(roundedRect: rect, cornerRadius: 10), with: .color(card.2), lineWidth: 4)
        context.fill(
            Path(ellipseIn: CGRect(x: rect.midX - 7, y: rect.minY + cardH * 0.38 - 7, width: 14, height: 14)),
            with: .color(card.2)
        )
        context.fill(
            Path(roundedRect: CGRect(x: rect.minX + cardW * 0.22, y: rect.minY + cardH * 0.62, width: cardW * 0.56, height: 7), cornerRadius: 4),
            with: .color(card.2.opacity(0.35))
        )
    }
}

private func drawQuizScene(context: inout GraphicsContext, size: CGSize) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 237/255, green: 231/255, blue: 245/255)))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.18, y: size.height * 0.22 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.70))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.86 - size.minSide * 0.11, y: size.height * 0.22 - size.minSide * 0.11, width: size.minSide * 0.22, height: size.minSide * 0.22)),
        with: .color(Color(red: 248/255, green: 240/255, blue: 216/255))
    )

    var farHill = Path()
    farHill.move(to: CGPoint(x: 0, y: size.height * 0.64))
    farHill.addQuadCurve(to: CGPoint(x: size.width * 0.52, y: size.height * 0.62), control: CGPoint(x: size.width * 0.26, y: size.height * 0.42))
    farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.54), control: CGPoint(x: size.width * 0.76, y: size.height * 0.80))
    farHill.addLine(to: CGPoint(x: size.width, y: size.height))
    farHill.addLine(to: CGPoint(x: 0, y: size.height))
    farHill.closeSubpath()
    context.fill(farHill, with: .color(Color(red: 107/255, green: 76/255, blue: 154/255).opacity(0.45)))

    var nearHill = Path()
    nearHill.move(to: CGPoint(x: 0, y: size.height * 0.80))
    nearHill.addQuadCurve(to: CGPoint(x: size.width * 0.60, y: size.height * 0.82), control: CGPoint(x: size.width * 0.32, y: size.height * 0.60))
    nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72), control: CGPoint(x: size.width * 0.82, y: size.height * 0.98))
    nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
    nearHill.addLine(to: CGPoint(x: 0, y: size.height))
    nearHill.closeSubpath()
    context.fill(nearHill, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))

    let board = CGRect(x: size.width * 0.18, y: size.height * 0.18, width: size.width * 0.34, height: size.height * 0.58)
    context.fill(Path(roundedRect: board, cornerRadius: 12), with: .color(.white))
    context.stroke(Path(roundedRect: board, cornerRadius: 12), with: .color(Color(red: 107/255, green: 76/255, blue: 154/255)), lineWidth: 4)
    context.fill(
        Path(roundedRect: CGRect(x: board.minX + board.width * 0.32, y: board.minY - 8, width: board.width * 0.36, height: 16), cornerRadius: 6),
        with: .color(Color(red: 107/255, green: 76/255, blue: 154/255))
    )
    let rows: [(CGFloat, Bool)] = [(0.28, true), (0.48, true), (0.68, false)]
    for row in rows {
        let cy = board.minY + board.height * row.0
        context.fill(
            Path(ellipseIn: CGRect(x: board.minX + board.width * 0.22 - 8, y: cy - 8, width: 16, height: 16)),
            with: .color(row.1 ? Color(red: 31/255, green: 138/255, blue: 112/255) : Color(red: 213/255, green: 220/255, blue: 230/255))
        )
        context.fill(
            Path(roundedRect: CGRect(x: board.minX + board.width * 0.36, y: cy - 4, width: board.width * 0.46, height: 8), cornerRadius: 4),
            with: .color(Color(red: 107/255, green: 76/255, blue: 154/255).opacity(0.28))
        )
    }

    let pencilX = size.width * 0.64
    context.fill(
        Path(roundedRect: CGRect(x: pencilX, y: size.height * 0.22, width: 18, height: size.height * 0.42), cornerRadius: 6),
        with: .color(Color(red: 224/255, green: 122/255, blue: 61/255))
    )
    var tip = Path()
    tip.move(to: CGPoint(x: pencilX, y: size.height * 0.64))
    tip.addLine(to: CGPoint(x: pencilX + 9, y: size.height * 0.74))
    tip.addLine(to: CGPoint(x: pencilX + 18, y: size.height * 0.64))
    tip.closeSubpath()
    context.fill(tip, with: .color(Color(red: 248/255, green: 240/255, blue: 216/255)))
    context.fill(Path(CGRect(x: pencilX, y: size.height * 0.22, width: 18, height: 12)), with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))
}

private func drawMathWorldScene(context: inout GraphicsContext, size: CGSize) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 231/255, green: 238/255, blue: 245/255)))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.84 - size.minSide * 0.18, y: size.height * 0.24 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.70))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.84 - size.minSide * 0.11, y: size.height * 0.24 - size.minSide * 0.11, width: size.minSide * 0.22, height: size.minSide * 0.22)),
        with: .color(Color(red: 248/255, green: 240/255, blue: 216/255))
    )

    var farHill = Path()
    farHill.move(to: CGPoint(x: 0, y: size.height * 0.62))
    farHill.addQuadCurve(to: CGPoint(x: size.width * 0.50, y: size.height * 0.58), control: CGPoint(x: size.width * 0.24, y: size.height * 0.38))
    farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.50), control: CGPoint(x: size.width * 0.76, y: size.height * 0.78))
    farHill.addLine(to: CGPoint(x: size.width, y: size.height))
    farHill.addLine(to: CGPoint(x: 0, y: size.height))
    farHill.closeSubpath()
    context.fill(farHill, with: .color(Color(red: 31/255, green: 138/255, blue: 112/255).opacity(0.55)))

    var nearHill = Path()
    nearHill.move(to: CGPoint(x: 0, y: size.height * 0.78))
    nearHill.addQuadCurve(to: CGPoint(x: size.width * 0.58, y: size.height * 0.80), control: CGPoint(x: size.width * 0.30, y: size.height * 0.58))
    nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.70), control: CGPoint(x: size.width * 0.80, y: size.height * 0.96))
    nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
    nearHill.addLine(to: CGPoint(x: 0, y: size.height))
    nearHill.closeSubpath()
    context.fill(nearHill, with: .color(Color(red: 31/255, green: 78/255, blue: 121/255)))

    var trail = Path()
    trail.move(to: CGPoint(x: size.width * 0.08, y: size.height * 0.78))
    trail.addQuadCurve(to: CGPoint(x: size.width * 0.36, y: size.height * 0.72), control: CGPoint(x: size.width * 0.22, y: size.height * 0.58))
    trail.addQuadCurve(to: CGPoint(x: size.width * 0.64, y: size.height * 0.66), control: CGPoint(x: size.width * 0.50, y: size.height * 0.86))
    trail.addQuadCurve(to: CGPoint(x: size.width * 0.92, y: size.height * 0.62), control: CGPoint(x: size.width * 0.78, y: size.height * 0.48))
    context.stroke(trail, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 8, lineCap: .round))

    let stops: [(CGFloat, CGFloat)] = [
        (0.10, 0.75), (0.22, 0.67), (0.34, 0.71), (0.46, 0.77),
        (0.58, 0.71), (0.70, 0.59), (0.82, 0.55), (0.91, 0.61),
    ]
    let colors: [Color] = [
        Color(red: 31/255, green: 78/255, blue: 121/255),
        Color(red: 31/255, green: 138/255, blue: 112/255),
        Color(red: 224/255, green: 122/255, blue: 61/255),
        Color(red: 107/255, green: 76/255, blue: 154/255),
        Color(red: 184/255, green: 134/255, blue: 11/255),
        Color(red: 43/255, green: 108/255, blue: 176/255),
        Color(red: 47/255, green: 125/255, blue: 74/255),
        Color(red: 180/255, green: 74/255, blue: 106/255),
    ]
    for (index, stop) in stops.enumerated() {
        let center = CGPoint(x: size.width * stop.0, y: size.height * stop.1)
        context.fill(Path(ellipseIn: CGRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)), with: .color(colors[index]))
    }
}

private func drawWorldScene(context: inout GraphicsContext, size: CGSize, unitId: String, color: Color, soft: Color) {
    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(soft))
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.84 - size.minSide * 0.18, y: size.height * 0.22 - size.minSide * 0.18, width: size.minSide * 0.36, height: size.minSide * 0.36)),
        with: .color(.white.opacity(0.62))
    )
    context.fill(
        Path(ellipseIn: CGRect(x: size.width * 0.72 - size.minSide * 0.08, y: size.height * 0.16 - size.minSide * 0.08, width: size.minSide * 0.16, height: size.minSide * 0.16)),
        with: .color(.white.opacity(0.28))
    )

    var hill = Path()
    hill.move(to: CGPoint(x: 0, y: size.height * 0.72))
    hill.addQuadCurve(to: CGPoint(x: size.width * 0.48, y: size.height * 0.70), control: CGPoint(x: size.width * 0.22, y: size.height * 0.50))
    hill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.62), control: CGPoint(x: size.width * 0.74, y: size.height * 0.90))
    hill.addLine(to: CGPoint(x: size.width, y: size.height))
    hill.addLine(to: CGPoint(x: 0, y: size.height))
    hill.closeSubpath()
    context.fill(hill, with: .color(color.opacity(0.90)))

    var front = Path()
    front.move(to: CGPoint(x: 0, y: size.height * 0.86))
    front.addQuadCurve(to: CGPoint(x: size.width * 0.62, y: size.height * 0.88), control: CGPoint(x: size.width * 0.34, y: size.height * 0.70))
    front.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.80), control: CGPoint(x: size.width * 0.82, y: size.height))
    front.addLine(to: CGPoint(x: size.width, y: size.height))
    front.addLine(to: CGPoint(x: 0, y: size.height))
    front.closeSubpath()
    context.fill(front, with: .color(color))

    switch unitId {
    case "number-sense": drawNumberScene(context: &context, size: size, color: color)
    case "fractions-decimals": drawFractionScene(context: &context, size: size, color: color)
    case "integers": drawIntegerScene(context: &context, size: size, color: color)
    case "ratios-percent": drawRatioScene(context: &context, size: size, color: color)
    case "exponents": drawExponentScene(context: &context, size: size, color: color)
    case "algebra": drawAlgebraScene(context: &context, size: size, color: color)
    case "geometry": drawGeometryScene(context: &context, size: size, color: color)
    default: drawDataScene(context: &context, size: size, color: color)
    }
}

private func drawNumberScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let baseY = size.height * 0.62
    let towers: [(CGFloat, CGFloat)] = [(0.16, 0.18), (0.32, 0.28), (0.48, 0.38)]
    for (x, hFrac) in towers {
        let h = size.height * hFrac
        let w = size.width * 0.12
        let rect = CGRect(x: size.width * x, y: baseY - h, width: w, height: h)
        context.fill(Path(roundedRect: rect, cornerRadius: 12), with: .color(.white))
        context.stroke(Path(roundedRect: rect, cornerRadius: 12), with: .color(color), lineWidth: 4)
        context.fill(Path(ellipseIn: CGRect(x: size.width * x + w / 2 - 5, y: baseY - h + 11, width: 10, height: 10)), with: .color(color))
    }
}

private func drawFractionScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let center = CGPoint(x: size.width * 0.34, y: size.height * 0.40)
    let radius = size.minSide * 0.24
    let circle = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    context.fill(Path(ellipseIn: circle), with: .color(.white))
    var slice = Path()
    slice.move(to: center)
    slice.addArc(center: center, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(60), clockwise: false)
    slice.closeSubpath()
    context.fill(slice, with: .color(color))
    context.stroke(Path(ellipseIn: circle), with: .color(color), lineWidth: 5)
    var top = Path()
    top.move(to: center)
    top.addLine(to: CGPoint(x: center.x, y: center.y - radius))
    context.stroke(top, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    var side = Path()
    side.move(to: center)
    side.addLine(to: CGPoint(x: center.x + radius * 0.86, y: center.y + radius * 0.50))
    context.stroke(side, with: .color(color), style: StrokeStyle(lineWidth: 4, lineCap: .round))
}

private func drawIntegerScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let y = size.height * 0.38
    let left = size.width * 0.12
    let right = size.width * 0.64
    var line = Path()
    line.move(to: CGPoint(x: left, y: y))
    line.addLine(to: CGPoint(x: right, y: y))
    context.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 10, lineCap: .round))
    context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    let zero = (left + right) / 2
    context.fill(Path(ellipseIn: CGRect(x: zero - 12, y: y - 12, width: 24, height: 24)), with: .color(.white))
    context.stroke(Path(ellipseIn: CGRect(x: zero - 12, y: y - 12, width: 24, height: 24)), with: .color(color), lineWidth: 3)
    context.fill(Path(ellipseIn: CGRect(x: left + 13, y: y - 9, width: 18, height: 18)), with: .color(color))
    context.fill(Path(ellipseIn: CGRect(x: right - 31, y: y - 9, width: 18, height: 18)), with: .color(.white))
    context.stroke(Path(ellipseIn: CGRect(x: right - 31, y: y - 9, width: 18, height: 18)), with: .color(color), lineWidth: 3)
}

private func drawRatioScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let cx = size.width * 0.34
    let top = size.height * 0.18
    var stem = Path()
    stem.move(to: CGPoint(x: cx, y: top))
    stem.addLine(to: CGPoint(x: cx, y: size.height * 0.58))
    context.stroke(stem, with: .color(color), style: StrokeStyle(lineWidth: 7, lineCap: .round))
    var beam = Path()
    beam.move(to: CGPoint(x: cx - 62, y: top + 22))
    beam.addLine(to: CGPoint(x: cx + 62, y: top + 22))
    context.stroke(beam, with: .color(color), style: StrokeStyle(lineWidth: 7, lineCap: .round))
    let leftPan = CGRect(x: cx - 78, y: top + 34, width: 40, height: 30)
    context.fill(Path(roundedRect: leftPan, cornerRadius: 8), with: .color(.white))
    context.stroke(Path(roundedRect: leftPan, cornerRadius: 8), with: .color(color), lineWidth: 3)
    context.fill(Path(roundedRect: CGRect(x: cx + 38, y: top + 34, width: 40, height: 30), cornerRadius: 8), with: .color(color))
}

private func drawExponentScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let back = CGRect(x: size.width * 0.14, y: size.height * 0.28, width: size.width * 0.22, height: size.height * 0.32)
    context.fill(Path(roundedRect: back, cornerRadius: 14), with: .color(.white))
    context.stroke(Path(roundedRect: back, cornerRadius: 14), with: .color(color), lineWidth: 4)
    context.fill(
        Path(roundedRect: CGRect(x: size.width * 0.30, y: size.height * 0.16, width: size.width * 0.16, height: size.height * 0.24), cornerRadius: 12),
        with: .color(color.opacity(0.92))
    )
    context.fill(Path(ellipseIn: CGRect(x: size.width * 0.50 - 14, y: size.height * 0.18 - 14, width: 28, height: 28)), with: .color(.white))
    context.stroke(Path(ellipseIn: CGRect(x: size.width * 0.50 - 14, y: size.height * 0.18 - 14, width: 28, height: 28)), with: .color(color), lineWidth: 3)
}

private func drawAlgebraScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let left = size.width * 0.14
    let y = size.height * 0.38
    let box = CGRect(x: left, y: y - 22, width: 52, height: 44)
    context.fill(Path(roundedRect: box, cornerRadius: 12), with: .color(.white))
    context.stroke(Path(roundedRect: box, cornerRadius: 12), with: .color(color), lineWidth: 4)
    var eqTop = Path()
    eqTop.move(to: CGPoint(x: left + 68, y: y - 12))
    eqTop.addLine(to: CGPoint(x: left + 96, y: y - 12))
    var eqBot = Path()
    eqBot.move(to: CGPoint(x: left + 68, y: y + 12))
    eqBot.addLine(to: CGPoint(x: left + 96, y: y + 12))
    context.stroke(eqTop, with: .color(color), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    context.stroke(eqBot, with: .color(color), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    context.fill(Path(roundedRect: CGRect(x: left + 112, y: y - 22, width: 44, height: 44), cornerRadius: 12), with: .color(color))
}

private func drawGeometryScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    var triangle = Path()
    triangle.move(to: CGPoint(x: size.width * 0.16, y: size.height * 0.58))
    triangle.addLine(to: CGPoint(x: size.width * 0.32, y: size.height * 0.18))
    triangle.addLine(to: CGPoint(x: size.width * 0.50, y: size.height * 0.58))
    triangle.closeSubpath()
    context.fill(triangle, with: .color(.white))
    context.stroke(triangle, with: .color(color), lineWidth: 5)
    let r = size.minSide * 0.13
    let circle = CGRect(x: size.width * 0.62 - r, y: size.height * 0.38 - r, width: r * 2, height: r * 2)
    context.fill(Path(ellipseIn: circle), with: .color(.white))
    context.stroke(Path(ellipseIn: circle), with: .color(color), lineWidth: 5)
}

private func drawDataScene(context: inout GraphicsContext, size: CGSize, color: Color) {
    let bars: [CGFloat] = [0.16, 0.28, 0.20, 0.34]
    for (index, h) in bars.enumerated() {
        let x = size.width * (0.14 + CGFloat(index) * 0.11)
        let height = size.height * h
        let rect = CGRect(x: x, y: size.height * 0.58 - height, width: size.width * 0.08, height: height)
        context.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(index % 2 == 0 ? .white : color.opacity(0.92)))
    }
    let cx = size.width * 0.70
    let cy = size.height * 0.34
    let r = size.minSide * 0.15
    let circle = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
    context.fill(Path(ellipseIn: circle), with: .color(.white))
    var slice = Path()
    slice.move(to: CGPoint(x: cx, y: cy))
    slice.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(-50), endAngle: .degrees(110), clockwise: false)
    slice.closeSubpath()
    context.fill(slice, with: .color(color))
    context.stroke(Path(ellipseIn: circle), with: .color(color), lineWidth: 3)
}

private extension CGSize {
    var minSide: CGFloat { min(width, height) }
}
