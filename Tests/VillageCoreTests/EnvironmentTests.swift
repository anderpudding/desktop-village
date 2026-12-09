import Testing
import CoreGraphics
import Foundation
@testable import VillageCore

private func seoul() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return c
}

private func at(hour: Int, minute: Int = 0) -> Date {
    seoul().date(from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute))!
}

private func screen(frameY: CGFloat, visibleY: CGFloat) -> (frame: CGRect, visible: CGRect) {
    (CGRect(x: 0, y: frameY, width: 1440, height: 900),
     CGRect(x: 0, y: visibleY, width: 1440, height: 900 - (visibleY - frameY)))
}

@Suite struct EnvironmentTests {
    @Test func skyPhaseBoundaries() {
        let cal = seoul()
        #expect(DayPhase.phase(at: at(hour: 6, minute: 59), calendar: cal) == .dawn)
        #expect(DayPhase.phase(at: at(hour: 7), calendar: cal) == .day)
        #expect(DayPhase.phase(at: at(hour: 16, minute: 59), calendar: cal) == .day)
        #expect(DayPhase.phase(at: at(hour: 17), calendar: cal) == .sunset)
        #expect(DayPhase.phase(at: at(hour: 19), calendar: cal) == .night)
        #expect(DayPhase.phase(at: at(hour: 4, minute: 59), calendar: cal) == .night)
        #expect(DayPhase.phase(at: at(hour: 5), calendar: cal) == .dawn)
    }

    @Test func fixedSkyIgnoresClock() {
        let cal = seoul()
        #expect(DayPhase.resolve(.fixed(.night), at: at(hour: 12), calendar: cal) == .night)
        #expect(DayPhase.resolve(.auto, at: at(hour: 12), calendar: cal) == .day)
    }

    @Test func dockBelowScreenInset() {
        let s = screen(frameY: 0, visibleY: 80)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .auto) == 80)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .screenBottom) == 0)
    }

    @Test func dockHiddenInset() {
        let s = screen(frameY: 0, visibleY: 4)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .auto) == 4)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .aboveDock) == 70)
    }

    @Test func dockOnSideInset() {
        let s = screen(frameY: 0, visibleY: 0)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .auto) == 4)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .aboveDock) == 70)
    }

    @Test func aboveDockPrefersMeasuredInsetOverAssumedHeight() {
        let s = screen(frameY: 0, visibleY: 80)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .aboveDock) == 80)
        #expect(GroundInset.points(frame: s.frame, visibleFrame: s.visible, placement: .aboveDock, assumedDockHeight: 60) == 80)
        let hidden = screen(frameY: 0, visibleY: 4)
        #expect(GroundInset.points(frame: hidden.frame, visibleFrame: hidden.visible, placement: .aboveDock, assumedDockHeight: 60) == 60)
    }

    @Test func negativeOriginScreenInset() {
        // Secondary monitor placed above-left of main: frame origin y = -500.
        let frame = CGRect(x: -1920, y: -500, width: 1920, height: 1080)
        let visible = CGRect(x: -1920, y: -420, width: 1920, height: 1000)
        #expect(GroundInset.points(frame: frame, visibleFrame: visible, placement: .auto) == 80)
        let noDock = CGRect(x: -1920, y: -500, width: 1920, height: 1080)
        #expect(GroundInset.points(frame: frame, visibleFrame: noDock, placement: .auto) == 4)
    }

    @Test func skyModeRoundTrips() throws {
        let modes: [SkyMode] = [.auto] + SkyPhase.allCases.map { .fixed($0) }
        for mode in modes {
            let data = try JSONEncoder().encode(mode)
            #expect(try JSONDecoder().decode(SkyMode.self, from: data) == mode)
        }
    }

    @Test func skyPhaseRoundTrips() throws {
        for phase in SkyPhase.allCases {
            let data = try JSONEncoder().encode(phase)
            #expect(try JSONDecoder().decode(SkyPhase.self, from: data) == phase)
        }
    }

    @Test func dockPlacementRoundTrips() throws {
        for placement in DockPlacement.allCases {
            let data = try JSONEncoder().encode(placement)
            #expect(try JSONDecoder().decode(DockPlacement.self, from: data) == placement)
        }
    }

    @Test func screenContentRoundTrips() throws {
        let contents: [ScreenContent] = [.village(UUID()), .skyOnly, .off]
        for content in contents {
            let data = try JSONEncoder().encode(content)
            #expect(try JSONDecoder().decode(ScreenContent.self, from: data) == content)
        }
    }

    @Test func newScreenAssignment() {
        let village = UUID()
        let result = ScreenAssignment.resolve(
            screenIDs: ["main", "external"], mainScreenID: "main", saved: [:],
            activeVillage: village, existingVillages: [village])
        #expect(result == ["main": .village(village), "external": .off])
    }

    @Test func savedVillageGoneFallsBackToActive() {
        let active = UUID()
        let gone = UUID()
        let result = ScreenAssignment.resolve(
            screenIDs: ["main", "external"], mainScreenID: "main",
            saved: ["external": .village(gone)],
            activeVillage: active, existingVillages: [active])
        #expect(result["external"] == .village(active))
        #expect(result["main"] == .village(active))
    }

    @Test func savedValueWinsOverMainDefault() {
        let village = UUID()
        let result = ScreenAssignment.resolve(
            screenIDs: ["main"], mainScreenID: "main", saved: ["main": .off],
            activeVillage: village, existingVillages: [village])
        #expect(result == ["main": .off])
    }

    @Test func savedSkyOnlyPassesThrough() {
        let village = UUID()
        let result = ScreenAssignment.resolve(
            screenIDs: ["main", "external"], mainScreenID: "main",
            saved: ["external": .skyOnly],
            activeVillage: village, existingVillages: [village])
        #expect(result["external"] == .skyOnly)
    }

    @Test func disconnectedSavedEntryIsAbsent() {
        let village = UUID()
        let result = ScreenAssignment.resolve(
            screenIDs: ["main"], mainScreenID: "main",
            saved: ["gone-display": .village(village), "main": .skyOnly],
            activeVillage: village, existingVillages: [village])
        #expect(result == ["main": .skyOnly])
    }

    @Test func emptyScreenIDsGivesEmptyResult() {
        let village = UUID()
        let result = ScreenAssignment.resolve(
            screenIDs: [], mainScreenID: "main", saved: ["x": .off],
            activeVillage: village, existingVillages: [village])
        #expect(result.isEmpty)
    }
}
