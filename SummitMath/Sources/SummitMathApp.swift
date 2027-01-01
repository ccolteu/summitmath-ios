import SwiftUI

@main
struct SummitMathApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.light)
                .onAppear { MathWebEnvironment.preload() }
        }
    }
}

struct RootView: View {
    @ObservedObject var model: AppModel
    @State private var tab = 0
    @State private var homePath: [Route] = []
    @State private var learnPath: [Route] = []
    @State private var practicePath: [Route] = []
    @State private var testPath: [Route] = []

    var body: some View {
        Group {
            if !model.progressLoaded {
                CenterMessage { ProgressView() }
            } else if !model.progress.profileComplete {
                ProfileScreen(model: model, firstRun: true, onDone: {})
            } else {
                TabView(selection: $tab) {
                    NavigationStack(path: $homePath) {
                        HomeScreen(
                            model: model,
                            onOpenLearn: { tab = 1 },
                            onOpenLesson: { homePath.append(.lesson($0)) },
                            onOpenPractice: { tab = 2 },
                            onOpenWarmup: { homePath.append(.practiceSession("warmup")) },
                            onOpenTest: { tab = 3 },
                            onOpenProgress: { homePath.append(.progress) },
                            onOpenParent: { homePath.append(.parent) },
                            onOpenAbout: { homePath.append(.about) },
                            onOpenProfile: { homePath.append(.profile) }
                        )
                        .navigationDestination(for: Route.self) { route in
                            destination(route, path: $homePath)
                        }
                        .toolbar(homePath.isEmpty || homePath.last == .progress ? .visible : .hidden, for: .tabBar)
                    }
                    .tabItem { Label("Home", systemImage: "house") }
                    .tag(0)

                    NavigationStack(path: $learnPath) {
                        LearnScreen(
                            model: model,
                            onOpenUnit: { learnPath.append(.unit($0)) },
                            onOpenLesson: { learnPath.append(.lesson($0)) }
                        )
                        .navigationDestination(for: Route.self) { route in
                            destination(route, path: $learnPath)
                        }
                        .toolbar(learnPath.isEmpty ? .visible : .hidden, for: .tabBar)
                    }
                    .tabItem { Label("Learn", systemImage: "book") }
                    .tag(1)

                    NavigationStack(path: $practicePath) {
                        PracticeHubScreen(model: model) { unitId in
                            practicePath.append(.practiceSession(unitId ?? "all"))
                        }
                        .navigationDestination(for: Route.self) { route in
                            destination(route, path: $practicePath)
                        }
                        .toolbar(practicePath.isEmpty ? .visible : .hidden, for: .tabBar)
                    }
                    .tabItem { Label("Quiz", systemImage: "questionmark.circle") }
                    .tag(2)

                    NavigationStack(path: $testPath) {
                        TestScreen(model: model) { testPath.append(.testRun) }
                            .navigationDestination(for: Route.self) { route in
                                destination(route, path: $testPath)
                            }
                            .toolbar(testPath.isEmpty ? .visible : .hidden, for: .tabBar)
                    }
                    .tabItem { Label("Test", systemImage: "timer") }
                    .tag(3)
                }
                .tint(Palette.navy)
            }
        }
        .background(Palette.cream.ignoresSafeArea())
    }

    @ViewBuilder
    private func destination(_ route: Route, path: Binding<[Route]>) -> some View {
        switch route {
        case .unit(let unitId):
            UnitScreen(model: model, unitId: unitId, onBack: { path.wrappedValue.removeLast() }) { lessonId in
                path.wrappedValue.append(.lesson(lessonId))
            }
            .navigationBarHidden(true)
        case .lesson(let lessonId):
            LessonScreen(model: model, lessonId: lessonId, onBack: { path.wrappedValue.removeLast() }) { nextId in
                if !path.wrappedValue.isEmpty { path.wrappedValue.removeLast() }
                path.wrappedValue.append(.lesson(nextId))
            }
            .navigationBarHidden(true)
            .id(lessonId)
        case .practiceSession(let unitId):
            PracticeSessionScreen(model: model, unitId: unitId, onBack: { path.wrappedValue.removeLast() })
                .navigationBarHidden(true)
        case .testRun:
            TestRunScreen(model: model) {
                path.wrappedValue.removeAll()
            }
            .navigationBarHidden(true)
        case .progress:
            ProgressScreen(model: model, onBack: { path.wrappedValue.removeLast() }) { lessonId in
                path.wrappedValue.append(.lesson(lessonId))
            }
            .navigationBarHidden(true)
        case .parent:
            ParentScreen(model: model, onBack: { path.wrappedValue.removeLast() })
                .navigationBarHidden(true)
        case .about:
            AboutScreen(onBack: { path.wrappedValue.removeLast() })
                .navigationBarHidden(true)
        case .profile:
            ProfileScreen(
                model: model,
                firstRun: false,
                onDone: { path.wrappedValue.removeLast() },
                onOpenLesson: { path.wrappedValue.append(.lesson($0)) }
            )
                .navigationBarHidden(true)
        }
    }
}
