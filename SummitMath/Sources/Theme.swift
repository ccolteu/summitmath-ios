import SwiftUI

enum Palette {
    static let cream = Color(red: 244/255, green: 241/255, blue: 234/255)
    static let ink = Color(red: 28/255, green: 36/255, blue: 52/255)
    static let muted = Color(red: 92/255, green: 103/255, blue: 120/255)
    static let navy = Color(red: 31/255, green: 78/255, blue: 121/255)
    static let teal = Color(red: 31/255, green: 138/255, blue: 112/255)
    static let coral = Color(red: 224/255, green: 122/255, blue: 61/255)
    static let card = Color.white
    static let line = Color(red: 228/255, green: 221/255, blue: 208/255)
    static let good = Color(red: 42/255, green: 157/255, blue: 110/255)
    static let bad = Color(red: 196/255, green: 69/255, blue: 54/255)
    static let softNavy = Color(red: 231/255, green: 238/255, blue: 245/255)
    static let softTeal = Color(red: 229/255, green: 244/255, blue: 239/255)
    static let softCoral = Color(red: 251/255, green: 234/255, blue: 223/255)
}

struct UnitLook {
    var color: Color
    var soft: Color
}

func unitLook(_ unitId: String) -> UnitLook {
    switch unitId {
    case "number-sense": return UnitLook(color: Color(red: 31/255, green: 78/255, blue: 121/255), soft: Color(red: 231/255, green: 238/255, blue: 245/255))
    case "fractions-decimals": return UnitLook(color: Color(red: 31/255, green: 138/255, blue: 112/255), soft: Color(red: 229/255, green: 244/255, blue: 239/255))
    case "integers": return UnitLook(color: Color(red: 224/255, green: 122/255, blue: 61/255), soft: Color(red: 251/255, green: 234/255, blue: 223/255))
    case "ratios-percent": return UnitLook(color: Color(red: 107/255, green: 76/255, blue: 154/255), soft: Color(red: 240/255, green: 234/255, blue: 247/255))
    case "exponents": return UnitLook(color: Color(red: 184/255, green: 134/255, blue: 11/255), soft: Color(red: 248/255, green: 240/255, blue: 216/255))
    case "algebra": return UnitLook(color: Color(red: 43/255, green: 108/255, blue: 176/255), soft: Color(red: 230/255, green: 240/255, blue: 250/255))
    case "geometry": return UnitLook(color: Color(red: 47/255, green: 125/255, blue: 74/255), soft: Color(red: 230/255, green: 243/255, blue: 234/255))
    case "data-probability": return UnitLook(color: Color(red: 180/255, green: 74/255, blue: 106/255), soft: Color(red: 248/255, green: 232/255, blue: 238/255))
    default: return UnitLook(color: Palette.navy, soft: Palette.softNavy)
    }
}

func colorNamed(_ name: String?, fallback: Color) -> Color {
    switch name {
    case "teal": return Palette.teal
    case "coral": return Palette.coral
    case "good": return Palette.good
    case "muted": return Palette.muted
    case "navy": return Palette.navy
    default: return fallback
    }
}
