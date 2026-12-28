// Stages a quarantined ZIP only. No privileged install, app mutation or relaunch.
import Foundation
import CryptoKit
import CoreServices
import AppKit
import Darwin
let origin = URL(string: "https://rose-online-kicheol.vercel.app/updates/v1.json")!
let current = "0.2.2"
let archive = "RoseOnline-macOS-arm64.zip"
let base = "https://github.com/BusanTree/rose-online-downloads/releases/download/"
let maximum = 128 * 1024 * 1024
struct Feed: Decodable { let schema: Int; let mac: Release? }
struct Release: Decodable {
    let version, tag, file: String
    let bytes, exeBytes: Int
    let sha256, exeSha256: String
}
func version(_ str: String) -> [Int]? {
    let parts = str.split(separator: ".", omittingEmptySubsequences: false)
    let numbers = parts.compactMap { Int($0) }
    guard parts.count == 3, numbers.count == 3, numbers.allSatisfy({ (0...999999).contains($0) }),
          numbers.map({ String($0) }).joined(separator: ".") == str else { return nil }
    return numbers
}
func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
func allowed(_ item: Release, _ floor: String) -> Bool {
    guard let a = version(current), let b = version(floor), let c = version(item.version),
          a.lexicographicallyPrecedes(c), b.lexicographicallyPrecedes(c),
          item.tag == "mac-v" + item.version, item.file == archive,
          (1...maximum).contains(item.bytes), (1...maximum).contains(item.exeBytes) else { return false }
    return [item.sha256, item.exeSha256].allSatisfy { value in
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
}
final class Download: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    let limit: Int, release: Bool
    let done = DispatchSemaphore(value: 0)
    var redirected = false, ok = false, data = Data(), failed = false
    init(_ limit: Int, _ release: Bool) { self.limit = limit; self.release = release; super.init() }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard release, !redirected, let url = request.url, url.scheme == "https", url.port == nil,
              url.host == "release-assets.githubusercontent.com", url.user == nil, url.password == nil
        else { completionHandler(nil); return }
        redirected = true; completionHandler(request)
    }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let valid = (response as? HTTPURLResponse)?.statusCode == 200 && response.expectedContentLength <= Int64(limit)
        completionHandler(valid ? .allow : .cancel)
    }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
        guard chunk.count <= limit - data.count else { failed = true; dataTask.cancel(); return }
        data.append(chunk)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        ok = !failed && error == nil && (task.response as? HTTPURLResponse)?.statusCode == 200; done.signal()
    }
    func get(_ url: URL) -> Data? {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil; config.urlCredentialStorage = nil; config.urlCache = nil
        config.timeoutIntervalForRequest = release ? 15 : 4; config.timeoutIntervalForResource = release ? 80 : 6
        let queue = OperationQueue(); queue.maxConcurrentOperationCount = 1
        let session = URLSession(configuration: config, delegate: self, delegateQueue: queue)
        defer { session.invalidateAndCancel() }
        session.dataTask(with: url).resume()
        guard done.wait(timeout: .now() + (release ? 85 : 8)) == .success, ok else { return nil }
        return data
    }
}
// Hash only a fixed member via stdout, never extract archive entries onto the filesystem.
func checkMember(_ url: URL, _ item: Release) throws -> Bool {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
    p.arguments = ["-p", url.path, "RoseOnline.app/Contents/MacOS/RoseOnline"]
    p.environment = ["PATH":"/usr/bin:/bin", "LC_ALL":"C"]
    p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
    try p.run()
    var h = SHA256(), n = 0
    while true {
        let chunk = out.fileHandleForReading.readData(ofLength: 65536)
        if chunk.isEmpty { break }
        guard chunk.count <= item.exeBytes - n else { p.terminate(); return false }
        n += chunk.count; h.update(data: chunk)
    }
    p.waitUntilExit()
    let result = h.finalize().map { String(format: "%02x", $0) }.joined()
    return p.terminationStatus == 0 && n == item.exeBytes && result == item.exeSha256
}
func stage() throws {
    guard let json = Download(16384, false).get(origin) else { return }
    let feed = try JSONDecoder().decode(Feed.self, from: json)
    guard feed.schema == 1, let item = feed.mac, allowed(item, current) else { return }
    let fm = FileManager.default
    let parent = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    let dir = parent.appendingPathComponent("RoseOnline-VerifiedUpdates", isDirectory: true)
    try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    guard dir.resolvingSymlinksInPath().standardizedFileURL == dir.standardizedFileURL else { return }
    let lock = dir.appendingPathComponent("check.lock")
    let fd = open(lock.path, O_CREAT | O_RDWR | O_NOFOLLOW, 0o600)
    guard fd >= 0 else { return }; defer { close(fd) }
    guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { return }
    let state = dir.appendingPathComponent("last-verified")
    var floor = current
    if fm.fileExists(atPath: state.path) { floor = try String(contentsOf: state, encoding: .utf8) }
    guard allowed(item, floor), let url = URL(string: base + item.tag + "/" + archive) else { return }
    let dest = dir.appendingPathComponent(item.tag + "-" + archive)
    guard !fm.fileExists(atPath: dest.path), let data = Download(item.bytes, true).get(url),
          data.count == item.bytes, digest(data) == item.sha256 else { return }
    var tmp = dir.appendingPathComponent(UUID().uuidString + ".download")
    try data.write(to: tmp, options: .withoutOverwriting)
    defer { try? fm.removeItem(at: tmp) }
    let quarantine: [String: Any] = [kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload,
                                    kLSQuarantineOriginURLKey as String: origin,
                                    kLSQuarantineDataURLKey as String: url]
    var values = URLResourceValues()
    values.quarantineProperties = quarantine
    try tmp.setResourceValues(values)
    let disk = URL(fileURLWithPath: tmp.path)
    guard try disk.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties != nil,
          try digest(Data(contentsOf: disk, options: .mappedIfSafe)) == item.sha256,
          try checkMember(tmp, item) else { return }
    try fm.moveItem(at: tmp, to: dest)
    try item.version.write(to: state, atomically: true, encoding: .utf8)
    NSWorkspace.shared.activateFileViewerSelecting([dest])
}
func testPolicy() {
    let h = String(repeating:"a", count:64)
    func sample(_ v: String, _ name: String = archive) -> Release {
        Release(version:v, tag:"mac-v" + v, file:name, bytes:1, exeBytes:1, sha256:h, exeSha256:h)
    }
    precondition(allowed(sample("0.2.10"), "0.2.9"))
    for bad in ["0.2.2", "0.2.1", "0.2.03", "0.2.3-rc", "0.2.3/../x", "0.2.-1"] {
        precondition(!allowed(sample(bad), current))
    }
    precondition(!allowed(sample("0.2.3"), "0.2.4"))
    precondition(!allowed(sample("0.2.3", "../other.zip"), current))
    precondition(digest(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    print("Update policy OK; network not used")
}
if CommandLine.arguments.dropFirst().first == "--self-test" { testPolicy() }
else if CommandLine.arguments.count == 1 { try? stage() }
