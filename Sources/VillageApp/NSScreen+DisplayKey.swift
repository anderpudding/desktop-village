import AppKit
import VillageCore

extension NSScreen {
    /// Key used to remember what each screen shows. Distinct for every connected screen, the same
    /// after reconnecting, and always available even for a display without a UUID.
    var displayKey: String {
        NSScreen.displayKeys(for: NSScreen.screens + [self])[displayID] ?? identity.uuid ?? "display-\(displayID)"
    }

    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    static func displayKeys(for screens: [NSScreen]) -> [CGDirectDisplayID: String] {
        DisplayKey.keys(for: screens.map(\.identity))
    }

    private var identity: DisplayIdentity {
        let id = displayID
        return DisplayIdentity(
            displayID: id,
            uuid: NSScreen.uuidString(for: id),
            vendor: CGDisplayVendorNumber(id),
            model: CGDisplayModelNumber(id),
            serial: CGDisplaySerialNumber(id))
    }

    private static func uuidString(for id: CGDirectDisplayID) -> String? {
        // Documented as non-null, but returns NULL for some displays.
        let unmanaged: Unmanaged<CFUUID>? = CGDisplayCreateUUIDFromDisplayID(id)
        guard let uuid = unmanaged?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String?
    }
}
