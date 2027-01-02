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
            onClick: { if let id = continueLesson?.id { onOpenLesson(id) } else { onOpenLearn() } }
        ) {
            SectionLabel(text: "Next")
            WorldBanner(unitId: continueUnitId, height: 108)
            Text(headline).font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink).padding(.top, 12)
            Text(unitLine).foregroundColor(continueLook.color).padding(.top, 6)
            SummitButton(text: "Start") {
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
        let about = parseAbout(description)
        VStack(spacing: 0) {
            ScreenBar(title: "About", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let headline = about.intro.first {
                        Text(headline)
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(Palette.ink)
                    }
                    ForEach(Array(about.highlights.enumerated()), id: \.offset) { _, highlight in
                        HStack(alignment: .top, spacing: 10) {
                            Circle()
                                .fill(Palette.navy)
                                .frame(width: 8, height: 8)
                                .padding(.top, 7)
                            Text(highlight)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Palette.ink)
                        }
                    }
                    ForEach(Array(about.intro.dropFirst().enumerated()), id: \.offset) { _, paragraph in
                        Text(paragraph)
                            .font(.system(size: 16))
                            .foregroundColor(Palette.ink)
                    }
                    if !about.facts.isEmpty {
                        VStack(spacing: 10) {
                            ForEach(Array(stride(from: 0, to: about.facts.count, by: 2)), id: \.self) { start in
                                HStack(spacing: 10) {
                                    AboutFactCard(fact: about.facts[start])
                                    if start + 1 < about.facts.count {
                                        AboutFactCard(fact: about.facts[start + 1])
                                    } else {
                                        Color.clear.frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                    }
                    ForEach(Array(about.sections.enumerated()), id: \.offset) { _, section in
                        AboutSectionCard(section: section)
                    }
                    if !about.units.isEmpty {
                        Text(about.lessonsHeading.isEmpty ? "What the 37 lessons cover" : about.lessonsHeading)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .padding(.top, 4)
                        ForEach(Array(about.units.enumerated()), id: \.offset) { _, unit in
                            AboutUnitCard(unit: unit)
                        }
                    }
                    ForEach(Array(about.footer.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 14))
                            .foregroundColor(Palette.muted)
                    }
                }
                .padding(20)
            }
        }
        .background(Palette.cream)
    }
}

private struct AboutFactCard: View {
    var fact: AboutFact
    var body: some View {
        SummitCard {
            Text(fact.value)
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(Palette.navy)
            Text(fact.label)
                .font(.system(size: 14))
                .foregroundColor(Palette.muted)
                .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct AboutSectionCard: View {
    var section: AboutSection
    var body: some View {
        SummitCard {
            Text(section.title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Palette.ink)
            ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { index, paragraph in
                Text(paragraph)
                    .font(.system(size: 16))
                    .foregroundColor(Palette.ink)
                    .padding(.top, index == 0 ? 10 : 8)
            }
            ForEach(Array(section.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Palette.cream)
                        .frame(width: 28, height: 28)
                        .background(Palette.navy)
                        .clipShape(Circle())
                    Text(step)
                        .font(.system(size: 16))
                        .foregroundColor(Palette.ink)
                }
                .padding(.top, index == 0 && section.paragraphs.isEmpty ? 10 : 12)
            }
            ForEach(Array(section.items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(Palette.navy)
                        .frame(width: 8, height: 8)
                        .padding(.top, 6)
                    Text(item)
                        .font(.system(size: 16))
                        .foregroundColor(Palette.ink)
                }
                .padding(.top, index == 0 && section.paragraphs.isEmpty && section.steps.isEmpty ? 10 : 10)
            }
            if let closing = section.closing {
                Text(closing)
                    .font(.system(size: 16))
                    .foregroundColor(Palette.ink)
                    .padding(.top, 12)
            }
        }
    }
}

private struct AboutUnitCard: View {
    var unit: AboutUnit
    var body: some View {
        let look = unitLook(unit.unitId)
        SummitCard(background: look.soft, border: look.color) {
            Text(unit.name)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(look.color)
            ForEach(Array(unit.lessons.enumerated()), id: \.offset) { index, lesson in
                Text(lesson)
                    .font(.system(size: 16))
                    .foregroundColor(Palette.ink)
                    .padding(.top, index == 0 ? 10 : 6)
            }
        }
    }
}

private struct AboutFact {
    var value: String
    var label: String
}

private struct AboutSection {
    var title: String
    var paragraphs: [String] = []
    var items: [String] = []
    var steps: [String] = []
    var closing: String? = nil
}

private struct AboutUnit {
    var name: String
    var unitId: String
    var lessons: [String]
}

private struct AboutContent {
    var intro: [String] = []
    var facts: [AboutFact] = []
    var sections: [AboutSection] = []
    var lessonsHeading: String = ""
    var units: [AboutUnit] = []
    var footer: [String] = []
    var highlights: [String] = []
}

private func parseAbout(_ text: String) -> AboutContent {
    let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    var about = AboutContent()
    var heading: String?
    var inLessons = false
    var introBuf = ""
    var body: [String] = []
    var unitName: String?
    var unitLessons: [String] = []

    func isHeading(_ line: String) -> Bool {
        !line.isEmpty && line == line.uppercased() && line.contains(where: \.isLetter)
    }

    func flushIntro() {
        let paragraph = introBuf.trimmingCharacters(in: .whitespacesAndNewlines)
        if !paragraph.isEmpty { about.intro.append(paragraph) }
        introBuf = ""
    }

    func flushUnit() {
        if let name = unitName, !unitLessons.isEmpty {
            about.units.append(AboutUnit(name: name, unitId: aboutUnitId(name), lessons: unitLessons))
        }
        unitName = nil
        unitLessons = []
    }

    func flushSection() {
        guard let current = heading else { return }
        let block = body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        body = []
        if block.isEmpty || inLessons { return }
        let section = aboutSection(current, block)
        if about.facts.isEmpty && !section.items.isEmpty {
            about.facts = aboutFacts(section.items)
        }
        about.sections.append(section)
    }

    for line in lines {
        if isHeading(line) {
            flushIntro()
            flushSection()
            flushUnit()
            heading = line
            inLessons = line.hasPrefix("WHAT THE") && line.contains("LESSON")
            if inLessons { about.lessonsHeading = aboutTitle(line) }
        } else if heading == nil && line.isEmpty {
            flushIntro()
        } else if heading == nil && line.hasPrefix("- ") {
            flushIntro()
            about.highlights.append(String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces))
        } else if heading == nil {
            introBuf += introBuf.isEmpty ? line : " \(line)"
        } else if inLessons && line.isEmpty {
            flushUnit()
        } else if inLessons && line.first?.isNumber == true {
            unitLessons.append(line)
        } else if inLessons && !aboutUnitId(line).isEmpty {
            flushUnit()
            unitName = line
        } else if inLessons && !line.isEmpty {
            flushUnit()
            about.footer.append(line)
        } else {
            body.append(line)
        }
    }
    flushIntro()
    flushSection()
    flushUnit()
    return about
}

private func aboutSection(_ heading: String, _ block: String) -> AboutSection {
    let title = aboutTitle(heading)
    let lines = block.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    if heading == "WHAT THE APP INCLUDES" {
        return AboutSection(
            title: title,
            paragraphs: lines.filter { $0.hasSuffix(":") },
            items: lines.filter { !$0.hasSuffix(":") }
        )
    }
    if heading == "MORE THAN A WORKBOOK" {
        let sentences = block.replacingOccurrences(of: "\n", with: " ")
            .components(separatedBy: ". ")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { $0.hasSuffix(".") ? $0 : $0 + "." }
        let steps = sentences
            .filter { $0.hasPrefix("First ") || $0.hasPrefix("Then ") }
            .map { sentence -> String in
                var step = sentence
                if step.hasPrefix("First ") { step.removeFirst(6) }
                if step.hasPrefix("Then ") { step.removeFirst(5) }
                step = step.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                return step.prefix(1).uppercased() + step.dropFirst()
            }
        let others = sentences.filter { !$0.hasPrefix("First ") && !$0.hasPrefix("Then ") }
        let closing = others.count > 1 && sentences.last == others.last ? others.last : nil
        let lead = closing == nil ? others : Array(others.dropLast())
        return AboutSection(title: title, paragraphs: lead, steps: steps, closing: closing)
    }
    if heading == "EVERY QUESTION IS FULLY EXPLAINED" {
        return AboutSection(title: title, items: lines)
    }
    return AboutSection(title: title, paragraphs: [block.replacingOccurrences(of: "\n", with: " ")])
}

private func aboutFacts(_ items: [String]) -> [AboutFact] {
    var facts: [AboutFact] = []
    for item in items {
        if let match = item.range(of: #"^(\d+) units$"#, options: .regularExpression) {
            facts.append(AboutFact(value: String(item[match]).replacingOccurrences(of: " units", with: ""), label: "Units"))
        }
        if let match = item.range(of: #"^(\d+) lessons$"#, options: .regularExpression) {
            facts.append(AboutFact(value: String(item[match]).replacingOccurrences(of: " lessons", with: ""), label: "Lessons"))
        }
        if let match = item.range(of: #"At least (\d+)"#, options: .regularExpression) {
            let digits = item[match].replacingOccurrences(of: "At least ", with: "")
            facts.append(AboutFact(value: "\(digits)+", label: "Examples in every lesson"))
        }
        if let match = item.range(of: #"(\d+)-question practice"#, options: .regularExpression) {
            let digits = item[match].replacingOccurrences(of: "-question practice", with: "")
            facts.append(AboutFact(value: digits, label: "Practice questions in every lesson"))
        }
        if let match = item.range(of: #"(\d+)-question mixed quiz"#, options: .regularExpression) {
            let digits = item[match].replacingOccurrences(of: "-question mixed quiz", with: "")
            facts.append(AboutFact(value: digits, label: "Questions on the mixed quiz"))
        }
        if let match = item.range(of: #"(\d+)-question quiz for each unit"#, options: .regularExpression) {
            let digits = item[match].replacingOccurrences(of: "-question quiz for each unit", with: "")
            facts.append(AboutFact(value: digits, label: "Questions on each unit quiz"))
        }
        if let match = item.range(of: #"(\d+) questions every week"#, options: .regularExpression) {
            let digits = item[match].replacingOccurrences(of: " questions every week", with: "")
            facts.append(AboutFact(value: digits, label: "Questions on the weekly test"))
        }
    }
    facts.append(AboutFact(value: "Parent", label: "Monitor overall and unit progress to guide the student"))
    return facts
}

private func aboutTitle(_ heading: String) -> String {
    heading.prefix(1).uppercased() + heading.dropFirst().lowercased()
}

private func aboutUnitId(_ name: String) -> String {
    switch name {
    case "Numbers": return "number-sense"
    case "Fractions and decimals": return "fractions-decimals"
    case "Integers": return "integers"
    case "Ratios, units, and percent": return "ratios-percent"
    case "Exponents and notation": return "exponents"
    case "Algebra": return "algebra"
    case "Geometry": return "geometry"
    case "Data and probability": return "data-probability"
    default: return ""
    }
}
