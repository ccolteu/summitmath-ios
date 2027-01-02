import SwiftUI

struct ProgressScreen: View {
    @ObservedObject var model: AppModel
    var onBack: () -> Void
    var onOpenLesson: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScreenBar(title: "Progress", onBack: onBack)
            if let loaded = model.course {
                let weekDays = thisWeekDays()
                let practicedDays = Set(weekDays.map(\.0).filter { practicedOn(model.progress, $0) })
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        MathWorldBanner()
                        SummitCard {
                            Text("This week").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                            Text("\(daysPracticedThisWeek(model.progress)) of 7 days practiced").foregroundColor(Palette.muted).padding(.top, 8)
                            WeekStrip(days: weekDays, practiced: practicedDays).padding(.top, 12)
                        }
                        BadgeShelf(
                            units: loaded.units.map { ($0.id, badgeLabel($0.id, $0.title), unitFinished($0, course: loaded, progress: model.progress)) },
                            nextLine: nextBadgeLine(course: loaded, progress: model.progress)
                        )
                        ForEach(loaded.units) { unit in
                            let look = unitLook(unit.id)
                            WorldBanner(unitId: unit.id, height: 112)
                                .padding(.top, 8)
                            Text(worldTitle(unit.id))
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(look.color)
                                .padding(.top, 10)
                            ForEach(loaded.lessons.filter { $0.unitId == unit.id }) { lessonRef in
                                let lessonProgress = model.progress.lessons[lessonRef.id]
                                SummitCard(onClick: { onOpenLesson(lessonRef.id) }) {
                                    Text("\(lessonRef.number). \(lessonRef.title)").font(.system(size: 16, weight: .semibold)).foregroundColor(Palette.ink)
                                    ProgressBar(value: lessonCompletion(lessonProgress), color: look.color).padding(.top, 8)
                                    Text(lessonMarks(lessonProgress)).foregroundColor(Palette.muted).padding(.top, 6)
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

struct ParentScreen: View {
    @ObservedObject var model: AppModel
    var onBack: () -> Void
    @State private var lessons: [Lesson] = []

    var body: some View {
        VStack(spacing: 0) {
            ScreenBar(title: "Parent check-in", onBack: onBack)
            if let loaded = model.course {
                parentBody(loaded)
            }
        }
        .background(Palette.cream)
        .task {
            lessons = (try? model.allLessons()) ?? []
        }
    }

    private func parentBody(_ loaded: Course) -> some View {
        let lessonsDone = loaded.lessons.filter { lessonCompletion(model.progress.lessons[$0.id]) >= 1 }.count
        let lessonCompletionPercent = loaded.lessons.isEmpty ? 0.0 : loaded.lessons.map { lessonCompletion(model.progress.lessons[$0.id]) }.reduce(0, +) / Double(loaded.lessons.count)
        let recentPercent = recentCorrectPercent(model.progress)
        let lastTest = model.progress.tests.first
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SummitCard {
                    Text("Lessons").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                    TwoStats(leftLabel: "Lessons done", leftValue: "\(lessonsDone) / \(loaded.lessons.count)", rightLabel: "Lessons left", rightValue: "\(loaded.lessons.count - lessonsDone)")
                        .padding(.top, 10)
                    Text("\(Int((lessonCompletionPercent * 100).rounded()))% complete").padding(.top, 12)
                    ProgressBar(value: lessonCompletionPercent).padding(.top, 8)
                }
                SummitCard {
                    Text("Last 100 Practice/Quiz/Test questions").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                    if let recentPercent {
                        Text("\(Int((recentPercent * 100).rounded()))% correct").padding(.top, 10)
                        ProgressBar(value: recentPercent).padding(.top, 8)
                    } else {
                        Text("No answers yet.").foregroundColor(Palette.muted).padding(.top, 10)
                    }
                }
                SummitCard {
                    Text("Proficiency").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                    ForEach(loaded.units) { unit in
                        let look = unitLook(unit.id)
                        let value = unitProficiency(
                            model.progress,
                            unit.id,
                            lessonUnits: Dictionary(uniqueKeysWithValues: loaded.lessons.map { ($0.id, $0.unitId) })
                        )
                        HStack {
                            Text(badgeLabel(unit.id, unit.title))
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(look.color)
                            Spacer()
                            Text("\(Int((value * 100).rounded()))%")
                                .foregroundColor(Palette.muted)
                        }
                        .padding(.top, 12)
                        ProgressBar(value: value, color: look.color).padding(.top, 6)
                    }
                    Text("Each bar is a grade for that unit: the percent correct on the last 20 questions from that unit. A right answer raises the grade, and a wrong answer lowers it.")
                        .foregroundColor(Palette.muted)
                        .padding(.top, 12)
                }
                SummitCard {
                    Text("Last timed test").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                    if let lastTest {
                        Text("\(lastTest.score) / \(lastTest.total)").font(.system(size: 16, weight: .semibold)).padding(.top, 8)
                        Text(formatDate(lastTest.date)).foregroundColor(Palette.muted)
                    } else {
                        Text("No timed test yet.").foregroundColor(Palette.muted).padding(.top, 8)
                    }
                }
                let weakest = weakestLessons(lessons, model.progress)
                if !weakest.isEmpty {
                    SummitCard {
                        Text("Where practice is still low").font(.system(size: 20, weight: .semibold)).foregroundColor(Palette.ink)
                        ForEach(Array(weakest.enumerated()), id: \.offset) { _, item in
                            Text("\(item.0) · best \(item.1)/\(item.2)").foregroundColor(Palette.muted).padding(.top, 4)
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

struct ProfileScreen: View {
    @ObservedObject var model: AppModel
    var firstRun: Bool
    var onDone: () -> Void
    var onOpenLesson: ((String) -> Void)? = nil
    @State private var name = ""
    @State private var avatarId = "star"
    @State private var tab = 0

    var body: some View {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let selectedUnlocked = avatarUnlocked(avatarId, course: model.course, progress: model.progress)
        let showTabs = !firstRun && onOpenLesson != nil
        VStack(spacing: 0) {
            ScreenBar(title: firstRun ? "Welcome" : "Profile", onBack: firstRun ? nil : onDone)
            if showTabs {
                HStack(spacing: 0) {
                    profileTabButton("Name", 0)
                    profileTabButton("Skill tree", 1)
                }
                .background(Palette.cream)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !showTabs || tab == 0 {
                        Text(firstRun ? "What should we call you?" : "Change your name")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Palette.ink)
                        TextField("", text: $name)
                            .onChange(of: name) { name = String($0.prefix(20)) }
                            .padding(12)
                            .background(Palette.card)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.line, lineWidth: 1))
                        Text("Pick an avatar")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Palette.ink)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                            ForEach(studentAvatars) { option in
                                let unlocked = avatarUnlocked(option.id, course: model.course, progress: model.progress)
                                Button {
                                    if unlocked { avatarId = option.id }
                                } label: {
                                    StudentAvatar(avatarId: option.id, size: 64, selected: avatarId == option.id, locked: !unlocked)
                                }
                                .buttonStyle(.plain)
                                .disabled(!unlocked)
                            }
                        }
                        ForEach(studentAvatars.filter { !avatarUnlocked($0.id, course: model.course, progress: model.progress) }) { option in
                            HStack(spacing: 10) {
                                StudentAvatar(avatarId: option.id, size: 52, locked: true, showLockBadge: false)
                                Text(avatarUnlockHint(option.id) ?? "").foregroundColor(Palette.muted)
                            }
                        }
                        SummitButton(text: "Save", enabled: !cleaned.isEmpty && selectedUnlocked) {
                            model.saveProfile(name: cleaned, avatarId: avatarId)
                            onDone()
                        }
                        .padding(.top, 8)
                        if firstRun {
                            Button("Skip") {
                                model.skipProfile()
                                onDone()
                            }
                            .frame(maxWidth: .infinity)
                            .foregroundColor(Palette.navy)
                        }
                    } else if let loaded = model.course, let onOpenLesson {
                        SkillPath(
                            worlds: loaded.units.map { unit in
                                SkillWorld(
                                    unitId: unit.id,
                                    title: worldTitle(unit.id),
                                    lessons: loaded.lessons.filter { $0.unitId == unit.id }.map { lesson in
                                        SkillLesson(
                                            id: lesson.id,
                                            number: lesson.number,
                                            done: lessonCompletion(model.progress.lessons[lesson.id]) >= 1
                                        )
                                    }
                                )
                            },
                            onOpenLesson: onOpenLesson
                        )
                    }
                }
                .padding(20)
            }
        }
        .background(Palette.cream)
        .onAppear {
            name = model.progress.studentName
            avatarId = model.progress.avatarId.isEmpty ? "star" : model.progress.avatarId
        }
    }

    private func profileTabButton(_ title: String, _ index: Int) -> some View {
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

private func badgeLabel(_ unitId: String, _ title: String) -> String {
    switch unitId {
    case "fractions-decimals": return "Fractions"
    case "ratios-percent": return "Ratios"
    case "exponents": return "Exponents"
    case "data-probability": return "Data"
    default: return title
    }
}

private func lessonMarks(_ progress: LessonProgress?) -> String {
    var text = progress?.theoryRead == true ? "Learn ✓  " : "Learn  "
    text += progress?.examplesViewed == true ? "Examples ✓  " : "Examples  "
    if let progress, progress.practiceTotal > 0 {
        text += "Practice \(progress.practiceBest)/\(progress.practiceTotal)"
        if progress.practiceBest >= progress.practiceTotal { text += " ✓" }
    } else {
        text += "Practice"
    }
    return text
}

private func weakestLessons(_ lessons: [Lesson], _ progress: CourseProgress) -> [(String, Int, Int)] {
    lessons.compactMap { lesson -> (String, Int, Int)? in
        guard let lessonProgress = progress.lessons[lesson.id], lessonProgress.practiceTotal > 0 else { return nil }
        if practiceReady(lessonProgress) { return nil }
        return (lesson.title, lessonProgress.practiceBest, lessonProgress.practiceTotal)
    }
    .sorted { Double($0.1) / Double(max($0.2, 1)) < Double($1.1) / Double(max($1.2, 1)) }
    .prefix(4)
    .map { $0 }
}
