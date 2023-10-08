import CryptoKit
import Darwin
import Foundation
import Security
import Synchronization

enum PairingError: LocalizedError, Equatable {
    case invalidInvitation, rejected(Int), invalidResponse, keychain
    case timedOut, unreachable, fingerprintMismatch, certificateRejected, secureConnectionFailed, connectionFailed

    init(summarizing error: any Error) {
        if let pairingError = error as? Self {
            self = pairingError
            return
        }
        switch (error as? URLError)?.code {
        case .timedOut:
            self = .timedOut
        case .cannotFindHost, .cannotConnectToHost, .networkConnectionLost, .dnsLookupFailed, .notConnectedToInternet:
            self = .unreachable
        case .serverCertificateHasBadDate, .serverCertificateUntrusted, .serverCertificateHasUnknownRoot,
             .serverCertificateNotYetValid:
            self = .certificateRejected
        case .secureConnectionFailed, .clientCertificateRejected, .clientCertificateRequired,
             .appTransportSecurityRequiresSecureConnection:
            self = .secureConnectionFailed
        default:
            self = .connectionFailed
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidInvitation: "The invitation is invalid."
        case .rejected(401): "This invitation may have expired or already been used. Create a new QR code on your Mac and scan it again."
        case .rejected(let status): "The receiver rejected the pairing (HTTP \(status))."
        case .invalidResponse: "The receiver returned an invalid pairing response."
        case .keychain: "Could not access the pairing in Keychain."
        case .timedOut: "The Mac did not respond in time. Check that the receiver is running and try again."
        case .unreachable: "Could not reach the Mac. Check Wi-Fi and Octopus’s Local Network access."
        case .fingerprintMismatch: "The Mac’s certificate does not match the invitation. Get a new invitation from your receiver."
        case .certificateRejected: "Could not verify the Mac’s certificate. Check the receiver’s certificate and the device clocks."
        case .secureConnectionFailed: "Could not establish a secure connection to the Mac."
        case .connectionFailed: "Could not connect to the Mac. Check that the receiver is running and try again."
        }
    }
}

struct Receiver: Codable, Equatable {
    let origin: URL
    let fingerprint: String
    let stream: UUID
    let token: String
    // Missing on legacy credentials, which must have matching sync state to resume.
    var needsInitialState: Bool? = nil
    // Local to the pairing. Older credentials have no saved pause.
    var exportPaused: Bool? = nil
}

struct PairingInvitation: Decodable {
    let version: Int
    let url: String
    let fingerprint: String
    let invitation: String

    func validatedOrigin() throws -> URL {
        guard version == 0, Self.isCredential(invitation),
              fingerprint.utf8.count == 64,
              fingerprint.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
              let parts = URLComponents(string: url), parts.scheme == "https",
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              parts.percentEncodedPath.isEmpty, let port = parts.port, (1...65535).contains(port),
              let host = parts.host, Self.isIPLiteral(host), let origin = parts.url else {
            throw PairingError.invalidInvitation
        }
        return origin
    }

    static func isCredential(_ value: String) -> Bool {
        guard value.utf8.count == 43, value.utf8.allSatisfy({
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }) else { return false }
        let base64 = value.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/") + "="
        guard let bytes = Data(base64Encoded: base64), bytes.count == 32 else { return false }
        return bytes.base64EncodedString() == base64
    }

    private static func isIPLiteral(_ value: String) -> Bool {
        var ipv4 = in_addr()
        if inet_pton(AF_INET, value, &ipv4) == 1 { return true }
        var ipv6 = in6_addr()
        let host = value.hasPrefix("[") && value.hasSuffix("]") ? String(value.dropFirst().dropLast()) : value
        return inet_pton(AF_INET6, host, &ipv6) == 1
    }
}

private final class PinnedReceiver: NSObject, URLSessionTaskDelegate {
    let fingerprint: String
    private let trustFailure = Mutex<PairingError?>(nil)

    var rejectedTrust: PairingError? { trustFailure.withLock { $0 } }

    init(fingerprint: String) {
        self.fingerprint = fingerprint
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust,
              let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first else {
            trustFailure.withLock { $0 = .secureConnectionFailed }
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        let digest = SHA256.hash(data: SecCertificateCopyData(leaf) as Data)
            .map { String(format: "%02x", $0) }.joined()
        guard digest == fingerprint else {
            trustFailure.withLock { $0 = .fingerprintMismatch }
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        guard SecTrustSetAnchorCertificates(trust, [leaf] as CFArray) == errSecSuccess,
              SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess,
              SecTrustEvaluateWithError(trust, nil) else {
            trustFailure.withLock { $0 = .certificateRejected }
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct ReceiverHTTP {
    let origin: URL
    let fingerprint: String

    func request(path: String, credential: String) -> URLRequest {
        var request = URLRequest(url: origin.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("Bearer \(credential)", forHTTPHeaderField: "Authorization")
        return request
    }

    func send(_ request: URLRequest, waitsForConnectivity: Bool = false) async throws -> (Data, URLResponse) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        configuration.waitsForConnectivity = waitsForConnectivity
        configuration.tlsMinimumSupportedProtocolVersion = .TLSv13
        let delegate = PinnedReceiver(fingerprint: fingerprint)
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        do {
            return try await session.data(for: request)
        } catch {
            // URLSession can report a cancelled challenge as a generic cancellation.
            throw delegate.rejectedTrust ?? error
        }
    }
}

struct ReceiverPairing {
    private struct Response: Decodable {
        let version: Int
        let stream: UUID
        let token: String
    }

    func pair(_ invitation: PairingInvitation) async throws -> Receiver {
        let origin = try invitation.validatedOrigin()
        let http = ReceiverHTTP(origin: origin, fingerprint: invitation.fingerprint)
        let request = http.request(path: "v0/pair", credential: invitation.invitation)
        let (data, urlResponse) = try await http.send(request, waitsForConnectivity: true)
        guard let response = urlResponse as? HTTPURLResponse else { throw PairingError.invalidResponse }
        guard response.statusCode == 201 else { throw PairingError.rejected(response.statusCode) }
        guard data.count <= 4096, let result = try? JSONDecoder().decode(Response.self, from: data),
              result.version == 0, PairingInvitation.isCredential(result.token) else {
            throw PairingError.invalidResponse
        }
        return Receiver(origin: origin, fingerprint: invitation.fingerprint,
                        stream: result.stream, token: result.token)
    }
}

struct ReceiverKeychain {
    private var key: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "org.octolab.octopus",
         kSecAttrAccount as String: "indexit-receiver-v0"]
    }

    func read() throws -> Receiver? {
        var query = key
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data,
              let receiver = try? JSONDecoder().decode(Receiver.self, from: data) else {
            throw PairingError.keychain
        }
        return receiver
    }

    func save(_ receiver: Receiver) throws {
        let data = try JSONEncoder().encode(receiver)
        let attributes: [String: Any] = [kSecValueData as String: data]
        let updated = SecItemUpdate(key as CFDictionary, attributes as CFDictionary)
        if updated == errSecSuccess { return }
        guard updated == errSecItemNotFound else { throw PairingError.keychain }
        var item = key
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw PairingError.keychain }
    }

    func forget() throws {
        let status = SecItemDelete(key as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw PairingError.keychain }
    }
}
