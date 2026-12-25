import Darwin
import Foundation
import SageBarCore

/// Reads limits through the installed `agy` CLI, which manages its own sign-in.
enum AntigravityClient {
    private static let timeoutSeconds: TimeInterval = 25
    private static let maximumOutputBytes = 2_000_000

    static func executable() -> URL? {
        let candidates = [
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/agy").path,
            "/opt/homebrew/bin/agy", "/usr/local/bin/agy"
        ]
        return candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }).map(URL.init(fileURLWithPath:))
    }

    static func fetch() throws -> UsageSnapshot {
        guard let executable = executable() else { throw UsageError.antigravityMissing }
        return try UsageParser.antigravity(readUsage(from: executable))
    }

    private static func readUsage(from executable: URL) throws -> Data {
        let process = Process()
        let output = Pipe()
        defer { try? output.fileHandleForReading.close() }
        process.executableURL = executable
        // Otherwise every run leaves a new log file in the CLI's data folder, which it doesn't clean up.
        process.arguments = ["--log-file", "/dev/null", "usage", "--json"]
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        do { try process.run() } catch { throw UsageError.antigravityUnavailable }
        defer { stop(process) }
        return try readToEnd(of: output, from: process, deadline: deadline)
    }

    private static func readToEnd(of output: Pipe, from process: Process, deadline: Date) throws -> Data {
        var received = Data()
        var bytes = [UInt8](repeating: 0, count: 16_384)
        var descriptor = pollfd(fd: output.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
        while Date() < deadline {
            // Checked before polling, so an empty poll afterwards means nothing the CLI wrote is left to read.
            let exited = !process.isRunning
            let ready = poll(&descriptor, 1, 250)
            if ready < 0 {
                if errno == EINTR { continue }
                throw UsageError.antigravityUnavailable
            }
            if ready == 0 {
                if exited { return received }
                continue
            }
            let count = read(descriptor.fd, &bytes, bytes.count)
            if count < 0 {
                if errno == EINTR { continue }
                throw UsageError.antigravityUnavailable
            }
            if count == 0 { return received }
            received.append(contentsOf: bytes.prefix(count))
            guard received.count < maximumOutputBytes else { throw UsageError.antigravityUnavailable }
        }
        throw UsageError.antigravityTimedOut
    }

    private static func stop(_ process: Process) {
        if process.isRunning { process.terminate() }
        for _ in 0..<10 where process.isRunning { Thread.sleep(forTimeInterval: 0.05) }
        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        process.waitUntilExit()
    }
}
