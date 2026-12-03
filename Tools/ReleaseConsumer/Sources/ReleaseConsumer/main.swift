import Foundation
import OpenVGDB
import PVSQLiteDatabase
import ShiraGame

let fixtures = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
LookupDatabases.configure([
    .openvgdb: .file(fixtures.appendingPathComponent("openvgdb.sqlite")),
    .shiragame: .file(fixtures.appendingPathComponent("shiragame.sqlite3"))
])

let md5 = "0123456789abcdef0123456789abcdef"
let openVGDB = try await OpenVGDB()
let shiraGame = try await ShiraGame()
let openMatch = try await openVGDB.searchROM(byMD5: md5)
let shiraMatch = try await shiraGame.searchROM(byMD5: md5)
precondition(openMatch?.gameTitle == "Open Fixture")
precondition(shiraMatch?.gameTitle == "Shira Fixture")
print("Both packaged providers returned their own ROM metadata.")
