import Foundation

final class Fixture: URLProtocol {
  static var folder: URL!
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    let url = request.url!
    precondition(
      url.host == "huggingface.co"
        && url.path.contains("/resolve/" + Pack.it.manifest.revision + "/"))
    precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture")
    let data = try! Data(contentsOf: Self.folder.appendingPathComponent(url.lastPathComponent))
    client?.urlProtocol(
      self,
      didReceive: HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!,
      cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: data)
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}
@main struct ModelTests {
  static func main() async throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: root) }
    let pack = Pack.it
    precondition(
      Pack.multilingual.languages.count == 5 && !Pack.multilingual.languages.contains("it"))
    for model in Pack.allCases {
      precondition(model.manifest.files.count == 5)
      precondition(model.manifest.files.reduce(0) { $0 + $1.size } < 76_000_000)
    }
    let hub = Hub()
    let session = URLSession(configuration: .ephemeral)
    defer { session.invalidateAndCancel() }
    let url = pack.page.appendingPathComponent("resolve/" + pack.manifest.revision + "/config.json")
    var req = URLRequest(url: url)
    req.setValue("Bearer example", forHTTPHeaderField: "Authorization")
    let task = session.dataTask(with: req)
    let response = HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: nil)!
    req.url = URL(string: "https://cdn.example.org/signed")
    hub.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: req) {
      precondition($0 != nil && $0?.value(forHTTPHeaderField: "Authorization") == nil)
    }
    do {
      try await pack.install(
        root: root, fetch: { _ in Data(repeating: 0, count: 4241) }, progress: { _ in })
      fatalError("Corrupt model accepted")
    } catch DownloadError.integrity {}
    let remaining = try fm.contentsOfDirectory(atPath: root.path)
    precondition(remaining.isEmpty)
    do {
      try await pack.install(
        root: root, fetch: { _ in throw CancellationError() }, progress: { _ in })
      fatalError()
    } catch is CancellationError {}
    precondition(!pack.installed(root))
    print("Catalog, redirect, corruption and cancellation checks passed")
    if CommandLine.arguments.count == 2 {
      let fixture = URL(fileURLWithPath: CommandLine.arguments[1])
      Fixture.folder = fixture
      let config = URLSessionConfiguration.ephemeral
      config.protocolClasses = [Fixture.self]
      let mock = URLSession(configuration: config)
      defer { mock.invalidateAndCancel() }
      try await pack.install(
        root: root, fetch: { try await hub.fetch($0, token: "fixture", session: mock) },
        progress: { _ in })
      precondition(pack.installed(root))
      precondition(!Pack.multilingual.installed(root))
      print("All five Italian files verified and installed offline")
      do {
        _ = try await hub.fetch(url, token: "", session: session)
        print("Public metadata returned")
      } catch DownloadError.access { print("Access restriction correctly detected") }
    }
  }
}
