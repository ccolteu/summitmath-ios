import Foundation

struct Catalog: Codable {
    var schemaVersion: Int
    var appName: String
    var defaultCourseId: String
    var courses: [CourseCard]
}

struct CourseCard: Codable {
    var id: String
    var title: String
    var subtitle: String?
    var status: String
    var path: String?
}

struct Course: Codable {
    var schemaVersion: Int
    var id: String
    var subject: String
    var title: String
    var description: String
    var source: String?
    var testInfo: TestInfo?
    var units: [CourseUnit]
    var lessons: [LessonRef]
}

struct TestInfo: Codable {
    var questions: Int
    var minutes: Int
    var choices: Int
    var scoredQuestions: Int?
}

struct CourseUnit: Codable, Identifiable {
    var id: String
    var title: String
    var description: String
    var lessonIds: [String]
}

struct LessonRef: Codable, Identifiable {
    var id: String
    var number: Int
    var title: String
    var unitId: String
    var grades: [Int]
    var file: String

    enum CodingKeys: String, CodingKey {
        case id, number, title, unitId, grades, file
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        number = try c.decode(Int.self, forKey: .number)
        title = try c.decode(String.self, forKey: .title)
        unitId = try c.decode(String.self, forKey: .unitId)
        grades = try c.decodeIfPresent([Int].self, forKey: .grades) ?? []
        file = try c.decode(String.self, forKey: .file)
    }
}

struct Lesson: Codable, Identifiable {
    var id: String
    var number: Int
    var title: String
    var unitId: String
    var grades: [Int]
    var summary: String
    var estimatedMinutes: Int
    var objectives: [String]
    var theory: [TheoryBlock]
    var examples: [WorkedExample]
    var exercises: [Exercise]

    enum CodingKeys: String, CodingKey {
        case id, number, title, unitId, grades, summary, estimatedMinutes, objectives, theory, examples, exercises
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        number = try c.decode(Int.self, forKey: .number)
        title = try c.decode(String.self, forKey: .title)
        unitId = try c.decode(String.self, forKey: .unitId)
        grades = try c.decodeIfPresent([Int].self, forKey: .grades) ?? []
        summary = try c.decode(String.self, forKey: .summary)
        estimatedMinutes = try c.decode(Int.self, forKey: .estimatedMinutes)
        objectives = try c.decodeIfPresent([String].self, forKey: .objectives) ?? []
        theory = try c.decodeIfPresent([TheoryBlock].self, forKey: .theory) ?? []
        examples = try c.decodeIfPresent([WorkedExample].self, forKey: .examples) ?? []
        exercises = try c.decodeIfPresent([Exercise].self, forKey: .exercises) ?? []
    }
}

struct TheoryBlock: Codable {
    var kind: String
    var title: String?
    var body: String
    var figure: Figure?
}

struct WorkedExample: Codable, Identifiable {
    var id: String
    var title: String
    var prompt: String
    var steps: [String]
    var answer: String
    var figure: Figure?
}

struct Exercise: Codable, Identifiable {
    var id: String
    var type: String
    var difficulty: String
    var grades: [Int]
    var prompt: String
    var choices: [Choice]
    var answerId: String
    var explanation: String
    var figure: Figure?

    enum CodingKeys: String, CodingKey {
        case id, type, difficulty, grades, prompt, choices, answerId, explanation, figure
    }

    init(
        id: String,
        type: String,
        difficulty: String,
        grades: [Int] = [],
        prompt: String,
        choices: [Choice],
        answerId: String,
        explanation: String,
        figure: Figure? = nil
    ) {
        self.id = id
        self.type = type
        self.difficulty = difficulty
        self.grades = grades
        self.prompt = prompt
        self.choices = choices
        self.answerId = answerId
        self.explanation = explanation
        self.figure = figure
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        type = try c.decode(String.self, forKey: .type)
        difficulty = try c.decode(String.self, forKey: .difficulty)
        grades = try c.decodeIfPresent([Int].self, forKey: .grades) ?? []
        prompt = try c.decode(String.self, forKey: .prompt)
        choices = try c.decode([Choice].self, forKey: .choices)
        answerId = try c.decode(String.self, forKey: .answerId)
        explanation = try c.decode(String.self, forKey: .explanation)
        figure = try c.decodeIfPresent(Figure.self, forKey: .figure)
    }
}

struct Choice: Codable, Identifiable {
    var id: String
    var text: String
}

struct PracticeItem: Identifiable {
    var courseId: String
    var lessonId: String
    var lessonTitle: String
    var unitId: String
    var exercise: Exercise
    var id: String { "\(lessonId)-\(exercise.id)" }
}

struct WeeklyTest: Codable {
    var weekId: String
    var week: Int
    var year: Int
    var minutes: Int
    var revision: Int
    var questions: [WeeklyQuestion]

    enum CodingKeys: String, CodingKey {
        case weekId, week, year, minutes, revision, questions
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekId = try c.decode(String.self, forKey: .weekId)
        week = try c.decodeIfPresent(Int.self, forKey: .week) ?? 0
        year = try c.decodeIfPresent(Int.self, forKey: .year) ?? 0
        minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? 45
        revision = try c.decodeIfPresent(Int.self, forKey: .revision) ?? 1
        questions = try c.decode([WeeklyQuestion].self, forKey: .questions)
    }

    func weekYearLabel() -> String? {
        if (1...53).contains(week) && (2000...2100).contains(year) {
            return "Week \(week), \(year)"
        }
        return nil
    }

    func practiceItems(courseId: String) -> [PracticeItem] {
        questions.map { question in
            PracticeItem(
                courseId: courseId,
                lessonId: question.lessonId,
                lessonTitle: question.lessonTitle,
                unitId: question.unitId,
                exercise: Exercise(
                    id: question.id,
                    type: "multiple-choice",
                    difficulty: question.difficulty,
                    grades: question.grades,
                    prompt: question.prompt,
                    choices: question.choices,
                    answerId: question.answerId,
                    explanation: question.explanation,
                    figure: question.figure
                )
            )
        }
    }
}

struct WeeklyQuestion: Codable {
    var id: String
    var lessonId: String
    var lessonTitle: String
    var unitId: String
    var difficulty: String
    var grades: [Int]
    var prompt: String
    var choices: [Choice]
    var answerId: String
    var explanation: String
    var figure: Figure?

    enum CodingKeys: String, CodingKey {
        case id, lessonId, lessonTitle, unitId, difficulty, grades, prompt, choices, answerId, explanation, figure
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        lessonId = try c.decode(String.self, forKey: .lessonId)
        lessonTitle = try c.decode(String.self, forKey: .lessonTitle)
        unitId = try c.decode(String.self, forKey: .unitId)
        difficulty = try c.decode(String.self, forKey: .difficulty)
        grades = try c.decodeIfPresent([Int].self, forKey: .grades) ?? []
        prompt = try c.decode(String.self, forKey: .prompt)
        choices = try c.decode([Choice].self, forKey: .choices)
        answerId = try c.decode(String.self, forKey: .answerId)
        explanation = try c.decode(String.self, forKey: .explanation)
        figure = try c.decodeIfPresent(Figure.self, forKey: .figure)
    }
}

struct Figure: Codable {
    var type: String
    var caption: String?
    var xMin: Double
    var xMax: Double
    var yMin: Double
    var yMax: Double
    var xLabel: String?
    var yLabel: String?
    var points: [FigurePoint]
    var lines: [FigureLine]
    var segments: [FigureSegment]
    var rightAngles: [FigureRightAngle]
    var riseRun: FigureRiseRun?
    var verticalGuides: [Double]
    var numberLine: FigureNumberLine?
    var bars: [FigureBar]
    var series: [FigureSeriesPoint]
    var slices: [FigureSlice]
    var fitLine: FigureLine?
    var shapes: [GeometryShape]

    enum CodingKeys: String, CodingKey {
        case type, caption, xMin, xMax, yMin, yMax, xLabel, yLabel
        case points, lines, segments, rightAngles, riseRun, verticalGuides, numberLine
        case bars, series, slices, fitLine, shapes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "coordinate"
        caption = try c.decodeIfPresent(String.self, forKey: .caption)
        xMin = try c.decodeIfPresent(Double.self, forKey: .xMin) ?? -6
        xMax = try c.decodeIfPresent(Double.self, forKey: .xMax) ?? 6
        yMin = try c.decodeIfPresent(Double.self, forKey: .yMin) ?? -6
        yMax = try c.decodeIfPresent(Double.self, forKey: .yMax) ?? 6
        xLabel = try c.decodeIfPresent(String.self, forKey: .xLabel)
        yLabel = try c.decodeIfPresent(String.self, forKey: .yLabel)
        points = try c.decodeIfPresent([FigurePoint].self, forKey: .points) ?? []
        lines = try c.decodeIfPresent([FigureLine].self, forKey: .lines) ?? []
        segments = try c.decodeIfPresent([FigureSegment].self, forKey: .segments) ?? []
        rightAngles = try c.decodeIfPresent([FigureRightAngle].self, forKey: .rightAngles) ?? []
        riseRun = try c.decodeIfPresent(FigureRiseRun.self, forKey: .riseRun)
        verticalGuides = try c.decodeIfPresent([Double].self, forKey: .verticalGuides) ?? []
        numberLine = try c.decodeIfPresent(FigureNumberLine.self, forKey: .numberLine)
        bars = try c.decodeIfPresent([FigureBar].self, forKey: .bars) ?? []
        series = try c.decodeIfPresent([FigureSeriesPoint].self, forKey: .series) ?? []
        slices = try c.decodeIfPresent([FigureSlice].self, forKey: .slices) ?? []
        fitLine = try c.decodeIfPresent(FigureLine.self, forKey: .fitLine)
        shapes = try c.decodeIfPresent([GeometryShape].self, forKey: .shapes) ?? []
    }
}

struct FigurePoint: Codable {
    var x: Double
    var y: Double
    var label: String?
    var color: String?
}

struct FigureLine: Codable {
    var m: Double?
    var b: Double?
    var x: Double?
    var label: String?
    var color: String?
}

struct FigureSegment: Codable {
    var x1: Double
    var y1: Double
    var x2: Double
    var y2: Double
    var dashed: Bool
    var color: String?

    enum CodingKeys: String, CodingKey { case x1, y1, x2, y2, dashed, color }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        x1 = try c.decode(Double.self, forKey: .x1)
        y1 = try c.decode(Double.self, forKey: .y1)
        x2 = try c.decode(Double.self, forKey: .x2)
        y2 = try c.decode(Double.self, forKey: .y2)
        dashed = try c.decodeIfPresent(Bool.self, forKey: .dashed) ?? false
        color = try c.decodeIfPresent(String.self, forKey: .color)
    }
}

struct FigureRightAngle: Codable {
    var x: Double
    var y: Double
    var x1: Double
    var y1: Double
    var x2: Double
    var y2: Double
}

struct FigureRiseRun: Codable {
    var x1: Double
    var y1: Double
    var x2: Double
    var y2: Double
}

struct FigureNumberLine: Codable {
    var min: Double
    var max: Double
    var marks: [FigureMark]
    var rays: [FigureRay]

    enum CodingKeys: String, CodingKey { case min, max, marks, rays }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        min = try c.decodeIfPresent(Double.self, forKey: .min) ?? -8
        max = try c.decodeIfPresent(Double.self, forKey: .max) ?? 8
        marks = try c.decodeIfPresent([FigureMark].self, forKey: .marks) ?? []
        rays = try c.decodeIfPresent([FigureRay].self, forKey: .rays) ?? []
    }
}

struct FigureMark: Codable {
    var value: Double
    var label: String?
    var open: Bool

    enum CodingKeys: String, CodingKey { case value, label, open }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        value = try c.decode(Double.self, forKey: .value)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        open = try c.decodeIfPresent(Bool.self, forKey: .open) ?? false
    }
}

struct FigureRay: Codable {
    var from: Double
    var direction: String
    var open: Bool

    enum CodingKeys: String, CodingKey { case from, direction, open }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        from = try c.decode(Double.self, forKey: .from)
        direction = try c.decode(String.self, forKey: .direction)
        open = try c.decodeIfPresent(Bool.self, forKey: .open) ?? true
    }
}

struct FigureBar: Codable {
    var label: String
    var value: Double
}

struct FigureSeriesPoint: Codable {
    var x: Double
    var y: Double
    var label: String?
}

struct FigureSlice: Codable {
    var label: String
    var value: Double
    var color: String?
}

struct GeometryShape: Codable {
    var kind: String
    var x: Double?
    var y: Double?
    var x1: Double?
    var y1: Double?
    var x2: Double?
    var y2: Double?
    var x3: Double?
    var y3: Double?
    var vertices: [FigurePoint]
    var radius: Double?
    var startDeg: Double?
    var sweepDeg: Double?
    var label: String?
    var labels: [String]
    var sideLabels: [String]
    var color: String?
    var fill: Bool
    var dashed: Bool
    var arrows: Bool
    var rightAngle: Bool
    var ticks: Int
    var rays: Bool
    var measure: String?
    var width: Double?
    var height: Double?
    var depth: Double?
    var showRadius: Bool
    var showDiameter: Bool
    var showCenter: Bool
    var given: String?
    var givenIndex: Int?

    enum CodingKeys: String, CodingKey {
        case kind, x, y, x1, y1, x2, y2, x3, y3, vertices, radius, startDeg, sweepDeg
        case label, labels, sideLabels, color, fill, dashed, arrows, rightAngle, ticks, rays
        case measure, width, height, depth, showRadius, showDiameter, showCenter, given, givenIndex
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(String.self, forKey: .kind)
        x = try c.decodeIfPresent(Double.self, forKey: .x)
        y = try c.decodeIfPresent(Double.self, forKey: .y)
        x1 = try c.decodeIfPresent(Double.self, forKey: .x1)
        y1 = try c.decodeIfPresent(Double.self, forKey: .y1)
        x2 = try c.decodeIfPresent(Double.self, forKey: .x2)
        y2 = try c.decodeIfPresent(Double.self, forKey: .y2)
        x3 = try c.decodeIfPresent(Double.self, forKey: .x3)
        y3 = try c.decodeIfPresent(Double.self, forKey: .y3)
        vertices = try c.decodeIfPresent([FigurePoint].self, forKey: .vertices) ?? []
        radius = try c.decodeIfPresent(Double.self, forKey: .radius)
        startDeg = try c.decodeIfPresent(Double.self, forKey: .startDeg)
        sweepDeg = try c.decodeIfPresent(Double.self, forKey: .sweepDeg)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        labels = try c.decodeIfPresent([String].self, forKey: .labels) ?? []
        sideLabels = try c.decodeIfPresent([String].self, forKey: .sideLabels) ?? []
        color = try c.decodeIfPresent(String.self, forKey: .color)
        fill = try c.decodeIfPresent(Bool.self, forKey: .fill) ?? false
        dashed = try c.decodeIfPresent(Bool.self, forKey: .dashed) ?? false
        arrows = try c.decodeIfPresent(Bool.self, forKey: .arrows) ?? false
        rightAngle = try c.decodeIfPresent(Bool.self, forKey: .rightAngle) ?? false
        ticks = try c.decodeIfPresent(Int.self, forKey: .ticks) ?? 0
        rays = try c.decodeIfPresent(Bool.self, forKey: .rays) ?? true
        measure = try c.decodeIfPresent(String.self, forKey: .measure)
        width = try c.decodeIfPresent(Double.self, forKey: .width)
        height = try c.decodeIfPresent(Double.self, forKey: .height)
        depth = try c.decodeIfPresent(Double.self, forKey: .depth)
        showRadius = try c.decodeIfPresent(Bool.self, forKey: .showRadius) ?? false
        showDiameter = try c.decodeIfPresent(Bool.self, forKey: .showDiameter) ?? false
        showCenter = try c.decodeIfPresent(Bool.self, forKey: .showCenter) ?? true
        given = try c.decodeIfPresent(String.self, forKey: .given)
        givenIndex = try c.decodeIfPresent(Int.self, forKey: .givenIndex)
    }
}
