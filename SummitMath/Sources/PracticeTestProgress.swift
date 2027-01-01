import SwiftUI

struct PracticeHubScreen: View {
    @ObservedObject var model: AppModel
    var onStart: (String?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScreenBar(title: "Quiz")
            if let loaded = model.course {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        QuizBanner()
                        let last = model.progress.lastSets["all"]
                        SummitCard(onClick: { onStart(nil) }) {
                            Text("Mixed quiz").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                            Text("From every unit, easier ones first").foregroundColor(Palette.muted)
                            if let last {
                                Text("Last score: \(last.score)/\(last.total)").foregroundColor(Palette.navy)
                            }
                        }
                        ForEach(loaded.units) { unit in
                            let look = unitLook(unit.id)
                            let last = model.progress.lastSets[unit.id]
                            SummitCard(onClick: { onStart(unit.id) }) {
                                Text(unit.title).font(.system(size: 16, weight: .semibold)).foregroundColor(look.color)
                                Text(unit.description).foregroundColor(Palette.muted)
                                if let last {
                                    Text("Last score: \(last.score)/\(last.total)").foregroundColor(look.color)
                                }
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
        .background(Palette.cream)
    }
}

struct PracticeSessionScreen: View {
    @ObservedObject var model: AppModel
    var unitId: String
    var onBack: () -> Void
    @State private var items: [PracticeItem]?
    @State private var error: String?
    @State private var previousSet: SetScore?

    var body: some View {
        let resultTitle: String = {
            switch unitId {
            case "warmup": return "Warm-up"
            case "all": return "Mixed quiz"
            default: return model.course?.units.first { $0.id == unitId }?.title ?? "Quiz set"
            }
        }()
        VStack(spacing: 0) {
            ScreenBar(title: unitId == "warmup" ? "Warm-up" : "Quiz set", onBack: onBack)
            if unitId == "warmup" {
                WarmupBanner()
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
            }
            if let error {
                CenterMessage { Text(error) }
            } else if items == nil {
                CenterMessage { ProgressView() }
            } else if items?.isEmpty == true {
                CenterMessage { Text("No practice questions are available yet.") }
            } else if let items {
                QuestionSession(
                    model: model,
                    items: items,
                    timedSeconds: nil,
                    setLabel: nil,
                    resultTitle: resultTitle,
                    saveMissesForWarmup: unitId != "warmup",
                    lastScore: previousSet?.score,
                    lastTotal: previousSet?.total,
                    onFinished: { score, total, _ in
                        model.recordSet(setId: unitId, score: score, total: total)
                    }
                )
            }
        }
        .background(Palette.cream)
        .task(id: unitId) {
            previousSet = model.progress.lastSets[unitId]
            do {
                if unitId == "warmup" {
                    items = try model.warmupItems()
                } else {
                    let all = try model.practiceItems()
                    let filtered = unitId == "all" ? all : all.filter { $0.unitId == unitId }
                    items = balancedPracticeSet(filtered)
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct TestScreen: View {
    @ObservedObject var model: AppModel
    var onStart: () -> Void

    var body: some View {
        let minutes = model.weeklyTest?.minutes ?? model.course?.testInfo?.minutes ?? 45
        let questionCount = model.weeklyTest?.questions.count ?? model.course?.testInfo?.questions ?? 34
        VStack(spacing: 0) {
            ScreenBar(title: "Timed test")
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ChallengeBanner()
                    let last = model.progress.tests.first
                    let weekLabel = model.weeklyTest?.resolvedWeekYearLabel() ?? {
                        let pair = currentDisplayWeekYear()
                        return "Week \(pair.0), \(pair.1)"
                    }()
                    SummitCard {
                        Text(weekLabel).font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                        Text(weeklyTestCountdownLine()).foregroundColor(Palette.muted).padding(.top, 8)
                        Text("\(questionCount) questions · \(minutes) minutes · 4 choices each").foregroundColor(Palette.muted).padding(.top, 8)
                        Text("Work at a steady pace. There is no penalty for guessing, so answer every question.").padding(.top, 8)
                        if let last {
                            Text("Last score: \(last.score)/\(last.total)").foregroundColor(Palette.navy).padding(.top, 8)
                        }
                        SummitButton(text: "Start test", action: onStart).padding(.top, 16)
                    }
                    if !model.progress.tests.isEmpty {
                        Text("Recent scores").font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.ink)
                        ForEach(model.progress.tests) { attempt in
                            SummitCard {
                                Text("\(attempt.score) / \(attempt.total)").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                                Text(formatDate(attempt.date)).foregroundColor(Palette.muted)
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        .background(Palette.cream)
        .task { await model.refreshWeeklyTest() }
    }
}

struct TestRunScreen: View {
    @ObservedObject var model: AppModel
    var onFinished: () -> Void
    @State private var items: [PracticeItem]?
    @State private var previousTest: TestAttempt?

    var body: some View {
        let minutes = model.weeklyTest?.minutes ?? model.course?.testInfo?.minutes ?? 45
        let weekLabel = model.weeklyTest?.resolvedWeekYearLabel() ?? {
            let pair = currentDisplayWeekYear()
            return "Week \(pair.0), \(pair.1)"
        }()
        VStack(spacing: 0) {
            if items == nil {
                ScreenBar(title: weekLabel)
                CenterMessage { ProgressView() }
            } else if items?.isEmpty == true {
                ScreenBar(title: weekLabel)
                CenterMessage { Text("Add lesson practice questions before taking a test.") }
            } else if let items {
                QuestionSession(
                    model: model,
                    items: items,
                    timedSeconds: minutes * 60,
                    setLabel: nil,
                    headerTitle: weekLabel,
                    resultTitle: model.weeklyTest?.resolvedWeekYearLabel() ?? "Timed test",
                    lastScore: previousTest?.score,
                    lastTotal: previousTest?.total,
                    onFinished: { score, total, seconds in
                        model.recordTest(score: score, total: total, seconds: seconds)
                    }
                )
            }
        }
        .background(Palette.cream)
        .task {
            previousTest = model.progress.tests.first
            items = await model.timedTestItems()
        }
    }
}

struct QuestionSession: View {
    @ObservedObject var model: AppModel
    var items: [PracticeItem]
    var timedSeconds: Int?
    var setLabel: String?
    var headerTitle: String? = nil
    var resultTitle: String
    var saveMissesForWarmup: Bool = true
    var lastScore: Int?
    var lastTotal: Int?
    var onFinished: (Int, Int, Int) -> Void

    @State private var index = 0
    @State private var selected: String?
    @State private var answers: [Int: String] = [:]
    @State private var finished = false
    @State private var remaining = 0
    @State private var startedAt = Date()
    @State private var resultsSaved = false
    @State private var recorded: Set<Int> = []

    var body: some View {
        Group {
            if finished {
                resultsView
            } else if let item = items[safe: index] {
                questionView(item)
            }
        }
        .onAppear {
            remaining = timedSeconds ?? 0
            startedAt = Date()
        }
        .task(id: timedSeconds) {
            guard timedSeconds != nil else { return }
            while remaining > 0 && !finished {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if !finished { remaining -= 1 }
            }
            if !finished {
                recordRemainingTimedAnswers()
                finished = true
            }
        }
    }

    private func recordQuestion(_ questionIndex: Int, choice: String?) {
        guard !recorded.contains(questionIndex), items.indices.contains(questionIndex) else { return }
        let item = items[questionIndex]
        recorded.insert(questionIndex)
        if let choice {
            answers[questionIndex] = choice
            model.recordAnswer(
                lessonId: item.lessonId,
                exerciseId: item.exercise.id,
                correct: choice == item.exercise.answerId,
                unitId: item.unitId
            )
        } else if timedSeconds != nil {
            model.recordAnswer(
                lessonId: item.lessonId,
                exerciseId: item.exercise.id,
                correct: false,
                unitId: item.unitId
            )
        }
    }

    private func recordRemainingTimedAnswers() {
        guard timedSeconds != nil else { return }
        for questionIndex in items.indices {
            let choice = answers[questionIndex] ?? (questionIndex == index ? selected : nil)
            recordQuestion(questionIndex, choice: choice)
        }
    }

    private var resultsView: some View {
        let score = items.indices.filter { answers[$0] == items[$0].exercise.answerId }.count
        let seconds = Int(Date().timeIntervalSince(startedAt))
        let misses = items.count - score
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ScoreCard(
                    title: resultTitle,
                    score: score,
                    total: items.count,
                    detail: scoreDetail(misses: misses, saveMisses: saveMissesForWarmup),
                    timeText: formatPracticeTime(seconds),
                    slices: difficultySlices(items, answers),
                    lastScore: lastScore,
                    lastTotal: lastTotal
                )
                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    let chosen = answers[i]
                    let correct = chosen == item.exercise.answerId
                    SummitCard {
                        HStack {
                            Text(item.lessonTitle).foregroundColor(Palette.muted)
                            Spacer()
                            HStack(spacing: 8) {
                                GradeChip(grades: item.exercise.grades)
                                DifficultyChip(difficulty: item.exercise.difficulty)
                            }
                        }
                        MathText(text: item.exercise.prompt).padding(.top, 6)
                        if let figure = item.exercise.figure {
                            LessonFigure(figure: figure).padding(.top, 8)
                        }
                        Text(correct ? "Correct" : "Your answer: \(chosen?.uppercased() ?? "blank") · Correct: \(item.exercise.answerId.uppercased())")
                            .foregroundColor(correct ? Palette.good : Palette.bad)
                            .padding(.top, 6)
                        MathText(text: item.exercise.explanation).padding(.top, 6)
                    }
                }
            }
            .padding(20)
        }
        .onAppear {
            if !resultsSaved {
                resultsSaved = true
                onFinished(score, items.count, seconds)
            }
        }
    }

    private func questionView(_ item: PracticeItem) -> some View {
        VStack(spacing: 0) {
            if let headerTitle, !headerTitle.isEmpty {
                HStack(alignment: .center, spacing: 12) {
                    Text(headerTitle)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(Palette.ink)
                    Spacer()
                    if timedSeconds != nil {
                        Text(formatClock(remaining))
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(Palette.ink)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Question \(index + 1) of \(items.count)").foregroundColor(Palette.muted)
                    Spacer()
                    HStack(spacing: 8) {
                        GradeChip(grades: item.exercise.grades)
                        DifficultyChip(difficulty: item.exercise.difficulty)
                    }
                }
                if let setLabel, !setLabel.isEmpty {
                    Text(setLabel).foregroundColor(Palette.navy)
                }
                MathText(text: item.exercise.prompt, textSize: 18).padding(.top, 8)
                if let figure = item.exercise.figure {
                    LessonFigure(figure: figure).padding(.top, 10)
                }
                ForEach(item.exercise.choices) { choice in
                    ChoiceRow(
                        letter: choice.id.uppercased(),
                        text: choice.text,
                        selected: selected == choice.id,
                        checked: false,
                        correct: false
                    ) { selected = choice.id }
                }
                SummitButton(text: index == items.count - 1 ? "Finish" : "Next", enabled: selected != nil || timedSeconds != nil) {
                    recordQuestion(index, choice: selected)
                    if index == items.count - 1 {
                        recordRemainingTimedAnswers()
                        finished = true
                    } else {
                        index += 1
                        selected = answers[index]
                    }
                }
            }
            .padding(20)
            }
        }
    }
}

private func difficultySlices(_ items: [PracticeItem], _ answers: [Int: String]) -> [ScoreSlice] {
    [("easy", "Easy"), ("medium", "Medium"), ("hard", "Hard")].compactMap { level, label in
        let indexed = items.enumerated().filter { $0.element.exercise.difficulty.lowercased() == level }
        guard !indexed.isEmpty else { return nil }
        let correct = indexed.filter { answers[$0.offset] == $0.element.exercise.answerId }.count
        return ScoreSlice(label: label, correct: correct, total: indexed.count)
    }
}

func formatClock(_ totalSeconds: Int) -> String {
    String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
}

func formatDate(_ time: Int64) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "MMM d, h:mm a"
    return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(time) / 1000))
}
