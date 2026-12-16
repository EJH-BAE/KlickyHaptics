import Foundation

@main struct UpdateTests {
  static func main() async throws {
    let digest = "sha256:" + String(repeating: "a", count: 64)
    func release(_ tag: String, prerelease: Bool = false, asset: String = Update.assetName) throws
      -> Update?
    {
      let json = """
        {"tag_name":"\(tag)","draft":false,"prerelease":\(prerelease),
        "assets":[{"name":"\(asset)","size":3,"digest":"\(digest)"}]}
        """
      return try Update.parse(Data(json.utf8), installed: "1.2.0")
    }
    for tag in ["v1.2.0", "v1.1.99", "v0.9.9"] {
      let result = try release(tag)
      precondition(result == nil)
    }
    let newer = try release("v1.10.0")
    precondition(newer?.version == "1.10.0")
    precondition(
      newer?.url.absoluteString
        == "https://github.com/EJH-BAE/KlickyHaptics/releases/download/v1.10.0/KlickyHaptics-arm64.zip"
    )
    for tag in ["v2", "v2.0.0-beta", "v2.0.0/other", "v2..0", "v-2.0.0", "v02.0.0"] {
      do {
        _ = try release(tag)
        fatalError("Invalid tag accepted")
      } catch UpdateFailure.invalidRelease {}
    }
    do {
      _ = try release("v2.0.0", prerelease: true)
      fatalError("Prerelease accepted")
    } catch UpdateFailure.invalidRelease {}
    do {
      _ = try release("v2.0.0", asset: "other.zip")
      fatalError("Missing ZIP accepted")
    } catch UpdateFailure.invalidRelease {}
    do {
      try newer!.verify(Data("abc".utf8))
      fatalError("Wrong digest accepted")
    } catch UpdateFailure.corruptDownload {}
    if CommandLine.arguments.count == 2 {
      try await checkRelease(against: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
    print("Update tests passed")
  }

  // Exercise the published ZIP against a disposable copy of a signed build.
  private static func checkRelease(against app: URL) async throws {
    let fm = FileManager.default
    let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { Update.clean(folder) }
    let copy = folder.appendingPathComponent("KlickyHaptics.app")
    try fm.copyItem(at: app, to: copy)
    guard let update = try await Update.latest(installed: "0.0.0") else { fatalError("No release") }
    let candidate = try await update.stage(replacing: copy)
    defer { Update.clean(candidate.deletingLastPathComponent()) }
    let plist = "Contents/Info.plist"
    let before = try Data(contentsOf: copy.appendingPathComponent(plist))
    let after = try Data(contentsOf: candidate.appendingPathComponent(plist))
    try Update.swap(copy, candidate)
    let installed = try Data(contentsOf: copy.appendingPathComponent(plist))
    precondition(installed == after)
    try Update.swap(copy, candidate)
    let restored = try Data(contentsOf: copy.appendingPathComponent(plist))
    precondition(restored == before)
    try Data("modified".utf8).write(
      to: candidate.appendingPathComponent("Contents/Resources/ThirdPartyNotices.txt"))
    do {
      try update.validate(candidate, replacing: copy)
      fatalError("Modified app accepted")
    } catch UpdateFailure.signature {}
    print("Verified GitHub v\(update.version), swap, rollback and tamper rejection")
  }
}
