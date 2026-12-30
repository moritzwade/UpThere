#if os(iOS)
import Foundation
import Testing

struct AppIconTests {
    // MARK: - Home Screen Icon

    /// Wrongly sized icons only cause build warnings, so check that the built app really has one.
    @Test(arguments: ["CFBundleIcons", "CFBundleIcons~ipad"])
    func testHomeScreenIconIsBundled(key: String) throws {
        let info = try #require(NSDictionary(contentsOf: Bundle.main.bundleURL.appendingPathComponent("Info.plist")))
        let icons = try #require(info[key] as? [String: Any])
        let primary = try #require(icons["CFBundlePrimaryIcon"] as? [String: Any])
        let files = try #require(primary["CFBundleIconFiles"] as? [String])

        #expect(!files.isEmpty)
        let bundled = try FileManager.default.contentsOfDirectory(atPath: Bundle.main.bundlePath)
        for file in files {
            #expect(bundled.contains { $0.hasPrefix(file) && $0.hasSuffix(".png") }, "Missing icon \(file)")
        }
    }
}
#endif
