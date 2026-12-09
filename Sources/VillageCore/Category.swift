import Foundation

/// File category. Declaration order is fixed: it is used for tie-breaking.
public enum Category: String, Codable, CaseIterable, Sendable {
    case art, history, music, tech, trade, mystic
}

public enum FileClassifier {
    private static let table: [String: Category] = {
        let groups: [(Category, String)] = [
            (.art, "png jpg jpeg heic heif gif webp svg tif tiff bmp psd raw cr2 nef"),
            (.history, "pdf doc docx txt md rtf pages hwp hwpx key ppt pptx xls xlsx numbers odt epub"),
            (.music, "mp3 m4a wav flac aac aiff ogg mp4 mov avi mkv m4v webm"),
            (.tech, "js ts jsx tsx py swift java kt c h cpp m go rs rb php json csv html css sql yml yaml xml sh ipynb"),
            (.trade, "zip dmg pkg rar 7z tar gz tgz bz2 xz iso app"),
        ]
        var result: [String: Category] = [:]
        for (category, exts) in groups {
            for ext in exts.split(separator: " ") { result[String(ext)] = category }
        }
        return result
    }()

    /// Case-insensitive; empty or unregistered extensions map to `.mystic`.
    public static func category(forExtension ext: String) -> Category {
        table[ext.lowercased()] ?? .mystic
    }
}
