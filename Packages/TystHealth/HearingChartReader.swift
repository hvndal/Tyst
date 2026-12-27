#if os(iOS)
import Foundation
import HealthKit
import TystCore

/// Read-only access to the newest hearing chart in Apple Health. Nothing is
/// ever written back.
public struct HearingChartReader: Sendable {
    public init() {}

    public static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    public func latest() async throws -> [ImportedChart.Point] {
        let store = HKHealthStore()
        let type = HKSampleType.audiogramSampleType()
        try await store.requestAuthorization(toShare: [], read: [type])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [HKSamplePredicate.sample(type: type)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1)
        guard let sample = try await descriptor.result(for: store).first as? HKAudiogramSample else { return [] }
        let unit = HKUnit.decibelHearingLevel()
        return sample.sensitivityPoints.map { point in
            func value(_ side: HKAudiogramSensitivityTestSide) -> Double? {
                point.tests.first { $0.side == side && !$0.masked }?.sensitivity.doubleValue(for: unit)
                    ?? point.tests.first { $0.side == side }?.sensitivity.doubleValue(for: unit)
            }
            return ImportedChart.Point(frequency: point.frequency.doubleValue(for: .hertz()),
                                       left: value(.left), right: value(.right))
        }
    }
}
#endif
