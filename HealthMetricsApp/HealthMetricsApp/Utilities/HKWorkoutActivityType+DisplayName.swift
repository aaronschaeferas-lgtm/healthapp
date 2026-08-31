import HealthKit

extension HKWorkoutActivityType {
    var displayName: String {
        switch self {
        case .running: return "Laufen"
        case .walking: return "Gehen"
        case .cycling: return "Radfahren"
        case .swimming: return "Schwimmen"
        case .functionalStrengthTraining: return "Funktionelles Krafttraining"
        case .traditionalStrengthTraining: return "Krafttraining"
        case .yoga: return "Yoga"
        case .highIntensityIntervalTraining: return "HIIT"
        case .coreTraining: return "Core-Training"
        case .elliptical: return "Crosstrainer"
        case .rowing: return "Rudern"
        case .soccer: return "Fußball"
        case .basketball: return "Basketball"
        case .tennis: return "Tennis"
        case .hiking: return "Wandern"
        case .mixedCardio: return "Cardio (gemischt)"
        case .stairClimbing: return "Treppensteigen"
        case .dance: return "Tanzen"
        case .pilates: return "Pilates"
        default: return "Training"
        }
    }
}
