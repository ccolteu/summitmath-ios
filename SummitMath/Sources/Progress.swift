import Foundation

let dailyGoal = 8
let unitAnswerWindow = 20

struct LessonProgress: Codable {
    var theoryRead: Bool = false
    var examplesViewed: Bool = false
    var practiceBest: Int = 0
    var practiceLast: Int = 0
    var practiceTotal: Int = 0
    var practiceAttempts: Int = 0
    var lastVisited: Int64 = 0
    var masteredIds: [String] = []
}

struct TestAttempt: Codable, Identifiable {
    var date: Int64
    var score: Int
    var total: Int
    var seconds: Int
    var id: Int64 { date }
}

struct MissedQuestion: Codable, Equatable {
    var lessonId: String
    var exerciseId: String
}

struct SetScore: Codable {
    var score: Int
    var total: Int
}

struct DayScore: Codable {
    var answered: Int = 0
    var correct: Int = 0
}

struct CourseProgress: Codable {
    var lessons: [String: LessonProgress] = [:]
    var tests: [TestAttempt] = []
    var lastLessonId: String? = nil
    var dailyDate: String? = nil
    var dailyCount: Int = 0
    var dailyCorrect: Int = 0
    var streakDays: Int = 0
    var lastActiveDate: String? = nil
    var missed: [MissedQuestion] = []
    var practiceDays: [String] = []
    var totalAnswered: Int = 0
    var totalCorrect: Int = 0
    var freezeWeek: String? = nil
    var parentPin: String? = nil
    var recoveredByLesson: [String: Int] = [:]
    var studentName: String = ""
    var avatarId: String = "star"
    var profileComplete: Bool = false
    var lastSets: [String: SetScore] = [:]
    var dailyHistory: [String: DayScore]? = nil
    var unitAnswers: [String: [Bool]]? = nil
}

final class ProgressStore {
    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    func courseProgress(_ courseId: String) -> CourseProgress {
        guard let data = defaults.data(forKey: key(courseId)),
              let progress = try? decoder.decode(CourseProgress.self, from: data) else {
            return CourseProgress()
        }
        return progress
    }

    func markVisit(courseId: String, lessonId: String) {
        updateLesson(courseId, lessonId) { $0.lastVisited = nowMs() }
    }

    func markTheoryRead(courseId: String, lessonId: String) {
        updateLesson(courseId, lessonId) {
            $0.theoryRead = true
            $0.lastVisited = nowMs()
        }
    }

    func markExamplesViewed(courseId: String, lessonId: String) {
        updateLesson(courseId, lessonId) {
            $0.examplesViewed = true
            $0.lastVisited = nowMs()
        }
    }

    func recordAnswer(courseId: String, lessonId: String, exerciseId: String, correct: Bool, unitId: String? = nil) {
        let today = todayStamp()
        let yesterday = yesterdayStamp()
        let twoDaysAgo = dayStamp(-2)
        let week = weekStamp()
        updateCourse(courseId) { current in
            var next = current
            let sameDay = current.dailyDate == today
            let priorDaily = sameDay ? current.dailyCount : 0
            next.dailyCount = priorDaily + 1
            next.dailyCorrect = (sameDay ? current.dailyCorrect : 0) + (correct ? 1 : 0)
            let priorAnswered = current.totalAnswered == 0 ? priorDaily : current.totalAnswered
            let usedFreeze = current.lastActiveDate == twoDaysAgo && current.freezeWeek != week
            switch current.lastActiveDate {
            case today:
                next.streakDays = max(current.streakDays, 1)
            case yesterday:
                next.streakDays = current.streakDays + 1
            case twoDaysAgo:
                next.streakDays = usedFreeze ? max(current.streakDays, 1) : 1
            default:
                next.streakDays = 1
            }
            let wasMissed = current.missed.contains { $0.lessonId == lessonId && $0.exerciseId == exerciseId }
            var missed = current.missed.filter { !($0.lessonId == lessonId && $0.exerciseId == exerciseId) }
            if !correct {
                missed.append(MissedQuestion(lessonId: lessonId, exerciseId: exerciseId))
                if missed.count > 20 { missed = Array(missed.suffix(20)) }
            }
            if correct && wasMissed {
                next.recoveredByLesson[lessonId] = (current.recoveredByLesson[lessonId] ?? 0) + 1
            }
            var days = current.practiceDays
            if !days.contains(today) { days.append(today) }
            if days.count > 60 { days = Array(days.suffix(60)) }
            var history = current.dailyHistory ?? [:]
            if let previous = current.dailyDate, previous != today, history[previous] == nil, current.dailyCount > 0 {
                history[previous] = DayScore(answered: current.dailyCount, correct: current.dailyCorrect)
            }
            let todayScore = history[today] ?? (sameDay ? DayScore(answered: current.dailyCount, correct: current.dailyCorrect) : DayScore())
            history[today] = DayScore(
                answered: todayScore.answered + 1,
                correct: todayScore.correct + (correct ? 1 : 0)
            )
            if history.count > 60 {
                let keep = history.keys.sorted().suffix(60)
                history = history.filter { keep.contains($0.key) }
            }
            next.dailyDate = today
            next.lastActiveDate = today
            next.missed = missed
            next.practiceDays = days
            next.totalAnswered = priorAnswered + 1
            next.totalCorrect = current.totalCorrect + (correct ? 1 : 0)
            next.dailyHistory = history
            if let unitId, !unitId.isEmpty {
                var answers = current.unitAnswers ?? [:]
                var unit = answers[unitId] ?? []
                unit.append(correct)
                if unit.count > unitAnswerWindow { unit = Array(unit.suffix(unitAnswerWindow)) }
                answers[unitId] = unit
                next.unitAnswers = answers
            }
            if usedFreeze { next.freezeWeek = week }
            return next
        }
        updateLesson(courseId, lessonId) { lesson in
            if correct && !lesson.masteredIds.contains(exerciseId) {
                lesson.masteredIds.append(exerciseId)
            }
            lesson.lastVisited = nowMs()
        }
    }

    func recordPractice(courseId: String, lessonId: String, score: Int, total: Int) {
        updateLesson(courseId, lessonId) {
            $0.practiceBest = max($0.practiceBest, score)
            $0.practiceLast = score
            $0.practiceTotal = total
            $0.practiceAttempts += 1
            $0.lastVisited = nowMs()
        }
    }

    func recordSet(courseId: String, setId: String, score: Int, total: Int) {
        updateCourse(courseId) { current in
            var next = current
            next.lastSets[setId] = SetScore(score: score, total: total)
            return next
        }
    }

    func recordTest(courseId: String, score: Int, total: Int, seconds: Int) {
        updateCourse(courseId) { current in
            var next = current
            next.tests = [TestAttempt(date: nowMs(), score: score, total: total, seconds: seconds)] + Array(current.tests.prefix(11))
            return next
        }
    }

    func setParentPin(courseId: String, pin: String) {
        updateCourse(courseId) { current in
            var next = current
            next.parentPin = pin
            return next
        }
    }

    func saveProfile(courseId: String, name: String, avatarId: String) {
        updateCourse(courseId) { current in
            var next = current
            next.studentName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(20))
            next.avatarId = avatarId
            next.profileComplete = true
            return next
        }
    }

    func skipProfile(courseId: String) {
        updateCourse(courseId) { current in
            var next = current
            next.profileComplete = true
            return next
        }
    }

    func seedUnitAnswers(courseId: String, lessonUnits: [String: String]) {
        updateCourse(courseId) { current in
            if (current.unitAnswers ?? [:]).values.contains(where: { !$0.isEmpty }) {
                return current
            }
            var next = current
            next.unitAnswers = reconstructedUnitAnswers(current, lessonUnits)
            return next
        }
    }

    private func updateLesson(_ courseId: String, _ lessonId: String, transform: (inout LessonProgress) -> Void) {
        updateCourse(courseId) { current in
            var next = current
            var lesson = next.lessons[lessonId] ?? LessonProgress()
            transform(&lesson)
            next.lastLessonId = lessonId
            next.lessons[lessonId] = lesson
            return next
        }
    }

    private func updateCourse(_ courseId: String, transform: (CourseProgress) -> CourseProgress) {
        let next = transform(courseProgress(courseId))
        if let data = try? encoder.encode(next) {
            defaults.set(data, forKey: key(courseId))
        }
    }

    private func key(_ courseId: String) -> String { "course_\(courseId)" }
}

func nowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

func todayStamp() -> String { dayStamp(0) }
func yesterdayStamp() -> String { dayStamp(-1) }

func dayStamp(_ offsetDays: Int) -> String {
    let date = Calendar.current.date(byAdding: .day, value: offsetDays, to: Date()) ?? Date()
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: date)
}

func weekStamp() -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 1
    calendar.minimumDaysInFirstWeek = 1
    let year = calendar.component(.year, from: Date())
    let week = calendar.component(.weekOfYear, from: Date())
    return "\(year)-\(week)"
}

func thisWeekDays() -> [(String, String)] {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 1
    let today = Date()
    let weekday = calendar.component(.weekday, from: today)
    let daysFromSunday = (weekday - 1 + 7) % 7
    let sunday = calendar.date(byAdding: .day, value: -daysFromSunday, to: today) ?? today
    let stamp = DateFormatter()
    stamp.locale = Locale(identifier: "en_US_POSIX")
    stamp.dateFormat = "yyyy-MM-dd"
    let label = DateFormatter()
    label.locale = Locale(identifier: "en_US")
    label.dateFormat = "EEEEE"
    return (0..<7).compactMap { offset in
        guard let day = calendar.date(byAdding: .day, value: offset, to: sunday) else { return nil }
        return (stamp.string(from: day), label.string(from: day))
    }
}

func sundayOnOrBefore(_ day: Date) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 1
    let weekday = calendar.component(.weekday, from: day)
    let daysFromSunday = (weekday - 1 + 7) % 7
    return calendar.date(byAdding: .day, value: -daysFromSunday, to: calendar.startOfDay(for: day)) ?? day
}

func currentDisplayWeekYear(today: Date = Date()) -> (Int, Int) {
    let start = sundayOnOrBefore(today)
    let calendar = Calendar(identifier: .gregorian)
    let saturday = calendar.date(byAdding: .day, value: 6, to: start) ?? start
    let year = calendar.component(.year, from: saturday)
    var jan1 = DateComponents()
    jan1.year = year
    jan1.month = 1
    jan1.day = 1
    let week1Start = sundayOnOrBefore(calendar.date(from: jan1) ?? start)
    let week = (calendar.dateComponents([.day], from: week1Start, to: start).day ?? 0) / 7 + 1
    return (week, year)
}

func weeklyTestCountdownLine(today: Date = Date()) -> String {
    let weekday = Calendar.current.component(.weekday, from: today)
    switch weekday {
    case 1:
        return "New test this week · 6 days left · Next test Sunday"
    case 7:
        return "Last day for this test · New test tomorrow"
    default:
        let daysLeft = 7 - weekday
        let unit = daysLeft == 1 ? "day" : "days"
        return "\(daysLeft) \(unit) left · Next test Sunday"
    }
}

func dailyCountToday(_ progress: CourseProgress) -> Int {
    progress.dailyDate == todayStamp() ? progress.dailyCount : 0
}

func dailyCorrectToday(_ progress: CourseProgress) -> Int {
    progress.dailyDate == todayStamp() ? progress.dailyCorrect : 0
}

func unitProficiency(_ progress: CourseProgress, _ unitId: String, lessonUnits: [String: String] = [:]) -> Double {
    let stored = progress.unitAnswers?[unitId] ?? []
    let answers = stored.isEmpty ? (reconstructedUnitAnswers(progress, lessonUnits)[unitId] ?? []) : stored
    guard !answers.isEmpty else { return 0 }
    return Double(answers.filter { $0 }.count) / Double(answers.count)
}

func reconstructedUnitAnswers(_ progress: CourseProgress, _ lessonUnits: [String: String]) -> [String: [Bool]] {
    guard !lessonUnits.isEmpty else { return [:] }
    var byUnit: [String: [Bool]] = [:]
    let lessonsByRecent = lessonUnits.keys.sorted {
        (progress.lessons[$0]?.lastVisited ?? 0) > (progress.lessons[$1]?.lastVisited ?? 0)
    }
    for lessonId in lessonsByRecent {
        guard let unitId = lessonUnits[lessonId] else { continue }
        var answers = byUnit[unitId] ?? []
        if answers.count >= unitAnswerWindow { continue }
        let lessonProgress = progress.lessons[lessonId] ?? LessonProgress()
        let mastered = Set(lessonProgress.masteredIds.map { normalizeExerciseId(lessonId, $0) })
        let missed = progress.missed
            .filter { $0.lessonId == lessonId }
            .map { normalizeExerciseId(lessonId, $0.exerciseId) }
            .filter { !mastered.contains($0) }
        var seenMissed = Set<String>()
        for exerciseId in missed where seenMissed.insert(exerciseId).inserted {
            answers.append(false)
        }
        for _ in mastered {
            answers.append(true)
        }
        byUnit[unitId] = answers
    }
    return byUnit.mapValues { Array($0.prefix(unitAnswerWindow)) }.filter { !$0.value.isEmpty }
}

private func normalizeExerciseId(_ lessonId: String, _ exerciseId: String) -> String {
    let prefix = "\(lessonId)-"
    return exerciseId.hasPrefix(prefix) ? String(exerciseId.dropFirst(prefix.count)) : exerciseId
}

func dailyScoreOn(_ progress: CourseProgress, _ date: String) -> DayScore? {
    if let score = progress.dailyHistory?[date] { return score }
    if progress.dailyDate == date && progress.dailyCount > 0 {
        return DayScore(answered: progress.dailyCount, correct: progress.dailyCorrect)
    }
    return nil
}

func recentCorrectPercents(_ progress: CourseProgress, days: Int = 14) -> [(String, Double?)] {
    let stamp = DateFormatter()
    stamp.locale = Locale(identifier: "en_US_POSIX")
    stamp.dateFormat = "yyyy-MM-dd"
    let label = DateFormatter()
    label.locale = Locale(identifier: "en_US_POSIX")
    label.dateFormat = "M/d"
    let points = (0..<days).reversed().map { offset in
        let date = dayStamp(-offset)
        let score = dailyScoreOn(progress, date)
        let percent: Double? = {
            guard let score, score.answered > 0 else { return nil }
            return Double(score.correct) / Double(score.answered)
        }()
        let shown = stamp.date(from: date).map { label.string(from: $0) } ?? date
        return (shown, percent)
    }
    guard let first = points.firstIndex(where: { $0.1 != nil }) else { return points }
    return Array(points[first...])
}

func practicedOn(_ progress: CourseProgress, _ date: String) -> Bool {
    progress.practiceDays.contains(date) ||
        progress.lastActiveDate == date ||
        (progress.dailyDate == date && progress.dailyCount > 0)
}

func daysPracticedThisWeek(_ progress: CourseProgress) -> Int {
    thisWeekDays().filter { practicedOn(progress, $0.0) }.count
}

func freezeUsedThisWeek(_ progress: CourseProgress) -> Bool {
    progress.freezeWeek == weekStamp()
}

func lessonStarted(_ progress: LessonProgress?) -> Bool {
    guard let progress else { return false }
    return progress.theoryRead ||
        progress.examplesViewed ||
        progress.practiceAttempts > 0 ||
        !progress.masteredIds.isEmpty ||
        progress.lastVisited > 0
}

func lessonCompletion(_ progress: LessonProgress?) -> Double {
    guard let progress else { return 0 }
    var done = 0.0
    if progress.theoryRead { done += 1 }
    if progress.examplesViewed { done += 1 }
    if progress.practiceTotal > 0 && Double(progress.practiceBest) / Double(progress.practiceTotal) >= 0.7 {
        done += 1
    }
    return done / 3.0
}

func practiceReady(_ progress: LessonProgress?) -> Bool {
    guard let progress, progress.practiceTotal > 0 else { return false }
    return progress.practiceBest >= 9 || Double(progress.practiceBest) / Double(progress.practiceTotal) >= 0.75
}

func previousPracticeScore(_ progress: LessonProgress?) -> SetScore? {
    guard let progress, progress.practiceAttempts > 0, progress.practiceTotal > 0 else { return nil }
    let score = (progress.practiceLast > 0 || progress.practiceBest == 0) ? progress.practiceLast : progress.practiceBest
    return SetScore(score: score, total: progress.practiceTotal)
}

func unitFinished(_ unit: CourseUnit, course: Course, progress: CourseProgress) -> Bool {
    let lessons = course.lessons.filter { $0.unitId == unit.id }
    return !lessons.isEmpty && lessons.allSatisfy { lessonCompletion(progress.lessons[$0.id]) >= 1 }
}

func finishedUnitCount(course: Course, progress: CourseProgress) -> Int {
    course.units.filter { unitFinished($0, course: course, progress: progress) }.count
}

func lessonsLeftInUnit(_ unit: CourseUnit, course: Course, progress: CourseProgress) -> Int {
    course.lessons.filter { $0.unitId == unit.id && lessonCompletion(progress.lessons[$0.id]) < 1 }.count
}

func nextBadgeLine(course: Course, progress: CourseProgress) -> String {
    guard let next = course.units.first(where: { !unitFinished($0, course: course, progress: progress) }) else {
        return "Every unit badge is earned."
    }
    let left = lessonsLeftInUnit(next, course: course, progress: progress)
    return left == 1 ? "1 lesson left in \(next.title)" : "\(left) lessons left in \(next.title)"
}

func avatarUnlocked(_ avatarId: String, course: Course?, progress: CourseProgress) -> Bool {
    let units = course.map { finishedUnitCount(course: $0, progress: progress) } ?? 0
    switch avatarId {
    case "trophy": return units >= 1
    case "flame": return progress.streakDays >= 3
    case "spark": return units >= 3
    case "medal": return !progress.tests.isEmpty
    default: return true
    }
}

func avatarUnlockHint(_ avatarId: String) -> String? {
    switch avatarId {
    case "trophy": return "Finish 1 unit"
    case "flame": return "Keep a 3-day streak"
    case "spark": return "Finish 3 units"
    case "medal": return "Finish a timed test"
    default: return nil
    }
}
