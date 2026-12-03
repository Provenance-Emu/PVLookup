import Foundation
import XCTest
@testable import PVSQLiteDatabase

final class BundledResourceTests: XCTestCase {
    func testCustomBundleAndMissingFolderPreserveHostBehavior() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let folder = root.appendingPathComponent("CustomDatabases", isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let marker = folder.appendingPathComponent("libretrodb.sqlite.zip")
        try Data([1]).write(to: marker)
        let host = try XCTUnwrap(Bundle(url: root))
        let previous = Dictionary(uniqueKeysWithValues: LookupDatabase.allCases.map { ($0, LookupDatabases.source(for: $0)) })
        defer { LookupDatabases.configure(previous) }

        LookupDatabases.configure([.libretrodb: .file(marker)])
        LookupDatabases.configureBundledResources(in: host)
        guard case let .file(existing) = LookupDatabases.source(for: .libretrodb) else {
            return XCTFail("Missing folder replaced the existing override")
        }
        XCTAssertEqual(existing, marker)

        LookupDatabases.configureBundledResources(in: host, folderName: "CustomDatabases")
        for database in LookupDatabase.allCases {
            guard case let .bundled(bundle, resource) = LookupDatabases.source(for: database) else {
                return XCTFail("Missing bundled source for \\(database)")
            }
            XCTAssertEqual(bundle.bundleURL.standardizedFileURL, folder.standardizedFileURL)
            XCTAssertEqual(resource, database.defaultResourceName)
            XCTAssertEqual(bundle.url(forResource: resource, withExtension: "zip") != nil, database == .libretrodb)
        }
    }
}
