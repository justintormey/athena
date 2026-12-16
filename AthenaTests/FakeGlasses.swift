import BrilliantKit
import Foundation
import Network
import XCTest

/// Halo glasses that answer like Athena's glasses program, without Bluetooth.
@MainActor
final class FakeGlasses: GlassesTransport {
    let pair = DiscoveredGlasses(id: UUID(), name: "Halo 1A")
    var onEvent: ((GlassesTransportEvent) -> Void)?
    var written: [Data] = []
    var linked = false
    /// READY: protocol 2, the capabilities, the firmware version.
    var ready: [UInt8] = [0x01, 0x0a, 2, 0x1C] + Array("0.8.35".utf8)
    /// Answers a standby request (0x32 with bit2) with "in standby" (0x10).
    var sleepsWhenAsked = true

    func startDiscovery() { onEvent?(.discovered(pair)) }
    func stopDiscovery() {}
    func connect(to id: UUID) {
        guard id == pair.id else { return }
        linked = true
        onEvent?(.linked(.halo))
    }
    func disconnect() { linked = false }
    func drop() {
        linked = false
        onEvent?(.unlinked(nil))
    }
    var maxWriteLength: Int { 182 }
    func writeSpeaker(_ data: Data) async throws {}

    func write(_ data: Data, acknowledged: Bool) async throws {
        guard linked else { throw BrilliantError.notConnected }
        written.append(data)
        if data.count > 4, data[0] == 1, data[1] == 0x32, data[4] & 0b100 != 0, sleepsWhenAsked {
            reply([1, 0x10, 0])
        }
        guard data[0] >= 0x20 else { return }
        let command = String(decoding: data, as: UTF8.self)
        if command.contains("require(") {
            reply(ready)
        } else {
            // "1": the stored program is not this one, so it is uploaded.
            reply(Array((command.contains("print(s==") ? "1\n" : "0\n").utf8))
        }
    }

    func reply(_ bytes: [UInt8]) { onEvent?(.received(Data(bytes))) }

    /// Payloads of the messages of one type, oldest first.
    func payloads(of type: UInt8) -> [[UInt8]] {
        written.filter { $0.count > 3 && $0[0] == 1 && $0[1] == type }.map { Array($0.dropFirst(4)) }
    }
}

/// Just enough of Gemini Live to connect: it confirms the setup and then says nothing.
final class QuietGemini: @unchecked Sendable {
    private let listener: NWListener
    private(set) var port: UInt16 = 0

    init() async throws {
        let parameters = NWParameters.tcp
        let socket = NWProtocolWebSocket.Options()
        socket.autoReplyPing = true
        parameters.defaultProtocolStack.applicationProtocols.insert(socket, at: 0)
        listener = try NWListener(using: parameters, on: .any)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .main)
            Self.receive(on: connection)
        }
        listener.start(queue: .main)
        for _ in 0..<100 where listener.port == nil || listener.port?.rawValue == 0 {
            try await Task.sleep(for: .milliseconds(20))
        }
        port = listener.port?.rawValue ?? 0
    }

    var endpoint: URL { URL(string: "ws://127.0.0.1:\(port)")! }

    func stop() { listener.cancel() }

    private static func receive(on connection: NWConnection) {
        connection.receiveMessage { data, _, _, error in
            if let data, String(decoding: data, as: UTF8.self).contains("\"setup\"") {
                let text = NWProtocolWebSocket.Metadata(opcode: .text)
                let context = NWConnection.ContentContext(identifier: "text", metadata: [text])
                connection.send(content: Data(#"{"setupComplete":{}}"#.utf8), contentContext: context,
                                isComplete: true, completion: .idempotent)
            }
            if error == nil { receive(on: connection) }
        }
    }
}
