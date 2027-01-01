import SwiftUI

enum Route: Hashable {
    case unit(String)
    case lesson(String)
    case practiceSession(String)
    case testRun
    case progress
    case parent
    case about
    case profile
}

struct HomeScreen: View {
    @ObservedObject var model: AppModel
    var onOpenLearn: () -> Void
    var onOpenLesson: (String) -> Void
    var onOpenPractice: () -> Void
    var onOpenWarmup: () -> Void
    var onOpenTest: () -> Void
    var onOpenProgress: () -> Void
    var onOpenParent: () -> Void
    var onOpenAbout: () -> Void
    var onOpenProfile: () -> Void

    var body: some View {
        if model.loading {
            CenterMessage { ProgressView() }
        } else if model.error != nil || model.course == nil {
            CenterMessage {
                Text(model.error ?? "Content is missing.")
                SummitButton(text: "Try again") { model.refresh() }
            }
        } else if let loaded = model.course {
            homeList(loaded)
        }
    }

    private func homeList(_ loaded: Course) -> some View {
        let progress = model.progress
        let completion = loaded.lessons.isEmpty ? 0.0 : loaded.lessons.map { lessonCompletion(progress.lessons[$0.id]) }.reduce(0, +) / Double(loaded.lessons.count)
        let continueId = progress.lastLessonId ?? loaded.lessons.first?.id
        let continueLesson = loaded.lessons.first { $0.id == continueId }
        let todayCount = dailyCountToday(progress)
        let goalProgress = min(max(Double(todayCount) / Double(dailyGoal), 0), 1)
        let weekDays = thisWeekDays()
        let practicedDays = Set(weekDays.map(\.0).filter { practicedOn(progress, $0) })
        let continueLook = unitLook(continueLesson?.unitId ?? loaded.units.first?.id ?? "")
        let unitPath = loaded.units.map { unit -> (String, Bool) in
            let unitLessons = loaded.lessons.filter { $0.unitId == unit.id }
            let done = !unitLessons.isEmpty && unitLessons.allSatisfy { lessonCompletion(progress.lessons[$0.id]) >= 1 }
            return (unit.id, done)
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpenProfile) {
                    HStack(spacing: 12) {
                        StudentAvatar(avatarId: progress.avatarId)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Summit Math").font(.system(size: 30, weight: .bold)).foregroundColor(Palette.ink)
                            Text(progress.studentName.isEmpty ? "Add your name" : "Hi, \(progress.studentName)")
                                .foregroundColor(Palette.muted)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)

                nextCard(loaded: loaded, continueLesson: continueLesson, continueLook: continueLook, todayCount: todayCount)
                weeklyCard()
                todayCard(todayCount: todayCount, goalProgress: goalProgress, progress: progress)
                weekCard(progress: progress, weekDays: weekDays, practicedDays: practicedDays)
                courseMapCard(loaded: loaded, completion: completion, unitPath: unitPath, progress: progress)
                SummitCard(onClick: onOpenWarmup) {
                    Text("Warm-up").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                    WarmupBanner().padding(.top, 10)
                    Text(progress.missed.isEmpty ? "A short set to start" : "From recent misses")
                        .foregroundColor(Palette.muted)
                        .padding(.top, 10)
                }
                let lastQuiz = progress.lastSets["all"]
                SummitCard(onClick: onOpenPractice) {
                    Text("Quiz").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                    QuizBanner().padding(.top, 10)
                    Text(lastQuiz.map { "Last score: \($0.score)/\($0.total)" } ?? "12 questions")
                        .foregroundColor(Palette.muted)
                        .padding(.top, 10)
                }
                SummitButton(text: "Parent check-in", action: onOpenParent)
                SummitButton(text: "About", action: onOpenAbout)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 28)
        }
        .background(Palette.cream)
    }

    private func nextCard(loaded: Course, continueLesson: LessonRef?, continueLook: UnitLook, todayCount: Int) -> some View {
        let remaining = max(dailyGoal - todayCount, 0)
        let name = model.progress.studentName.trimmingCharacters(in: .whitespacesAndNewlines)
        let unit = loaded.units.first { $0.id == continueLesson?.unitId }
        let leftInUnit = unit.map { lessonsLeftInUnit($0, course: loaded, progress: model.progress) } ?? 0
        let headline: String = {
            if remaining > 0 && !name.isEmpty && remaining == 1 { return "\(name), 1 question left for today's goal" }
            if remaining > 0 && !name.isEmpty { return "\(name), \(remaining) questions left for today's goal" }
            if remaining > 0 && remaining == 1 { return "1 question left for today's goal" }
            if remaining > 0 { return "\(remaining) questions left for today's goal" }
            return continueLesson?.title ?? "Lesson 1"
        }()
        let continueUnitId = continueLesson?.unitId ?? loaded.units.first?.id ?? ""
        let unitTitle = unit.map { worldTitle($0.id) } ?? "Numbers World"
        let unitLine = leftInUnit == 1 ? "\(unitTitle) (1 lesson left)" : "\(unitTitle) (\(leftInUnit) lessons left)"
        return SummitCard(
            onClick: { if let id = continueLesson?.id { onOpenLesson(id) } else { onOpenLearn() } },
            background: continueLook.soft,
            border: continueLook.color
        ) {
            SectionLabel(text: "Next")
            WorldBanner(unitId: continueUnitId, height: 108)
            Text(headline).font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink).padding(.top, 12)
            Text(unitLine).foregroundColor(continueLook.color).padding(.top, 6)
            SummitButton(text: "Start", color: continueLook.color) {
                if let id = continueLesson?.id { onOpenLesson(id) } else { onOpenLearn() }
            }
            .padding(.top, 12)
        }
    }

    private func weeklyCard() -> some View {
        let lastTest = model.progress.tests.first
        let weekLabel = model.weeklyTest?.resolvedWeekYearLabel() ?? {
            let pair = currentDisplayWeekYear()
            return "Week \(pair.0), \(pair.1)"
        }()
        return SummitCard(onClick: onOpenTest) {
            SectionLabel(text: "New test every week")
            ChallengeBanner()
            Text(weekLabel).font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink).padding(.top, 12)
            Text(weeklyTestCountdownLine()).foregroundColor(Palette.muted).padding(.top, 6)
            if let lastTest {
                Text("Last score: \(lastTest.score)/\(lastTest.total)").foregroundColor(Palette.muted).padding(.top, 6)
            }
            SummitButton(text: "Start test", action: onOpenTest).padding(.top, 12)
        }
    }

    private func todayCard(todayCount: Int, goalProgress: Double, progress: CourseProgress) -> some View {
        SummitCard {
            Text("Today").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
            TodayBanner().padding(.top, 10)
            if todayCount >= dailyGoal {
                Text("\(todayCount) answered · goal reached").padding(.top, 8)
            } else {
                Text("Daily goal: \(dailyGoal) questions").padding(.top, 8)
                Text("Answered today: \(todayCount)").padding(.top, 6)
            }
            ProgressBar(value: goalProgress).padding(.top, 10)
            Text(streakLine(progress: progress, todayCount: todayCount)).foregroundColor(Palette.muted).padding(.top, 10)
            if freezeUsedThisWeek(progress) {
                Text("A freeze day is holding this week's streak.").foregroundColor(Palette.navy).padding(.top, 6)
            }
        }
    }

    private func streakLine(progress: CourseProgress, todayCount: Int) -> String {
        if progress.streakDays > 0 && todayCount > 0 { return "\(progress.streakDays)-day streak" }
        if progress.streakDays > 0 { return "Answer a question to keep your \(progress.streakDays)-day streak" }
        return "Answer a question to start a streak"
    }

    private func weekCard(progress: CourseProgress, weekDays: [(String, String)], practicedDays: Set<String>) -> some View {
        SummitCard {
            Text("This week").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
            WeekBanner().padding(.top, 10)
            Text("\(daysPracticedThisWeek(progress)) of 7 days practiced").foregroundColor(Palette.muted).padding(.top, 10)
            WeekStrip(days: weekDays, practiced: practicedDays).padding(.top, 12)
        }
    }

    private func courseMapCard(loaded: Course, completion: Double, unitPath: [(String, Bool)], progress: CourseProgress) -> some View {
        SummitCard(onClick: onOpenProgress) {
            Text("Progress").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
            MathWorldBanner().padding(.top, 10)
            Text("\(loaded.units.count) worlds · \(loaded.lessons.count) lessons").padding(.top, 12)
            ProgressBar(value: completion).padding(.top, 10)
            UnitPathStrip(units: unitPath).padding(.top, 12)
            TwoStats(
                leftLabel: "Lessons done",
                leftValue: "\(progress.lessons.filter { lessonCompletion($0.value) >= 1 }.count)/\(loaded.lessons.count)",
                rightLabel: "Timed tests",
                rightValue: "\(progress.tests.count)"
            )
            .padding(.top, 14)
        }
    }
}

struct LearnScreen: View {
    @ObservedObject var model: AppModel
    var onOpenUnit: (String) -> Void
    var onOpenLesson: (String) -> Void
    @State private var query = ""

    var body: some View {
        VStack(spacing: 0) {
            ScreenBar(title: "Learn")
            if let loaded = model.course {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundColor(Palette.muted)
                            TextField("Search lessons", text: $query)
                        }
                        .padding(12)
                        .background(Palette.card)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.line, lineWidth: 1))
                        if !query.isEmpty {
                            ForEach(loaded.lessons.filter { $0.title.localizedCaseInsensitiveContains(query) }) { lesson in
                                lessonRow(lesson)
                            }
                        } else {
                            let continueId = model.progress.lastLessonId ?? loaded.lessons.first?.id
                            let hereUnitId = loaded.lessons.first { $0.id == continueId }?.unitId
                            ForEach(Array(loaded.units.enumerated()), id: \.element.id) { index, unit in
                                let look = unitLook(unit.id)
                                let unitLessons = loaded.lessons.filter { $0.unitId == unit.id }
                                let unitProgress = unitLessons.isEmpty ? 0.0 : unitLessons.map { lessonCompletion(model.progress.lessons[$0.id]) }.reduce(0, +) / Double(unitLessons.count)
                                let done = !unitLessons.isEmpty && unitLessons.allSatisfy { lessonCompletion(model.progress.lessons[$0.id]) >= 1 }
                                let first = unitLessons.map(\.number).min()
                                let last = unitLessons.map(\.number).max()
                                let lessonRange: String = {
                                    guard let first, let last else { return "No lessons" }
                                    return first == last ? "Lesson \(first)" : "Lessons \(first)-\(last)"
                                }()
                                WorldMapStop(
                                    unitId: unit.id,
                                    title: worldTitle(unit.id),
                                    subtitle: "\(lessonRange) · \(unit.description)",
                                    progress: unitProgress,
                                    done: done,
                                    here: unit.id == hereUnitId,
                                    alignEnd: index % 2 == 1,
                                    grades: unitGrades(unitLessons),
                                    onClick: { onOpenUnit(unit.id) }
                                )
                                if index != loaded.units.count - 1 {
                                    WorldPathJoin(color: look.color)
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

    private func lessonRow(_ lesson: LessonRef) -> some View {
        let look = unitLook(lesson.unitId)
        let done = lessonCompletion(model.progress.lessons[lesson.id]) >= 1
        return SummitCard(onClick: { onOpenLesson(lesson.id) }) {
            HStack(spacing: 12) {
                NumberBadge(number: lesson.number, done: done, color: look.color, idle: look.soft, idleText: look.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lesson.title).font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.ink)
                    Text(done ? "Completed" : "Learn, examples, practice").foregroundColor(Palette.muted)
                    if !lesson.grades.isEmpty {
                        GradeChip(grades: lesson.grades).padding(.top, 6)
                    }
                }
            }
        }
    }
}

struct UnitScreen: View {
    @ObservedObject var model: AppModel
    var unitId: String
    var onBack: () -> Void
    var onOpenLesson: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let loaded = model.course, let unit = loaded.units.first(where: { $0.id == unitId }) {
                let look = unitLook(unit.id)
                let lessons = loaded.lessons.filter { $0.unitId == unitId }
                ScreenBar(title: worldTitle(unit.id), titleColor: look.color, onBack: onBack)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        WorldBanner(unitId: unit.id)
                        Text(unit.description).foregroundColor(Palette.muted).padding(.top, 14).padding(.bottom, 16)
                        ForEach(Array(lessons.enumerated()), id: \.element.id) { index, lesson in
                            let done = lessonCompletion(model.progress.lessons[lesson.id]) >= 1
                            CoursePathStop(
                                look: look,
                                marker: "\(lesson.number)",
                                title: lesson.title,
                                subtitle: done ? "Completed" : "Learn, examples, practice",
                                progress: lessonCompletion(model.progress.lessons[lesson.id]),
                                done: done,
                                last: index == lessons.count - 1,
                                grades: lesson.grades,
                                onClick: { onOpenLesson(lesson.id) }
                            )
                        }
                    }
                    .padding(20)
                }
            }
        }
        .background(Palette.cream)
    }
}

struct AboutScreen: View {
    var onBack: () -> Void

    var body: some View {
        let description = (Bundle.main.url(forResource: "full_description", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let blocks = description.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        VStack(spacing: 0) {
            ScreenBar(title: "About", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        let heading = !block.contains("\n") && block == block.uppercased() && block.contains(where: \.isLetter)
                        Text(block)
                            .font(.system(size: heading ? 18 : 16, weight: heading ? .semibold : .regular))
                            .foregroundColor(heading ? Palette.navy : Palette.ink)
                    }
                }
                .padding(20)
            }
        }
        .background(Palette.cream)
    }
}
