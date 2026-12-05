//
//  PracticeSchema.swift
//  Pourfect
//
//  On-device SwiftData storage (DECISIONS "Platform": no account, no iCloud). Only finished
//  pours are stored; mastery and the streak are derived from them every time. Versioned from
//  the start so later changes can migrate.
//
//  Enums are stored as raw strings, which keeps predicates simple and lets a pattern removed
//  in a later version read back as unrecognised instead of failing.
//

import Foundation
import SwiftData

nonisolated enum PourfectSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [PourEntry.self] }

    @Model
    final class PourEntry {
        #Index<PourEntry>([\.date])

        var id: UUID
        var date: Date
        /// `Pattern.rawValue`, or nil when unrecognised.
        var patternRaw: String?
        var closestRaw: String
        var confidence: Double
        var score: Int
        var shapeScore: Double
        var symmetryScore: Double
        var centeringScore: Double
        var sizeScore: Double
        var definitionScore: Double
        var tipKindRaw: String
        var tipText: String
        /// A tutorial pour (stored under the concept's first name, "drill"; no migration).
        var isDrill: Bool
        /// The tutorial's `Pattern.rawValue`, or nil for a Home pour.
        var drillTargetRaw: String?
        /// A small PNG of the finished cup, filled in by the result screen. Kept outside the
        /// store's main file.
        @Attribute(.externalStorage) var image: Data?

        init(id: UUID = UUID(), date: Date, result: PourResult, tutorialTarget: Pattern? = nil, image: Data? = nil) {
            self.id = id
            self.date = date
            patternRaw = result.pattern?.rawValue
            closestRaw = result.closest.rawValue
            confidence = Double(result.confidence)
            score = result.score
            shapeScore = Double(result.breakdown.shape)
            symmetryScore = Double(result.breakdown.symmetry)
            centeringScore = Double(result.breakdown.centering)
            sizeScore = Double(result.breakdown.size)
            definitionScore = Double(result.breakdown.definition)
            tipKindRaw = result.tip.kind.rawValue
            tipText = result.tip.text
            isDrill = tutorialTarget != nil
            drillTargetRaw = tutorialTarget?.rawValue
            self.image = image
        }
    }
}

typealias PourEntry = PourfectSchemaV1.PourEntry

nonisolated enum PourfectMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [PourfectSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

extension PourEntry {
    var pattern: Pattern? { patternRaw.flatMap(Pattern.init(rawValue:)) }
    var closest: Pattern { Pattern(rawValue: closestRaw) ?? pattern ?? .monksHead }
    /// The pattern a tutorial poured, or nil for a Home pour.
    var tutorialTarget: Pattern? { drillTargetRaw.flatMap(Pattern.init(rawValue:)) }

    var breakdown: ScoreBreakdown {
        ScoreBreakdown(shape: Float(shapeScore), symmetry: Float(symmetryScore), centering: Float(centeringScore),
                       size: Float(sizeScore), definition: Float(definitionScore))
    }

    /// The tip as stored; the text is what the user saw, even if the wording changes later.
    var tip: PourTip {
        var tip = PourTip(PourTip.Kind(rawValue: tipKindRaw) ?? .followGuide)
        tip.text = tipText
        return tip
    }

    var result: PourResult {
        PourResult(pattern: pattern, closest: closest, confidence: Float(confidence), score: score,
                   breakdown: breakdown, tip: tip)
    }

    /// A stored tutorial whose target no longer exists stays a tutorial aimed at what it
    /// poured, so it still counts for no pattern.
    var record: PourRecord {
        PourRecord(id: id, date: date, pattern: pattern, closest: closest, score: score,
                   tutorialTarget: isDrill ? (tutorialTarget ?? pattern ?? closest) : nil)
    }
}
