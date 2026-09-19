import Foundation

/// Deutsche Anzeigenamen für Googles `exerciseType`-Enum-Strings (siehe `GoogleExercise`) – Pendant zu
/// `HKWorkoutActivityType+DisplayName.swift`, das für Apple Health nicht mehr verwendet wird.
extension String {
    var googleExerciseDisplayName: String {
        switch self {
        case "RUNNING", "TRAIL_RUN", "TREADMILL": return "Laufen"
        case "WALKING", "POWER_WALKING", "TREADMILL_WALK", "NORDIC_WALKING", "INCLINE_WALK": return "Gehen"
        case "BIKING", "OUTDOOR_BIKE", "STATIONARY_BIKE", "MOUNTAIN_BIKE", "ELECTRIC_BIKE": return "Radfahren"
        case "SWIMMING", "SWIMMING_POOL", "SWIMMING_OPEN_WATER": return "Schwimmen"
        case "FUNCTIONAL_STRENGTH_TRAINING", "CIRCUIT_TRAINING", "CROSSFIT": return "Funktionelles Krafttraining"
        case "STRENGTH_TRAINING", "WEIGHTLIFTING", "WEIGHT_MACHINES", "FREE_WEIGHTS", "POWERLIFTING": return "Krafttraining"
        case "YOGA", "YOGA_BIKRAM", "YOGA_HATHA", "YOGA_POWER", "YOGA_VINYASA": return "Yoga"
        case "HIIT", "TABATA_WORKOUT", "INTERVAL_WORKOUT": return "HIIT"
        case "CORE_TRAINING": return "Core-Training"
        case "ELLIPTICAL": return "Crosstrainer"
        case "ROWING", "ROWING_MACHINE": return "Rudern"
        case "SOCCER": return "Fußball"
        case "BASKETBALL": return "Basketball"
        case "TENNIS": return "Tennis"
        case "HIKING", "BACKPACKING": return "Wandern"
        case "CARDIO_WORKOUT", "AEROBIC_WORKOUT", "CARDIO_SCULPT": return "Cardio (gemischt)"
        case "STAIRCLIMBER": return "Treppensteigen"
        case "DANCING", "BALLET", "BALLROOM_DANCE", "HIP_HOP", "JAZZ_DANCE", "MODERN_DANCE": return "Tanzen"
        case "PILATES": return "Pilates"
        default: return "Training"
        }
    }
}
