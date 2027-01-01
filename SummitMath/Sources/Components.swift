import SwiftUI

let practiceQuestions = 12
let practiceEachLevel = 4

func difficultyRank(_ difficulty: String) -> Int {
    switch difficulty.lowercased() {
    case "easy": return 0
    case "medium": return 1
    case "hard": return 2
    default: return 1
    }
}

func balancedPracticeSet(_ items: [PracticeItem]) -> [PracticeItem] {
    func takeLevel(_ level: String) -> [PracticeItem] {
        Array(items.filter { $0.exercise.difficulty.lowercased() == level }.shuffled().prefix(practiceEachLevel))
    }
    var picked = takeLevel("easy") + takeLevel("medium") + takeLevel("hard")
    if picked.count < practiceQuestions {
        let used = Set(picked.map { "\($0.lessonId)-\($0.exercise.id)" })
        picked += items.filter { !used.contains("\($0.lessonId)-\($0.exercise.id)") }
            .shuffled()
            .prefix(practiceQuestions - picked.count)
    }
    return picked.sorted { difficultyRank($0.exercise.difficulty) < difficultyRank($1.exercise.difficulty) }
}

func scoreDetail(misses: Int, saveMisses: Bool) -> String {
    if !saveMisses {
        return misses == 0 ? "No misses this time." : "\(misses) missed."
    }
    switch misses {
    case 0: return "No misses this time."
    case 1: return "One miss saved for warm-up."
    default: return "\(misses) misses saved for warm-up."
    }
}

struct SummitButton: View {
    var text: String
    var enabled: Bool = true
    var color: Color = Palette.navy
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(enabled ? .white : Palette.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .padding(.horizontal, 18)
                .background(enabled ? color : Palette.softNavy)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .disabled(!enabled)
        .buttonStyle(.plain)
    }
}

struct SummitCard<Content: View>: View {
    var onClick: (() -> Void)? = nil
    var background: Color = Palette.card
    var border: Color = Palette.line
    @ViewBuilder var content: () -> Content

    var body: some View {
        let card = VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(background)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

        if let onClick {
            Button(action: onClick) { card }
                .buttonStyle(.plain)
        } else {
            card
        }
    }
}

struct KindChip: View {
    var kind: String
    var body: some View {
        let look: (String, Color, Color) = {
            switch kind {
            case "definition": return ("Definition", Palette.softNavy, Palette.navy)
            case "property": return ("Property", Palette.softTeal, Palette.teal)
            case "theorem": return ("Theorem", Palette.softCoral, Palette.coral)
            case "proof": return ("Why it is true", Palette.softNavy, Palette.navy)
            case "note": return ("Note", Palette.softCoral, Palette.coral)
            default: return ("Idea", Palette.softNavy, Palette.navy)
            }
        }()
        Text(look.0)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(look.2)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(look.1)
            .clipShape(Capsule())
    }
}

func unitGrades(_ lessons: [LessonRef]) -> [Int] {
    Array(Set(lessons.flatMap(\.grades))).sorted()
}

func gradeChipLabel(_ grades: [Int]) -> String? {
    let sorted = Array(Set(grades)).sorted()
    if sorted.isEmpty { return nil }
    if sorted.count == 1 { return "Grade \(sorted[0])" }
    let consecutive = sorted.last! - sorted.first! + 1 == sorted.count
    if consecutive {
        return "Grades \(sorted.first!)–\(sorted.last!)"
    }
    return "Grades " + sorted.map(String.init).joined(separator: ", ")
}

struct GradeChip: View {
    var grades: [Int]
    var body: some View {
        if let label = gradeChipLabel(grades) {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Palette.navy)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Palette.softNavy)
                .clipShape(Capsule())
        }
    }
}

struct DifficultyChip: View {
    var difficulty: String
    var body: some View {
        let look: (String, Color, Color) = {
            switch difficulty.lowercased() {
            case "easy": return ("Easy", Palette.softTeal, Palette.teal)
            case "medium": return ("Medium", Palette.softNavy, Palette.navy)
            case "hard": return ("Hard", Palette.softCoral, Palette.coral)
            default: return (difficulty.prefix(1).uppercased() + difficulty.dropFirst(), Palette.softNavy, Palette.navy)
            }
        }()
        Text(look.0)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(look.2)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(look.1)
            .clipShape(Capsule())
    }
}

struct ProgressBar: View {
    var value: Double
    var color: Color = Palette.teal
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.softNavy)
                Capsule()
                    .fill(color)
                    .frame(width: max(0, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 8)
    }
}

struct StatPill: View {
    var label: String
    var value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.navy)
            Text(label).font(.system(size: 14)).foregroundColor(Palette.muted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Palette.softNavy)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct NumberBadge: View {
    var number: Int
    var done: Bool
    var color: Color = Palette.teal
    var idle: Color = Palette.softNavy
    var idleText: Color = Palette.navy
    var body: some View {
        Text("\(number)")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(done ? .white : idleText)
            .frame(width: 36, height: 36)
            .background(done ? color : idle)
            .clipShape(Circle())
    }
}

struct SectionLabel: View {
    var text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(Palette.muted)
            .padding(.bottom, 8)
    }
}

struct TwoStats: View {
    var leftLabel: String
    var leftValue: String
    var rightLabel: String
    var rightValue: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            StatPill(label: leftLabel, value: leftValue)
            StatPill(label: rightLabel, value: rightValue)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct WeekStrip: View {
    var days: [(String, String)]
    var practiced: Set<String>
    var body: some View {
        HStack {
            ForEach(days, id: \.0) { day in
                let done = practiced.contains(day.0)
                VStack(spacing: 4) {
                    ZStack {
                        Circle().fill(done ? Palette.teal : Palette.softNavy)
                        if done {
                            Text("✓").font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                        }
                    }
                    .frame(width: 28, height: 28)
                    Text(day.1)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(done ? Palette.navy : Palette.muted)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct StudentAvatarOption: Identifiable {
    var id: String
    var symbol: String
    var background: Color
    var tint: Color
}

let studentAvatars: [StudentAvatarOption] = [
    StudentAvatarOption(id: "star", symbol: "star", background: Palette.softNavy, tint: Palette.navy),
    StudentAvatarOption(id: "rocket", symbol: "airplane", background: Palette.softTeal, tint: Palette.teal),
    StudentAvatarOption(id: "bolt", symbol: "bolt", background: Palette.softCoral, tint: Palette.coral),
    StudentAvatarOption(id: "pets", symbol: "pawprint", background: Palette.softNavy, tint: Palette.navy),
    StudentAvatarOption(id: "sports", symbol: "soccerball", background: Palette.softTeal, tint: Palette.teal),
    StudentAvatarOption(id: "music", symbol: "music.note", background: Palette.softCoral, tint: Palette.coral),
    StudentAvatarOption(id: "art", symbol: "paintpalette", background: Palette.softNavy, tint: Palette.navy),
    StudentAvatarOption(id: "face", symbol: "face.smiling", background: Palette.softTeal, tint: Palette.teal),
    StudentAvatarOption(id: "trophy", symbol: "trophy", background: Palette.softCoral, tint: Palette.coral),
    StudentAvatarOption(id: "flame", symbol: "flame", background: Palette.softCoral, tint: Palette.coral),
    StudentAvatarOption(id: "spark", symbol: "sparkles", background: Palette.softNavy, tint: Palette.navy),
    StudentAvatarOption(id: "medal", symbol: "medal", background: Palette.softTeal, tint: Palette.teal),
]

func studentAvatar(_ id: String) -> StudentAvatarOption {
    studentAvatars.first { $0.id == id } ?? studentAvatars[0]
}

struct StudentAvatar: View {
    var avatarId: String
    var size: CGFloat = 52
    var selected: Bool = false
    var locked: Bool = false
    var showLockBadge: Bool? = nil
    var body: some View {
        let option = studentAvatar(avatarId)
        let badge = showLockBadge ?? locked
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: option.symbol)
                .font(.system(size: size * 0.42))
                .foregroundColor(locked ? Palette.muted : option.tint)
                .frame(width: size, height: size)
                .background(locked ? Palette.softNavy : option.background)
                .overlay(Circle().stroke(selected ? Palette.navy : Palette.line, lineWidth: selected ? 2 : 1))
                .clipShape(Circle())
            if badge {
                Image(systemName: "lock")
                    .font(.system(size: size * 0.22, weight: .semibold))
                    .foregroundColor(Palette.navy)
                    .frame(width: size * 0.50, height: size * 0.50)
                    .background(Palette.card)
                    .overlay(Circle().stroke(Palette.line, lineWidth: 1))
                    .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
    }
}

struct UnitDot: View {
    var look: UnitLook
    var filled: Bool
    var label: String? = nil
    var size: CGFloat = 28
    var body: some View {
        ZStack {
            Circle().fill(filled ? look.color : look.soft)
            Circle().stroke(Palette.line, lineWidth: 1)
            if let text = label ?? (filled ? "✓" : nil), !text.isEmpty {
                Text(text)
                    .font(.system(size: size > 30 ? 13 : 11, weight: .semibold))
                    .foregroundColor(filled ? .white : look.color)
            }
        }
        .frame(width: size, height: size)
    }
}

struct UnitPathStrip: View {
    var units: [(String, Bool)]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(units.enumerated()), id: \.offset) { index, item in
                let look = unitLook(item.0)
                UnitDot(look: look, filled: item.1, size: 22)
                if index != units.count - 1 {
                    Capsule()
                        .fill(item.1 ? look.color.opacity(0.45) : Palette.line)
                        .frame(height: 3)
                        .padding(.horizontal, 3)
                }
            }
        }
    }
}

struct CoursePathStop: View {
    var look: UnitLook
    var marker: String? = nil
    var title: String
    var subtitle: String
    var progress: Double
    var done: Bool
    var last: Bool
    var grades: [Int] = []
    var onClick: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                UnitDot(look: look, filled: done, label: marker, size: 36)
                if !last {
                    Rectangle()
                        .fill(done ? look.color.opacity(0.45) : Palette.line)
                        .frame(width: 3)
                        .frame(maxHeight: .infinity)
                }
            }
            Button(action: onClick) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(look.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if done {
                            Text("✓").font(.system(size: 16, weight: .semibold)).foregroundColor(look.color)
                        }
                    }
                    Text(subtitle).font(.system(size: 14)).foregroundColor(Palette.muted)
                    if !grades.isEmpty {
                        GradeChip(grades: grades).padding(.top, 6)
                    }
                    ProgressBar(value: progress, color: look.color)
                        .padding(.top, 6)
                }
                .padding(16)
                .background(Palette.card)
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.line, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, last ? 0 : 4)
    }
}

struct CorrectCelebration: View {
    var visible: Bool
    var body: some View {
        if visible {
            HStack(spacing: 8) {
                Text("✓").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.good)
                Text("Nice").font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.good)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.good.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .transition(.scale.combined(with: .opacity))
        }
    }
}

struct LessonFinishedBanner: View {
    var visible: Bool
    var lessonTitle: String
    var body: some View {
        if visible {
            VStack(alignment: .leading, spacing: 4) {
                Text("Lesson finished").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.good)
                Text(lessonTitle).foregroundColor(Palette.navy)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.good.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}

struct ScoreSlice: Identifiable {
    var label: String
    var correct: Int
    var total: Int
    var id: String { label }
}

struct ScoreCard: View {
    var title: String
    var score: Int
    var total: Int
    var detail: String
    var timeText: String? = nil
    var slices: [ScoreSlice] = []
    var accent: Color = Palette.navy
    var lastScore: Int? = nil
    var lastTotal: Int? = nil

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.muted)
            Text("\(score)")
                .font(.system(size: 52, weight: .bold))
                .foregroundColor(accent)
                .padding(.top, 8)
            Text("of \(total)").font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.muted)
            if let lastScore, let lastTotal, lastTotal > 0 {
                Text("Last time \(lastScore)/\(lastTotal). This time \(score)/\(total).")
                    .foregroundColor(Palette.navy)
                    .padding(.top, 8)
            }
            ProgressBar(value: Double(score) / Double(max(total, 1)), color: accent)
                .padding(.top, 12)
            if !slices.isEmpty {
                HStack(spacing: 8) {
                    ForEach(slices) { slice in
                        VStack(spacing: 2) {
                            Text("\(slice.correct)/\(slice.total)")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(accent)
                            Text(slice.label).font(.system(size: 14)).foregroundColor(Palette.muted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                        .background(Palette.softNavy)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(.top, 14)
            }
            Text(detail).foregroundColor(Palette.navy).padding(.top, 12)
            if let timeText, !timeText.isEmpty {
                Text(timeText).foregroundColor(Palette.muted).padding(.top, 4)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Palette.card)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct BadgeShelf: View {
    var units: [(String, String, Bool)]
    var nextLine: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Badges").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
            Text(nextLine).foregroundColor(Palette.muted).padding(.top, 6)
            VStack(spacing: 10) {
                ForEach(Array(stride(from: 0, to: units.count, by: 2)), id: \.self) { start in
                    HStack(spacing: 8) {
                        badgeCell(units[start])
                        if start + 1 < units.count {
                            badgeCell(units[start + 1])
                        } else {
                            Spacer().frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .padding(.top, 12)
        }
        .padding(18)
        .background(Palette.card)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func badgeCell(_ item: (String, String, Bool)) -> some View {
        let look = unitLook(item.0)
        return HStack(spacing: 8) {
            UnitDot(look: look, filled: item.2, label: item.2 ? "✓" : "", size: 28)
            Text(item.1)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(item.2 ? look.color : Palette.muted)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CenterMessage<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 12) {
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}

struct ScreenBar: View {
    var title: String
    var titleColor: Color = Palette.ink
    var onBack: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: 8) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Palette.navy)
                        .frame(width: 36, height: 36)
                }
            }
            Text(title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(titleColor)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Palette.cream)
    }
}
