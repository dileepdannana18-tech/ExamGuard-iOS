import Foundation
import ExamCore
import Security
import CryptoKit

struct APIError: LocalizedError { let status: Int; let message: String; let conflict: Attempt?; var errorDescription: String? { message } }
struct API {
    let base: URL; var token: String? = nil
    static func endpoint(_ input: String) -> URL? {
        guard var c = URLComponents(string: input.trimmingCharacters(in: .whitespacesAndNewlines)), let host = c.host, c.user == nil, c.password == nil, c.query == nil, c.fragment == nil else { return nil }
        if c.scheme == "http" {
            let p = host.split(separator: ".").compactMap { Int($0) }
            let privateIP = p.count == 4 && p.allSatisfy { (0...255).contains($0) } && (p[0] == 10 || p[0] == 127 || (p[0] == 192 && p[1] == 168) || (p[0] == 172 && (16...31).contains(p[1])))
            guard privateIP || host == "localhost" || host.hasSuffix(".local") else { return nil }
        } else if c.scheme != "https" { return nil }
        if !c.path.hasSuffix("/") { c.path += "/" }; return c.url
    }
    struct Empty: Encodable {}
    private struct ErrorBody: Decodable { let detail: String?; let attempt: Attempt? }
    func get<T: Decodable>(_ path: String) async throws -> T { try await send(path, method: "GET", body: Optional<Empty>.none) }
    func post<T: Decodable, B: Encodable>(_ path: String, _ body: B) async throws -> T { try await send(path, method: "POST", body: body) }
    private func send<T: Decodable, B: Encodable>(_ path: String, method: String, body: B?) async throws -> T {
        guard let url = URL(string: path, relativeTo: base)?.absoluteURL, url.host == base.host else { throw URLError(.badURL) }
        var request = URLRequest(url: url, timeoutInterval: 8); request.httpMethod = method; request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue("Token \(token)", forHTTPHeaderField: "Authorization") }
        if let body { let e = JSONEncoder(); e.keyEncodingStrategy = .convertToSnakeCase; request.httpBody = try e.encode(body); request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await URLSession.shared.data(for: request)
        let decoder = JSONDecoder(); decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200...299).contains(http.statusCode) else { let error = try? decoder.decode(ErrorBody.self, from: data); throw APIError(status: http.statusCode, message: error?.detail ?? "HTTP \(http.statusCode)", conflict: error?.attempt) }
        return try decoder.decode(T.self, from: data)
    }
}
struct SavedSession: Codable { let endpoint: URL; let session: Session }
enum Vault {
    static let query: [String: Any] = [kSecClass as String:kSecClassGenericPassword, kSecAttrService as String:"ExamGuard", kSecAttrAccount as String:"session"]
    static func save(_ value: SavedSession) throws {
        let data = try JSONEncoder().encode(value); clear(); var q = query; q[kSecValueData as String] = data; q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(q as CFDictionary, nil); guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
    static func load() -> SavedSession? { var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne; var result: CFTypeRef?; guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }; return try? JSONDecoder().decode(SavedSession.self, from: data) }
    static func clear() { SecItemDelete(query as CFDictionary) }
}
struct DraftStore {
    let url: URL
    init(_ saved: SavedSession) {
        let key = SHA256.hash(data: Data("\(saved.endpoint.absoluteString)|\(saved.session.username)".utf8)).map { String(format: "%02x", $0) }.joined()
        url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("ExamGuard", isDirectory: true).appendingPathComponent(key + ".json")
    }
    func load() -> Draft? { guard let data = try? Data(contentsOf: url) else { return nil }; return try? JSONDecoder().decode(Draft.self, from: data) }
    func save(_ draft: Draft) throws { try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try JSONEncoder().encode(draft).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]); var file = url; var values = URLResourceValues(); values.isExcludedFromBackup = true; try? file.setResourceValues(values) }
}
