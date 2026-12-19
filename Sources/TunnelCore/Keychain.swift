import Foundation
import Security

public struct KeychainStore {
    public let service: String
    public init(service: String = "foo.suzuki.TunnelBar") { self.service = service }
    func query(_ id: UUID, _ kind: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service, kSecAttrAccount as String: "\(id.uuidString).\(kind)"]
    }
    public func read(_ id: UUID, _ kind: String) throws -> String? {
        var q = query(id, kind)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let d = item as? Data, let s = String(data: d, encoding: .utf8) else { throw Failure(status: status) }
        return s
    }
    public func save(_ value: String, id: UUID, kind: String) throws {
        let q = query(id, kind)
        let data = Data(value.utf8)
        let status = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var add = q
            add[kSecValueData as String] = data
            let result = SecItemAdd(add as CFDictionary, nil)
            guard result == errSecSuccess else { throw Failure(status: result) }
        } else if status != errSecSuccess { throw Failure(status: status) }
    }
    public func remove(_ id: UUID, _ kind: String) throws {
        let status = SecItemDelete(query(id, kind) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
    public struct Failure: LocalizedError {
        public let status: OSStatus
        public var errorDescription: String? { "Keychain error (\(status))." }
    }
}
