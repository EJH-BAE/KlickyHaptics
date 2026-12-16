import CryptoKit
import Foundation
import Security

enum UpdateFailure: LocalizedError {
  case invalidRelease, corruptDownload, signature, install, restore
  var errorDescription: String? {
    switch self {
    case .invalidRelease: return "GitHub 정식 릴리스와 배포 파일을 확인할 수 없습니다."
    case .corruptDownload: return "다운로드한 파일이 GitHub 배포본과 일치하지 않습니다."
    case .signature: return "버전 또는 앱 서명이 일치하지 않아 설치를 중단했습니다."
    case .install: return "앱을 교체할 수 없습니다. 응용 프로그램 폴더에서 다시 시도하세요."
    case .restore: return "이전 앱을 복구하지 못했습니다. GitHub에서 다시 설치하세요."
    }
  }
}

struct Update {
  static let assetName = "KlickyHaptics-arm64.zip"
  let version: String
  private let size: Int
  private let digest: String
  var url: URL {
    URL(
      string:
        "https://github.com/EJH-BAE/KlickyHaptics/releases/download/v\(version)/\(Self.assetName)")!
  }

  private struct Release: Decodable {
    struct Asset: Decodable {
      let name: String
      let size: Int
      let digest: String?
    }
    let tagName: String
    let draft, prerelease: Bool
    let assets: [Asset]
  }

  private static func components(_ value: String) throws -> [Int] {
    let parts = value.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3 else { throw UpdateFailure.invalidRelease }
    return try parts.map {
      guard let n = Int($0), n >= 0, String(n) == $0 else { throw UpdateFailure.invalidRelease }
      return n
    }
  }

  static func parse(_ data: Data, installed: String) throws -> Self? {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let release = try decoder.decode(Release.self, from: data)
    guard !release.draft, !release.prerelease, release.tagName.hasPrefix("v") else {
      throw UpdateFailure.invalidRelease
    }
    let version = String(release.tagName.dropFirst())
    guard try components(installed).lexicographicallyPrecedes(components(version)) else {
      return nil
    }
    guard let asset = release.assets.first(where: { $0.name == assetName }),
      (1...32_000_000).contains(asset.size), let digest = asset.digest,
      digest.hasPrefix("sha256:"), digest.count == 71,
      digest.dropFirst(7).allSatisfy({ $0.isHexDigit })
    else { throw UpdateFailure.invalidRelease }
    return Self(version: version, size: asset.size, digest: digest.lowercased())
  }

  private static let session = URLSession(configuration: .ephemeral)

  static func latest(installed: String) async throws -> Self? {
    let url = URL(string: "https://api.github.com/repos/EJH-BAE/KlickyHaptics/releases/latest")!
    var request = URLRequest(
      url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    request.setValue("KlickyHaptics", forHTTPHeaderField: "User-Agent")
    let (data, response) = try await session.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
      throw UpdateFailure.invalidRelease
    }
    return try parse(data, installed: installed)
  }

  func verify(_ data: Data) throws {
    guard data.count == size,
      "sha256:" + SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == digest
    else { throw UpdateFailure.corruptDownload }
  }

  func download() async throws -> URL {
    let (file, response) = try await Self.session.download(from: url)
    guard (response as? HTTPURLResponse)?.statusCode == 200, response.url?.scheme == "https",
      try file.resourceValues(forKeys: [.fileSizeKey]).fileSize == size
    else { throw UpdateFailure.corruptDownload }
    try verify(Data(contentsOf: file))
    return file
  }

  func validate(_ candidate: URL, replacing app: URL) throws {
    var original: SecStaticCode?
    var replacement: SecStaticCode?
    var requirement: SecRequirement?
    let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures)
    guard SecStaticCodeCreateWithPath(app as CFURL, [], &original) == errSecSuccess,
      let original, SecStaticCodeCheckValidity(original, [], nil) == errSecSuccess,
      SecCodeCopyDesignatedRequirement(original, [], &requirement) == errSecSuccess,
      let requirement,
      SecStaticCodeCreateWithPath(candidate as CFURL, [], &replacement) == errSecSuccess,
      let replacement,
      SecStaticCodeCheckValidity(replacement, flags, requirement) == errSecSuccess,
      let bundle = Bundle(url: candidate),
      bundle.bundleIdentifier == "io.github.ejh-bae.KlickyHaptics",
      bundle.infoDictionary?["CFBundleShortVersionString"] as? String == version
    else { throw UpdateFailure.signature }
  }

  // Keep both bundles on the same volume so the swap and a possible rollback are atomic.
  func stage(replacing app: URL) async throws -> URL {
    let archive = try await download()
    let folder = try FileManager.default.url(
      for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
    do {
      let unpack = Process()
      unpack.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
      unpack.arguments = ["-x", "-k", "--qtn", archive.path, folder.path]
      try unpack.run()
      unpack.waitUntilExit()
      guard unpack.terminationStatus == 0 else { throw UpdateFailure.corruptDownload }
      let candidate = folder.appendingPathComponent("KlickyHaptics.app")
      try validate(candidate, replacing: app)
      return candidate
    } catch {
      Self.clean(folder)
      throw error
    }
  }

  static func swap(_ first: URL, _ second: URL) throws {
    guard renamex_np(first.path, second.path, UInt32(RENAME_SWAP)) == 0 else {
      throw UpdateFailure.install
    }
  }

  static func clean(_ folder: URL) {
    do { try FileManager.default.removeItem(at: folder) } catch {
      NSLog("Update cleanup failed: %@", error.localizedDescription)
    }
  }
}
