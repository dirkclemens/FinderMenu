import Foundation

/// What a program printed and how it ended.
struct ProcessOutput {
    let status: Int32
    let standardOutput: String
}

/// Runs a program, waits for it and returns its output. Error output is discarded.
///
/// `environment` is added to the environment of the tests.
func runProcess(_ executable: String, _ arguments: [String] = [], environment: [String: String] = [:]) throws -> ProcessOutput {
    let process = Process()
    process.executableURL = URL(filePath: executable)
    process.arguments = arguments
    process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return ProcessOutput(status: process.terminationStatus, standardOutput: String(decoding: data, as: UTF8.self))
}
