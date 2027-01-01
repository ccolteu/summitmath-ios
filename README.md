# Summit Math for iOS

SwiftUI port of the Summit Math Android app. Lessons, practice, quizzes, weekly tests, progress, and parent check-in use the same content packs and weekly-test files.

## Open and run

1. Open `SummitMath.xcodeproj` in Xcode.
2. Choose an iPhone or iPad simulator, or a connected device.
3. Run the SummitMath scheme.

The app bundle includes the course JSON and KaTeX assets. Weekly tests download from:

`https://ccolteu.github.io/summitmath/tests/{Sunday-date}.json`

If a week file is missing, the timed test falls back to a shuffled set of lesson questions.

## Content

Course packs live in `SummitMath/Resources/content`. The generated weekly question bank is not copied into the app, matching the Android build.
