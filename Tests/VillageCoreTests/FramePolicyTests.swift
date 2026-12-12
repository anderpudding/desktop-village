import Testing
import CoreGraphics
import Foundation
@testable import VillageCore

@Suite struct FramePolicyTests {
    @Test func fullRateOnlyOnPowerAdapterWithoutLowPowerMode() {
        #expect(FramePolicy.framesPerSecond(lowPowerMode: false, onBattery: false) == 30)
        #expect(FramePolicy.framesPerSecond(lowPowerMode: true, onBattery: false) == 15)
        #expect(FramePolicy.framesPerSecond(lowPowerMode: false, onBattery: true) == 15)
        #expect(FramePolicy.framesPerSecond(lowPowerMode: true, onBattery: true) == 15)
    }

    @Test func runsOnlyWhenSeenOnAnAwakeDisplay() {
        #expect(FramePolicy.shouldRun(visible: true, displayAsleep: false, hasVillage: true))
        #expect(!FramePolicy.shouldRun(visible: false, displayAsleep: false, hasVillage: true))
        #expect(!FramePolicy.shouldRun(visible: true, displayAsleep: true, hasVillage: true))
        #expect(!FramePolicy.shouldRun(visible: false, displayAsleep: true, hasVillage: true))
    }

    /// Scenery stands still.
    @Test func doesNotRunForTheSkyAlone() {
        #expect(!FramePolicy.shouldRun(visible: true, displayAsleep: false, hasVillage: false))
    }

    @Test func animatedSceneryRunsOnlyWhenVisibleAndAwake() {
        #expect(FramePolicy.shouldRun(visible:true,displayAsleep:false,hasVillage:false,hasAmbientMotion:true))
        #expect(!FramePolicy.shouldRun(visible:false,displayAsleep:false,hasVillage:false,hasAmbientMotion:true))
        #expect(!FramePolicy.shouldRun(visible:true,displayAsleep:true,hasVillage:false,hasAmbientMotion:true))
    }

    @Test func dtIsClamped() {
        #expect(FramePolicy.clampedDT(1.0 / 30) == 1.0 / 30)
        #expect(FramePolicy.clampedDT(0.1) == 0.1)
        #expect(FramePolicy.clampedDT(0.11) == 0.1)
        #expect(FramePolicy.clampedDT(8 * 3600) == 0.1)
        #expect(FramePolicy.clampedDT(.infinity) == 0.1)
        #expect(FramePolicy.clampedDT(0) == 0)
        #expect(FramePolicy.clampedDT(-5) == 0)
        #expect(FramePolicy.clampedDT(.nan) == 0)
    }

    private func scale(_ width: CGFloat, _ height: CGFloat) -> CGFloat {
        FramePolicy.pixelScale(for: CGSize(width: width, height: height))
    }

    @Test func pixelScaleSwitchesAbove1200Points() {
        #expect(scale(1728, 1117) == 3)
        #expect(scale(1920, 1080) == 3)
        #expect(scale(1920, 1200) == 3)
        #expect(scale(2560, 1201) == 4)
        #expect(scale(2560, 1440) == 4)
    }

    /// Otherwise the village has no room for its houses.
    @Test func narrowScreensHaveSmallerPixels() {
        #expect(scale(1280, 800) == 2)
        #expect(scale(1440, 900) == 2)
        #expect(scale(1512, 982) == 2)
        #expect(scale(2048, 1280) == 3)
        #expect(scale(1080, 1920) == 2)    // on its side
        #expect(scale(1440, 2560) == 2)
        #expect(scale(0, 0) >= 1)
    }

    /// 427 pixels are what the landmark and the research buildings take.
    @Test func everyScreenHasRoomForTheBuildings() {
        for width in 427...4000 {
            for height: CGFloat in [400, 1200, 1201, 4000] {
                #expect(CGFloat(width) / scale(CGFloat(width), height) >= 427)
            }
        }
    }

    @Test func logicalSizeCoversTheWholeScreen() {
        #expect(FramePolicy.logicalSize(for: CGSize(width: 2560, height: 1440)) == CGSize(width: 640, height: 360))
        // 1728x1117 at 3x does not divide evenly: round up so no edge stays unpainted.
        #expect(FramePolicy.logicalSize(for: CGSize(width: 1728, height: 1117)) == CGSize(width: 576, height: 373))
    }
}

@Suite struct WindowPlanTests {
    private let village = ScreenContent.village(UUID())

    @Test func firstLaunchOpensEverythingWanted() {
        let plan = WindowPlan(open: [], wanted: ["a": village, "b": .skyOnly, "c": .off])
        #expect(plan.add == ["a", "b"])
        #expect(plan.remove.isEmpty)
        #expect(plan.keep.isEmpty)
    }

    @Test func unpluggedAndSwitchedOffScreensClose() {
        let plan = WindowPlan(open: ["a", "b", "c"], wanted: ["a": village, "b": .off])
        #expect(plan.add.isEmpty)
        #expect(plan.remove == ["b", "c"])
        #expect(plan.keep == ["a"])
    }

    @Test func noScreensClosesAll() {
        let plan = WindowPlan(open: ["a"], wanted: [:])
        #expect(plan.remove == ["a"])
        #expect(plan.add.isEmpty && plan.keep.isEmpty)
    }

    @Test func swapOfScreens() {
        let plan = WindowPlan(open: ["a", "b"], wanted: ["b": .skyOnly, "c": village])
        #expect(plan.add == ["c"])
        #expect(plan.remove == ["a"])
        #expect(plan.keep == ["b"])
    }
}

#if !DV_RELEASE
@Suite struct AllScreensTests {
    @Test func unsavedSecondaryScreensBecomeSkyOnly() {
        let id = UUID()
        let saved = ScreenAssignment.showingAllScreens(
            saved: ["b": .off, "gone": .village(id)], screenIDs: ["main", "b", "c"], mainScreenID: "main")
        #expect(saved == ["b": .off, "gone": .village(id), "c": .skyOnly])
        // The main screen stays unsaved so it still gets the active village.
        let resolved = ScreenAssignment.resolve(
            screenIDs: ["main", "b", "c"], mainScreenID: "main", saved: saved,
            activeVillage: id, existingVillages: [id])
        #expect(resolved == ["main": .village(id), "b": .off, "c": .skyOnly])
    }
}
#endif

@Suite struct DisplayKeyTests {
    private func display(_ id: UInt32, uuid: String? = nil, serial: UInt32 = 0) -> DisplayIdentity {
        DisplayIdentity(displayID: id, uuid: uuid, vendor: 1, model: 2, serial: serial)
    }

    @Test func uuidWins() {
        #expect(DisplayKey.keys(for: [display(7, uuid: "U-7")]) == [7: "U-7"])
    }

    @Test func fallbackIgnoresTheSessionDisplayID() {
        let first = DisplayKey.keys(for: [display(7, serial: 99)])
        let afterReplug = DisplayKey.keys(for: [display(12, serial: 99)])
        #expect(first[7] == "display-1-2-99")
        #expect(afterReplug[12] == first[7])
    }

    @Test func identicalDisplaysGetDistinctKeysInAnyOrder() {
        let a = display(3), b = display(5), c = display(9)
        let keys = DisplayKey.keys(for: [a, b, c])
        #expect(keys == [3: "display-1-2-0", 5: "display-1-2-0#2", 9: "display-1-2-0#3"])
        #expect(DisplayKey.keys(for: [c, a, b]) == keys)
    }

    @Test func sharedUUIDsAndRepeatedIDsDoNotCrash() {
        #expect(DisplayKey.keys(for: [display(1, uuid: "U"), display(2, uuid: "U")]) == [1: "U", 2: "U#2"])
        #expect(DisplayKey.keys(for: [display(0), display(0)]) == [0: "display-1-2-0"])
        #expect(DisplayKey.keys(for: []).isEmpty)
    }
}
