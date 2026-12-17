import Darwin
import Foundation
import TiriCore

extension TerminalController {
    /// The options an agent was typed with at this shell's prompt, for after a reboot. Nothing for one on a
    /// server: what's known of its command line is only its start.
    func typedFlags(of agent: String) -> String? {
        guard !isOnServer, let process = foregroundPID,
              let arguments = AgentFlags.arguments(of: Self.commandLine(of: process), agent: agent) else { return nil }
        let flags = AgentFlags.worthKeeping(arguments, agent: agent)
        return flags.isEmpty ? nil : flags
    }

    /// All that a process was started with, without the environment that follows it.
    private static func commandLine(of process: pid_t) -> [String] {
        var request = [CTL_KERN, KERN_PROCARGS2, process]
        var size = 0
        guard sysctl(&request, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [] }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&request, 3, &buffer, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [] }
        let count = buffer.withUnsafeBytes { Int($0.loadUnaligned(as: Int32.self)) }
        // The executable's path, zeros to fill it out, then the arguments, each ended by one zero.
        var rest = buffer[MemoryLayout<Int32>.size..<size].drop { $0 != 0 }.drop { $0 == 0 }
        var arguments: [String] = []
        while arguments.count < count, !rest.isEmpty {
            let argument = rest.prefix { $0 != 0 }
            arguments.append(String(decoding: argument, as: UTF8.self))
            rest = rest.dropFirst(argument.count + 1)
        }
        return arguments
    }
}
