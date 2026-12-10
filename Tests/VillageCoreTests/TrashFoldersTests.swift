import Testing
import Foundation
@testable import VillageCore

@Suite struct TrashFoldersTests {
    private let home = TrashFolders.folder("/Users/x/.Trash")
    private let cloud = TrashFolders.folder("/Users/x/Cloud/.Trash")
    private let volume = TrashFolders.folder("/Volumes/Disk/.Trashes/501")

    @Test func extraFolderCountsOnlyWhileItExists() {
        let f = TrashFolders(primary: home, extras: [cloud])
        #expect(f.watched(volumes: [], exists: { _ in false }) == [home])
        #expect(f.watched(volumes: [], exists: { $0 == cloud }) == [home, cloud])
    }

    /// Their trash folder is made when something on them is first thrown away.
    @Test func volumesCountEvenBeforeTheirTrashExists() {
        let f = TrashFolders(primary: home, extras: [cloud])
        #expect(f.watched(volumes: [volume], exists: { _ in false }) == [home, volume])
    }

    @Test func noFolderIsWatchedTwice() {
        let f = TrashFolders(primary: home, extras: [home, cloud, cloud])
        #expect(f.watched(volumes: [], exists: { _ in true }) == [home, cloud])
    }

    #if !DV_RELEASE
    @Test func standInListsThePrimaryFirst() {
        #expect(TrashFolders(standIn: "/a") == TrashFolders(primary: TrashFolders.folder("/a"), extras: []))
        #expect(TrashFolders(standIn: "/a:/b c:/d") == TrashFolders(
            primary: TrashFolders.folder("/a"), extras: [TrashFolders.folder("/b c"), TrashFolders.folder("/d")]))
        #expect(TrashFolders(standIn: ":/a::/b:") == TrashFolders(primary: TrashFolders.folder("/a"), extras: [TrashFolders.folder("/b")]))
        #expect(TrashFolders(standIn: "") == nil)
        #expect(TrashFolders(standIn: nil) == nil)
    }
    #endif
}
