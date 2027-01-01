import Foundation
import Combine

@MainActor
final class AppModel: ObservableObject {
    private let repository = ContentRepository()
    private let weeklyTestStore = WeeklyTestStore()
    private let progressStore = ProgressStore()

    @Published var weeklyTest: WeeklyTest?
    @Published var catalog: Catalog?
    @Published var course: Course?
    @Published var error: String?
    @Published var loading = true
    @Published var progress = CourseProgress()
    @Published var progressLoaded = false

    init() {
        weeklyTest = weeklyTestStore.cached()
        progress = progressStore.courseProgress("math")
        progressLoaded = true
        refresh()
        Task { await refreshWeeklyTest() }
    }

    func refresh() {
        loading = true
        error = nil
        do {
            repository.clearCache()
            let loadedCatalog = try repository.loadCatalog()
            catalog = loadedCatalog
            let loadedCourse = try repository.loadCourse(loadedCatalog.defaultCourseId)
            course = loadedCourse
            progressStore.seedUnitAnswers(
                courseId: loadedCourse.id,
                lessonUnits: Dictionary(uniqueKeysWithValues: loadedCourse.lessons.map { ($0.id, $0.unitId) })
            )
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
        reloadProgress()
    }

    func lesson(_ lessonId: String) throws -> Lesson {
        try repository.loadLesson(courseId: courseId(), lessonId: lessonId)
    }

    func allLessons() throws -> [Lesson] {
        try repository.loadAllLessons(courseId: courseId())
    }

    func practiceItems() throws -> [PracticeItem] {
        try repository.loadPracticeItems(courseId: courseId())
    }

    @discardableResult
    func refreshWeeklyTest() async -> WeeklyTest? {
        let loaded = await weeklyTestStore.load()
        weeklyTest = loaded
        return loaded
    }

    func timedTestItems() async -> [PracticeItem] {
        if let weekly = await refreshWeeklyTest() {
            let lessons = Dictionary(uniqueKeysWithValues: ((try? allLessons()) ?? []).map { ($0.id, $0) })
            return weekly.practiceItems(courseId: courseId()).map { item in
                let lesson = lessons[item.lessonId]
                let match = lesson?.exercises.first {
                    item.exercise.id == $0.id || item.exercise.id == "\(item.lessonId)-\($0.id)"
                }
                var exercise = item.exercise
                if exercise.grades.isEmpty {
                    exercise.grades = !(match?.grades.isEmpty ?? true) ? (match?.grades ?? []) : (lesson?.grades ?? [])
                }
                return PracticeItem(
                    courseId: item.courseId,
                    lessonId: item.lessonId,
                    lessonTitle: item.lessonTitle,
                    unitId: item.unitId.isEmpty ? (lesson?.unitId ?? "") : item.unitId,
                    exercise: exercise
                )
            }
        }
        let questionCount = course?.testInfo?.questions ?? 34
        return Array(((try? practiceItems()) ?? []).shuffled().prefix(questionCount))
    }

    func markVisit(_ lessonId: String) {
        progressStore.markVisit(courseId: courseId(), lessonId: lessonId)
        reloadProgress()
    }

    func markTheoryRead(_ lessonId: String) {
        progressStore.markTheoryRead(courseId: courseId(), lessonId: lessonId)
        reloadProgress()
    }

    func markExamplesViewed(_ lessonId: String) {
        progressStore.markExamplesViewed(courseId: courseId(), lessonId: lessonId)
        reloadProgress()
    }

    func recordAnswer(lessonId: String, exerciseId: String, correct: Bool, unitId: String? = nil) {
        let resolvedUnitId = [unitId, course?.lessons.first { $0.id == lessonId }?.unitId]
            .compactMap { $0 }
            .first { !$0.isEmpty }
        progressStore.recordAnswer(courseId: courseId(), lessonId: lessonId, exerciseId: exerciseId, correct: correct, unitId: resolvedUnitId)
        reloadProgress()
    }

    func recordPractice(lessonId: String, score: Int, total: Int) {
        progressStore.recordPractice(courseId: courseId(), lessonId: lessonId, score: score, total: total)
        reloadProgress()
    }

    func recordSet(setId: String, score: Int, total: Int) {
        progressStore.recordSet(courseId: courseId(), setId: setId, score: score, total: total)
        reloadProgress()
    }

    func warmupItems() throws -> [PracticeItem] {
        let all = try practiceItems()
        let missed = progress.missed
        let fromMisses = missed.compactMap { miss in
            all.first { $0.lessonId == miss.lessonId && $0.exercise.id == miss.exerciseId }
        }
        var seen = Set<String>()
        let uniqueMisses = fromMisses.filter { seen.insert("\($0.lessonId)-\($0.exercise.id)").inserted }
        if !uniqueMisses.isEmpty {
            return Array(uniqueMisses.sorted { difficultyRank($0.exercise.difficulty) < difficultyRank($1.exercise.difficulty) }.prefix(5))
        }
        let lessonId = progress.lastLessonId ?? course?.lessons.first?.id
        let fromLesson = all.filter { lessonId == nil || $0.lessonId == lessonId }
        let picked = Array(fromLesson.shuffled().prefix(5)).sorted { difficultyRank($0.exercise.difficulty) < difficultyRank($1.exercise.difficulty) }
        if !picked.isEmpty { return picked }
        return Array(all.shuffled().prefix(5)).sorted { difficultyRank($0.exercise.difficulty) < difficultyRank($1.exercise.difficulty) }
    }

    func recordTest(score: Int, total: Int, seconds: Int) {
        progressStore.recordTest(courseId: courseId(), score: score, total: total, seconds: seconds)
        reloadProgress()
    }

    func setParentPin(_ pin: String) {
        progressStore.setParentPin(courseId: courseId(), pin: pin)
        reloadProgress()
    }

    func saveProfile(name: String, avatarId: String) {
        progressStore.saveProfile(courseId: courseId(), name: name, avatarId: avatarId)
        reloadProgress()
    }

    func skipProfile() {
        progressStore.skipProfile(courseId: courseId())
        reloadProgress()
    }

    private func reloadProgress() {
        progress = progressStore.courseProgress(courseId())
    }

    private func courseId() -> String { course?.id ?? "math" }
}
