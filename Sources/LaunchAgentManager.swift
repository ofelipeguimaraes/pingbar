import Foundation

struct LaunchAgentManager {
    /// The agent label follows the bundle identifier, so this fork never collides with the original.
    static var label: String {
        Bundle.main.bundleIdentifier ?? "net.felipeguimaraes.pingbar"
    }

    static func setLaunchAtLogin(enabled: Bool) {
        let fileManager = FileManager.default
        let homeDir = fileManager.homeDirectoryForCurrentUser as NSURL
        guard let agentDir = homeDir.appendingPathComponent("Library/LaunchAgents") else { return }
        let agentPlist = agentDir.appendingPathComponent("\(label).plist")
        guard let appPath = Bundle.main.executablePath, Bundle.main.bundleIdentifier != nil else { return }
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [appPath],
            "RunAtLoad": true,
            // Restart after a crash, but not after Quit.
            "KeepAlive": ["SuccessfulExit": false],
            "ProcessType": "Interactive",
        ]
        if enabled {
            try? fileManager.createDirectory(at: agentDir, withIntermediateDirectories: true)
            let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            if let data, (try? Data(contentsOf: agentPlist)) != data {
                try? data.write(to: agentPlist)
            }
        } else {
            try? fileManager.removeItem(at: agentPlist)
        }
    }
}
