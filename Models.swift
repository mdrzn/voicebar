import CryptoKit
import Foundation

struct Asset {
  let name: String
  let size: Int
  let hash: String
  func check(_ bytes: Data) throws {
    guard bytes.count == size else { throw DownloadError.integrity }
    let digest: [UInt8]
    if hash.count == 64 {
      digest = Array(SHA256.hash(data: bytes))
    } else {
      // Non-LFS files are identified by Git blob object ID in Hub metadata.
      digest = Array(Insecure.SHA1.hash(data: Data("blob \(size)\0".utf8) + bytes))
    }
    guard digest.map({ String(format: "%02x", $0) }).joined() == hash else {
      throw DownloadError.integrity
    }
  }
}

enum DownloadError: Error { case access, integrity, network }

enum Pack: String, CaseIterable {
  case it, multilingual
  var repo: String { "gradium/phonon-40m-" + rawValue }
  var page: URL { URL(string: "https://huggingface.co/" + repo)! }
  var title: String { self == .it ? "Phonon 40M · IT" : "Phonon 40M · Multilingual" }
  var languages: [String] { self == .it ? ["it"] : ["en", "fr", "de", "es", "pt"] }
  var manifest: (revision: String, files: [Asset]) {
    switch self {
    case .it:
      return (
        "8dee8696bdeb7e7df54792e656e9ae7c00ad1ea9",
        [
          Asset(name: "config.json", size: 4241, hash: "5a1a85eea733a54eb08159b64bdd7a71ef3be6ea"),
          Asset(
            name: "default-voice.safetensors", size: 256136,
            hash: "008eb371f8ffba5d539f86bc8d802f0edc285f8b61be6d8d7cb0a585346bb107"),
          Asset(
            name: "model.q8.gguf", size: 74_553_568,
            hash: "1d20a3c3d5443f2aa8f0cd60a1f02d9ed8f52f37ee09d0d0e969139718937dcb"),
          Asset(
            name: "tokenizer.json", size: 278330, hash: "645f1937d2ebdf488f86a52eb7b2816b32025aab"),
          Asset(
            name: "tokenizer.model", size: 65771,
            hash: "323a98c770a631a64def0b44b87078ccbe2c1d816d3e0bc4a51d509fc4d862e6"),
        ]
      )
    case .multilingual:
      return (
        "6cd789ef4d045ecaaf164e8c49483f90f7346c48",
        [
          Asset(name: "config.json", size: 4674, hash: "5ddd955511e851a1f8c744ac23b69eb6000565d5"),
          Asset(
            name: "default-voice.safetensors", size: 256136,
            hash: "dc537478eaadc1a5257fcda2e3501ab81e14c111a5d95a5838f350db2afd0f1a"),
          Asset(
            name: "model.q8.gguf", size: 74_553_568,
            hash: "96fa067813244e0c6c5997b98ec2596b65ec8574b14916b48e97db056ff97e27"),
          Asset(
            name: "tokenizer.json", size: 277749, hash: "e2d7bebf27916234f26883ad8e55c5219d0ae148"),
          Asset(
            name: "tokenizer.model", size: 65303,
            hash: "6ff32b815a8325c2989b1b140794cb18ec4ffabda8fc80df955fa336cd58b162"),
        ]
      )
    }
  }
  func folder(_ root: URL) -> URL {
    root.appendingPathComponent(repo.split(separator: "/").last!.description)
  }
  func installed(_ root: URL) -> Bool {
    let path = folder(root)
    return (try? String(contentsOf: path.appendingPathComponent(".revision"), encoding: .utf8))
      == manifest.revision
      && manifest.files.allSatisfy {
        let size = try? path.appendingPathComponent($0.name).resourceValues(forKeys: [.fileSizeKey])
          .fileSize
        return size == $0.size
      }
  }
  func managed(_ root: URL) -> Bool {
    let path = folder(root)
    return (try? path.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false
      && FileManager.default.fileExists(atPath: path.appendingPathComponent(".revision").path)
  }
  func remove(_ root: URL) throws {
    let path = folder(root)
    guard managed(root),
      (try? path.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false
    else { throw DownloadError.integrity }
    try FileManager.default.trashItem(at: path, resultingItemURL: nil)
  }
  func install(root: URL, fetch: (URL) async throws -> Data, progress: (Int) async -> Void)
    async throws
  {
    let fm = FileManager.default
    let staging = root.appendingPathComponent(".partial-" + UUID().uuidString)
    try fm.createDirectory(
      at: staging, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: staging) }
    for (index, file) in manifest.files.enumerated() {
      try Task.checkCancellation()
      await progress(index)
      let url = page.appendingPathComponent("resolve/" + manifest.revision + "/" + file.name)
      let data = try await fetch(url)
      try file.check(data)
      try data.write(to: staging.appendingPathComponent(file.name))
    }
    try Task.checkCancellation()
    try manifest.revision.write(
      to: staging.appendingPathComponent(".revision"), atomically: true, encoding: .utf8)
    try fm.moveItem(at: staging, to: folder(root))
  }
}

final class Hub: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    guard request.url?.scheme == "https" else {
      completionHandler(nil)
      return
    }
    var next = request
    next.setValue(nil, forHTTPHeaderField: "Authorization")
    if request.url?.host == "huggingface.co", request.url?.port ?? 443 == 443 {
      next.setValue(
        task.originalRequest?.value(forHTTPHeaderField: "Authorization"),
        forHTTPHeaderField: "Authorization")
    }
    completionHandler(next)
  }
  func fetch(_ url: URL, token: String, session: URLSession) async throws -> Data {
    guard url.host == "huggingface.co", url.scheme == "https", url.port == nil else {
      throw DownloadError.network
    }
    var request = URLRequest(url: url)
    if !token.isEmpty { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    let (data, res) = try await session.data(for: request, delegate: self)
    guard let http = res as? HTTPURLResponse else { throw DownloadError.network }
    if [401, 403].contains(http.statusCode) { throw DownloadError.access }
    guard http.statusCode == 200 else { throw DownloadError.network }
    return data
  }
}
