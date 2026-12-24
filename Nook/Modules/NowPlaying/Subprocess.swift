import Foundation

enum Subprocess {
    /// Готовый к запуску процесс, который ничего не читает и не пишет в вывод Nook.
    static func make(_ executable: String, _ arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return process
    }

    /// Вывод процесса или `nil`, если он не запустился либо завершился с ошибкой.
    @concurrent
    static func output(of executable: String, _ arguments: [String]) async -> String? {
        let process = make(executable, arguments)
        let pipe = Pipe()
        process.standardOutput = pipe
        do {
            try process.run()
            let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
        } catch {
            return nil
        }
    }
}
