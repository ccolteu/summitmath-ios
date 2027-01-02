import SwiftUI

struct LessonScreen: View {
    @ObservedObject var model: AppModel
    var lessonId: String
    var onBack: () -> Void
    var onOpenLesson: (String) -> Void

    @State private var lesson: Lesson?
    @State private var error: String?
    @State private var tab = 0

    var body: some View {
        let look = unitLook(lesson?.unitId ?? model.course?.lessons.first { $0.id == lessonId }?.unitId ?? "")
        VStack(spacing: 0) {
            ScreenBar(title: lesson?.title ?? "Lesson", titleColor: look.color, onBack: onBack)
            if let error {
                CenterMessage { Text(error) }
            } else if let loaded = lesson {
                let lessonProgress = model.progress.lessons[loaded.id]
                let practiceDone = (lessonProgress?.practiceTotal ?? 0) > 0 && (lessonProgress?.practiceBest ?? 0) >= (lessonProgress?.practiceTotal ?? 0)
                HStack(spacing: 0) {
                    tabButton(lessonProgress?.theoryRead == true ? "Learn ✓" : "Learn", 0)
                    tabButton(lessonProgress?.examplesViewed == true ? "Examples ✓" : "Examples", 1)
                    tabButton(practiceDone ? "Practice ✓" : "Practice", 2)
                }
                .background(Palette.cream)
                switch tab {
                case 0:
                    LearnTab(lesson: loaded) {
                        model.markTheoryRead(loaded.id)
                        tab = 1
                    }
                case 1:
                    ExamplesTab(lesson: loaded) {
                        model.markExamplesViewed(loaded.id)
                        tab = 2
                    }
                default:
                    PracticeTab(
                        model: model,
                        lesson: loaded,
                        lessonIds: model.course?.lessons.map(\.id) ?? [],
                        alreadyComplete: lessonCompletion(model.progress.lessons[loaded.id]) >= 1,
                        onOpenLesson: onOpenLesson
                    )
                }
            } else {
                CenterMessage { ProgressView() }
            }
        }
        .background(Palette.cream)
        .task(id: lessonId) {
            do {
                lesson = try model.lesson(lessonId)
                model.markVisit(lessonId)
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func tabButton(_ title: String, _ index: Int) -> some View {
        Button {
            tab = index
        } label: {
            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(tab == index ? Palette.navy : Palette.muted)
                Rectangle().fill(tab == index ? Palette.navy : Color.clear).frame(height: 2)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
        .buttonStyle(.plain)
    }
}

private struct LearnTab: View {
    var lesson: Lesson
    var onContinue: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                let lead = lessonLeadFigure(lesson)
                if let lead {
                    SummitCard {
                        Text("See the idea").font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.ink)
                        LessonFigure(figure: lead).padding(.top, 8)
                    }
                }
                MathText(text: lesson.summary)
                if !lesson.grades.isEmpty {
                    GradeChip(grades: lesson.grades).padding(.top, 8)
                }
                Text("About \(lesson.estimatedMinutes) minutes").foregroundColor(Palette.navy).padding(.top, 8)
                if !lesson.objectives.isEmpty {
                    SummitCard {
                        Text("You will be able to").font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.ink)
                        MathGroup(blocks: lesson.objectives.map { MathBlock(text: $0) })
                            .padding(.top, 8)
                    }
                }
                ForEach(Array(lesson.theory.enumerated()), id: \.offset) { _, block in
                    SummitCard {
                        KindChip(kind: block.kind)
                        if let title = block.title, !title.isEmpty {
                            LessonHeading(text: title).padding(.top, 8)
                        }
                        MathText(text: block.body).padding(.top, 8)
                        if let figure = block.figure, figure.caption != lead?.caption || figure.type != lead?.type {
                            LessonFigure(figure: figure).padding(.top, 10)
                        }
                    }
                }
                SummitButton(text: "See worked examples", action: onContinue)
            }
            .padding(20)
        }
    }
}

private struct ExamplesTab: View {
    var lesson: Lesson
    var onContinue: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(Array(lesson.examples.enumerated()), id: \.element.id) { index, example in
                    SummitCard {
                        Text("Example \(index + 1)").font(.system(size: 14, weight: .semibold)).foregroundColor(Palette.navy)
                        if let heading = exampleTitleIfDistinct(example.title, example.prompt) {
                            LessonHeading(text: heading).padding(.top, 4)
                        }
                        if let figure = example.figure {
                            MathText(text: example.prompt).padding(.top, 8)
                            LessonFigure(figure: figure).padding(.top, 10)
                            MathGroup(blocks: exampleStepBlocks(example)).padding(.top, 8)
                        } else {
                            MathGroup(blocks: exampleBlocks(example)).padding(.top, 8)
                        }
                    }
                }
                SummitButton(text: "Try practice questions", action: onContinue)
            }
            .padding(20)
        }
    }
}

private struct PracticeTab: View {
    @ObservedObject var model: AppModel
    var lesson: Lesson
    var lessonIds: [String]
    var alreadyComplete: Bool
    var onOpenLesson: (String) -> Void

    @State private var index = 0
    @State private var selected: String?
    @State private var checked = false
    @State private var attempts = 0
    @State private var firstWrongId: String?
    @State private var score = 0
    @State private var finished = false
    @State private var missedIds: Set<String> = []
    @State private var retryIds: Set<String>?
    @State private var startedAt = Date()
    @State private var finishedSeconds = 0
    @State private var startedComplete = false
    @State private var previousScore: SetScore?
    @State private var celebrate = false
    @State private var celebrateToken = 0

    var body: some View {
        let allExercises = lesson.exercises.sorted { difficultyRank($0.difficulty) < difficultyRank($1.difficulty) }
        let exercises = retryIds.map { ids in allExercises.filter { ids.contains($0.id) } } ?? allExercises
        if allExercises.isEmpty {
            CenterMessage { Text("Practice questions for this lesson are still being added.") }
        } else if finished {
            finishedView(exercises: exercises)
        } else if let current = exercises[safe: index] {
            questionView(current: current, exercises: exercises)
        }
    }

    private func finishedView(exercises: [Exercise]) -> some View {
        let nextId = lessonIds.firstIndex(of: lesson.id).flatMap { lessonIds[safe: $0 + 1] }
        let missedCount = missedIds.count
        let look = unitLook(lesson.unitId)
        let lessonProgress = model.progress.lessons[lesson.id]
        let lessonFinished = !startedComplete && retryIds == nil && lessonProgress?.theoryRead == true && lessonProgress?.examplesViewed == true && Double(score) / Double(max(exercises.count, 1)) >= 0.7
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                LessonFinishedBanner(visible: lessonFinished, lessonTitle: lesson.title)
                ScoreCard(
                    title: retryIds == nil ? "Practice complete" : "Retry complete",
                    score: score,
                    total: exercises.count,
                    detail: scoreDetail(misses: missedCount, saveMisses: true),
                    timeText: formatPracticeTime(finishedSeconds),
                    slices: practiceSlices(exercises, missedIds),
                    accent: look.color,
                    lastScore: retryIds == nil ? previousScore?.score : nil,
                    lastTotal: retryIds == nil ? previousScore?.total : nil
                )
                if missedCount > 0 {
                    SummitButton(text: missedCount == 1 ? "Retry the 1 you missed" : "Retry the \(missedCount) you missed") {
                        retryIds = missedIds
                        missedIds = []
                        index = 0
                        selected = nil
                        checked = false
                        attempts = 0
                        firstWrongId = nil
                        score = 0
                        finished = false
                        celebrate = false
                        celebrateToken += 1
                    }
                }
                if let nextId {
                    SummitButton(text: "Next lesson") { onOpenLesson(nextId) }
                }
            }
            .padding(20)
        }
        .onAppear {
            startedComplete = alreadyComplete
            previousScore = previousPracticeScore(model.progress.lessons[lesson.id])
        }
    }

    private func questionView(current: Exercise, exercises: [Exercise]) -> some View {
        let answeredCorrect = checked && selected == current.answerId
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Question \(index + 1) of \(exercises.count)").foregroundColor(Palette.muted)
                        Spacer()
                        HStack(spacing: 8) {
                            GradeChip(grades: current.grades.isEmpty ? lesson.grades : current.grades)
                            DifficultyChip(difficulty: current.difficulty)
                        }
                    }
                    if retryIds != nil {
                        Text("Retry · \(exercises.count) \(exercises.count == 1 ? "question" : "questions")").foregroundColor(Palette.navy)
                    }
                    MathText(text: current.prompt, textSize: 18).padding(.top, 8)
                    if let figure = current.figure {
                        LessonFigure(figure: figure).padding(.top, 10)
                    }
                    ForEach(current.choices) { choice in
                        ChoiceRow(
                            letter: choice.id.uppercased(),
                            text: choice.text,
                            selected: selected == choice.id,
                            checked: checked,
                            correct: choice.id == current.answerId,
                            wrong: choice.id == firstWrongId,
                            revealCorrect: checked
                        ) {
                            if !checked { selected = choice.id }
                        }
                    }
                    CorrectCelebration(visible: celebrate)
                    if attempts > 0 {
                        let correct = selected == current.answerId
                        SummitCard {
                            Text(checked && correct ? "Correct" : "Not quite")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(checked && correct ? Palette.good : Palette.bad)
                            if !checked, let hint = firstSentence(current.explanation) {
                                Text("First step").font(.system(size: 14, weight: .semibold)).foregroundColor(Palette.navy).padding(.top, 8)
                                MathText(text: hint)
                            }
                            if checked {
                                MathText(text: current.explanation).padding(.top, 8)
                            }
                        }
                        .id("feedback")
                    }
                    if !checked {
                        SummitButton(text: "Check answer", enabled: selected != nil && selected != firstWrongId) {
                            check(current: current)
                        }
                    } else {
                        SummitButton(text: index == exercises.count - 1 ? "See results" : "Next question") {
                            goToNext(exercises: exercises)
                        }
                    }
                }
                .padding(20)
            }
            .onChange(of: attempts) { _ in
                if attempts > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                        withAnimation { proxy.scrollTo("feedback", anchor: .bottom) }
                    }
                }
            }
            .onChange(of: answeredCorrect) { value in
                if value {
                    celebrate = true
                    celebrateToken += 1
                    let token = celebrateToken
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                        if celebrateToken == token { celebrate = false }
                    }
                } else {
                    celebrate = false
                    celebrateToken += 1
                }
            }
        }
        .onAppear {
            startedComplete = alreadyComplete
            previousScore = previousPracticeScore(model.progress.lessons[lesson.id])
        }
    }

    private func check(current: Exercise) {
        let correct = selected == current.answerId
        attempts += 1
        if correct {
            checked = true
            score += 1
            missedIds.remove(current.id)
            model.recordAnswer(lessonId: lesson.id, exerciseId: current.id, correct: true, unitId: lesson.unitId)
        } else if attempts == 1 {
            firstWrongId = selected
            selected = nil
            model.recordAnswer(lessonId: lesson.id, exerciseId: current.id, correct: false, unitId: lesson.unitId)
        } else {
            checked = true
            missedIds.insert(current.id)
            model.recordAnswer(lessonId: lesson.id, exerciseId: current.id, correct: false, unitId: lesson.unitId)
        }
    }

    private func goToNext(exercises: [Exercise]) {
        if index == exercises.count - 1 {
            if retryIds == nil {
                model.recordPractice(lessonId: lesson.id, score: score, total: exercises.count)
            }
            finishedSeconds = Int(Date().timeIntervalSince(startedAt))
            finished = true
        } else {
            index += 1
            selected = nil
            checked = false
            attempts = 0
            firstWrongId = nil
            celebrate = false
            celebrateToken += 1
        }
    }
}

struct ChoiceRow: View {
    var letter: String
    var text: String
    var selected: Bool
    var checked: Bool
    var correct: Bool
    var wrong: Bool = false
    var revealCorrect: Bool = true
    var onClick: () -> Void

    var body: some View {
        let showCorrect = checked && revealCorrect && correct
        let showWrong = wrong || (checked && revealCorrect && selected && !correct)
        let border = showCorrect ? Palette.good : showWrong ? Palette.bad : selected ? Palette.navy : Palette.line
        let background = showCorrect ? Palette.good.opacity(0.12) : showWrong ? Palette.bad.opacity(0.12) : selected ? Palette.softNavy : Palette.card
        Button(action: onClick) {
            HStack(alignment: .center, spacing: 12) {
                Text(letter).font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.navy)
                MathText(text: text, centerVertically: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(border, lineWidth: 1.5))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct LessonHeading: View {
    var text: String
    var body: some View {
        if containsMathMarkup(text) {
            MathText(text: text, fontWeight: 600)
        } else {
            Text(text).font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.ink)
        }
    }
}

func exampleBlocks(_ example: WorkedExample) -> [MathBlock] {
    [MathBlock(text: example.prompt)] + exampleStepBlocks(example)
}

func exampleStepBlocks(_ example: WorkedExample) -> [MathBlock] {
    example.steps.enumerated().map { index, step in
        MathBlock(text: step, label: "Step \(index + 1)")
    } + [MathBlock(text: example.answer, label: "Answer", labelColor: "#2A9D6E")]
}

func lessonLeadFigure(_ lesson: Lesson) -> Figure? {
    lesson.theory.first { $0.figure != nil }?.figure ?? lesson.examples.first { $0.figure != nil }?.figure
}

func firstSentence(_ text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return nil }
    if let match = trimmed.range(of: #"^(.+?[.!?])(\s|$)"#, options: .regularExpression) {
        let sentence = String(trimmed[match])
        return sentence.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return trimmed
}

func practiceSlices(_ exercises: [Exercise], _ missedIds: Set<String>) -> [ScoreSlice] {
    [("easy", "Easy"), ("medium", "Medium"), ("hard", "Hard")].compactMap { level, label in
        let group = exercises.filter { $0.difficulty.lowercased() == level }
        guard !group.isEmpty else { return nil }
        return ScoreSlice(label: label, correct: group.filter { !missedIds.contains($0.id) }.count, total: group.count)
    }
}

func formatPracticeTime(_ totalSeconds: Int) -> String {
    let minutes = totalSeconds / 60
    let seconds = totalSeconds % 60
    return minutes == 0 ? "\(seconds) sec" : "\(minutes) min \(seconds) sec"
}

func exampleTitleIfDistinct(_ title: String, _ prompt: String) -> String? {
    let heading = title.trimmingCharacters(in: .whitespacesAndNewlines)
    if heading.isEmpty { return nil }
    let normalizedTitle = normalizeExampleText(heading)
    let normalizedPrompt = normalizeExampleText(prompt)
    if normalizedTitle.isEmpty { return nil }
    if normalizedTitle == normalizedPrompt { return nil }
    if normalizedPrompt.contains(normalizedTitle) || normalizedTitle.contains(normalizedPrompt) { return nil }
    let titleTokens = normalizedTitle.split(separator: " ").filter { $0.count > 1 || $0.first?.isNumber == true }
    if titleTokens.isEmpty { return nil }
    let promptTokens = Set(normalizedPrompt.split(separator: " ").map(String.init))
    let overlap = Double(titleTokens.filter { promptTokens.contains(String($0)) }.count) / Double(titleTokens.count)
    if overlap >= 0.75 { return nil }
    let stripped = heading.replacingOccurrences(of: #"^Example\s+\d+[.:]?\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
    return stripped.isEmpty ? nil : stripped
}

func normalizeExampleText(_ text: String) -> String {
    text.lowercased()
        .replacingOccurrences(of: #"^example\s+\d+[.:]?\s*"#, with: "", options: .regularExpression)
        .replacingOccurrences(of: "$", with: "")
        .replacingOccurrences(of: "\\times", with: "x")
        .replacingOccurrences(of: "×", with: "x")
        .replacingOccurrences(of: "\\div", with: " ")
        .replacingOccurrences(of: "÷", with: " ")
        .replacingOccurrences(of: "−", with: "-")
        .replacingOccurrences(of: #"\\[a-zA-Z]+"#, with: " ", options: .regularExpression)
        .replacingOccurrences(of: #"[{}\\]"#, with: " ", options: .regularExpression)
        .replacingOccurrences(of: #"[^a-z0-9]+"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
