import Foundation

extension FileManager {
    func createBackupExcludedDirectory(at url: URL) throws {
        try createDirectory(at: url, withIntermediateDirectories: true)
        var directory = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
    }
}
