import Foundation

final class ContentRepository {
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        return decoder
    }()
    private var catalogCache: Catalog?
    private var courseCache: [String: Course] = [:]
    private var lessonCache: [String: Lesson] = [:]

    func loadCatalog() throws -> Catalog {
        if let catalogCache { return catalogCache }
        let catalog = try decoder.decode(Catalog.self, from: Data(readText("catalog.json").utf8))
        catalogCache = catalog
        return catalog
    }

    func loadCourse(_ courseId: String) throws -> Course {
        if let cached = courseCache[courseId] { return cached }
        let catalog = try loadCatalog()
        guard let card = catalog.courses.first(where: { $0.id == courseId }) else {
            throw ContentError.message("Course \(courseId) is not in the catalog.")
        }
        guard let path = card.path else {
            throw ContentError.message("Course \(courseId) is not available yet.")
        }
        let course = try decoder.decode(Course.self, from: Data(readText(path).utf8))
        courseCache[courseId] = course
        return course
    }

    func loadLesson(courseId: String, lessonId: String) throws -> Lesson {
        let key = "\(courseId)/\(lessonId)"
        if let cached = lessonCache[key] { return cached }
        let course = try loadCourse(courseId)
        guard let ref = course.lessons.first(where: { $0.id == lessonId }) else {
            throw ContentError.message("Lesson \(lessonId) was not found.")
        }
        let catalog = try loadCatalog()
        let card = catalog.courses.first { $0.id == courseId }
        let courseDir = card?.path?.split(separator: "/").dropLast().joined(separator: "/") ?? courseId
        let lesson = try decoder.decode(Lesson.self, from: Data(readText("\(courseDir)/\(ref.file)").utf8))
        lessonCache[key] = lesson
        return lesson
    }

    func loadAllLessons(courseId: String) throws -> [Lesson] {
        try loadCourse(courseId).lessons.map { try loadLesson(courseId: courseId, lessonId: $0.id) }
    }

    func loadPracticeItems(courseId: String) throws -> [PracticeItem] {
        try loadAllLessons(courseId: courseId).flatMap { lesson in
            lesson.exercises.map { exercise in
                PracticeItem(
                    courseId: courseId,
                    lessonId: lesson.id,
                    lessonTitle: lesson.title,
                    unitId: lesson.unitId,
                    exercise: exercise
                )
            }
        }
    }

    func clearCache() {
        catalogCache = nil
        courseCache.removeAll()
        lessonCache.removeAll()
    }

    private func readText(_ relativePath: String) throws -> String {
        let downloaded = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("content")
            .appendingPathComponent(relativePath)
        if FileManager.default.fileExists(atPath: downloaded.path) {
            return try String(contentsOf: downloaded, encoding: .utf8)
        }
        let parts = relativePath.split(separator: "/").map(String.init)
        let file = parts.last ?? relativePath
        let name = (file as NSString).deletingPathExtension
        let ext = (file as NSString).pathExtension
        let subdirectory = (["content"] + parts.dropLast()).joined(separator: "/")
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory) {
            return try String(contentsOf: url, encoding: .utf8)
        }
        if let root = Bundle.main.resourceURL?.appendingPathComponent("content").appendingPathComponent(relativePath),
           FileManager.default.fileExists(atPath: root.path) {
            return try String(contentsOf: root, encoding: .utf8)
        }
        throw ContentError.message("Missing content file \(relativePath).")
    }
}

enum ContentError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

final class WeeklyTestStore {
    private let cacheURL: URL = {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("weekly-test.json")
    }()
    private let decoder = JSONDecoder()

    func load() async -> WeeklyTest? {
        let local = newer(bundled(), cached())
        if let downloaded = await download(), local == nil || downloaded.test.revision > (local?.revision ?? 0) {
            try? Data(downloaded.raw.utf8).write(to: cacheURL)
            return downloaded.test
        }
        return local
    }

    func cached() -> WeeklyTest? {
        guard let data = try? Data(contentsOf: cacheURL),
              let test = try? decoder.decode(WeeklyTest.self, from: data) else { return nil }
        guard (try? validate(test)) != nil, test.weekId == currentWeekId() else { return nil }
        return test
    }

    private func bundled() -> WeeklyTest? {
        let weekId = currentWeekId()
        let url = Bundle.main.url(forResource: weekId, withExtension: "json", subdirectory: "content/tests")
            ?? Bundle.main.resourceURL?.appendingPathComponent("content/tests/\(weekId).json")
        guard let url, FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let test = try? decoder.decode(WeeklyTest.self, from: data),
              (try? validate(test)) != nil,
              test.weekId == weekId else { return nil }
        return test
    }

    private func newer(_ first: WeeklyTest?, _ second: WeeklyTest?) -> WeeklyTest? {
        guard let first else { return second }
        guard let second else { return first }
        return second.revision > first.revision ? second : first
    }

    private func download() async -> (test: WeeklyTest, raw: String)? {
        guard let url = URL(string: urlForCurrentWeek()) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "GET"
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return nil }
            let text = String(decoding: data, as: UTF8.self)
            let test = try decoder.decode(WeeklyTest.self, from: data)
            try validate(test)
            guard test.weekId == currentWeekId() else { return nil }
            return (test, text)
        } catch {
            return nil
        }
    }

    private func validate(_ test: WeeklyTest) throws {
        guard !test.weekId.isEmpty else { throw ContentError.message("Weekly test is missing a week id.") }
        guard !test.questions.isEmpty else { throw ContentError.message("Weekly test has no questions.") }
        guard test.revision >= 1 else { throw ContentError.message("Weekly test revision must be at least 1.") }
        if test.week != 0 || test.year != 0 {
            guard (1...53).contains(test.week) else { throw ContentError.message("Weekly test week must be between 1 and 53.") }
            guard (2000...2100).contains(test.year) else { throw ContentError.message("Weekly test year is missing.") }
        }
        for question in test.questions {
            guard question.choices.count == 4 else { throw ContentError.message("Question \(question.id) needs 4 choices.") }
            guard question.choices.contains(where: { $0.id == question.answerId }) else {
                throw ContentError.message("Question \(question.id) has an answer that is not one of the choices.")
            }
            guard !question.unitId.isEmpty else {
                throw ContentError.message("Question \(question.id) is missing a unit.")
            }
        }
    }

    static let baseURL = "https://ccolteu.github.io/summitmath/tests"

    static func currentWeekId() -> String { thisWeekDays().first?.0 ?? todayStamp() }

    static func urlForCurrentWeek() -> String { "\(baseURL)/\(currentWeekId()).json" }

    func currentWeekId() -> String { Self.currentWeekId() }
    func urlForCurrentWeek() -> String { Self.urlForCurrentWeek() }
}

extension WeeklyTest {
    func resolvedWeekYearLabel() -> String? {
        if let label = weekYearLabel() { return label }
        let iso = weekId.range(of: #"^(\d{4})-W(\d{1,2})$"#, options: [.regularExpression, .caseInsensitive])
        let stamp = weekId.range(of: #"^(\d{4})-(\d{1,2})$"#, options: .regularExpression)
        guard iso != nil || stamp != nil else { return nil }
        let parts = weekId.split { $0 == "-" || $0 == "W" || $0 == "w" }.map(String.init)
        guard parts.count >= 2, let year = Int(parts[0]), let week = Int(parts[1]), (1...53).contains(week) else { return nil }
        return "Week \(week), \(year)"
    }
}
