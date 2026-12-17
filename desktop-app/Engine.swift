import Foundation

struct GeneratedDesign: Sendable {
    let project: String
    let category: String
    let style: [String: String]
    let pattern: [String: String]
    let colors: [String: String]
    let typography: [String: String]
    let keyEffects: String
    let motionSnippet: [String: String]
    let antiPatterns: String
    let colorMode: String
    let previewURL: URL
    let markdown: String
    let json: String

    // Keep the files available as long as the corresponding design is in use.
    fileprivate let workspace: TemporaryFolder
}

struct GuidelineResult: Identifiable, Sendable {
    let id: Int
    let title: String
    let fields: [String: String]
}

enum LocalEngine {
    /// Run on a background task. The bundled Python command blocks until it finishes.
    static func generate(
        query: String, project: String, density: Int?, motion: Int?, variance: Int?
    ) throws -> GeneratedDesign {
        try validateQuery(query)
        let workspace = try makeWorkspace()
        var arguments = [
            "--design-system", "--json", "--persist", "--preview", "--output-dir", workspace.url.path
        ]
        if !project.isEmpty {
            arguments.append("--project-name=\(project)")
        }
        for (option, value) in [("density", density), ("motion", motion), ("variance", variance)] {
            if let value {
                arguments.append("--\(option)=\(value)")
            }
        }

        let data = try searchCommand(arguments + ["--", query], in: workspace)
        guard let response = try? JSONDecoder().decode(DesignResponse.self, from: data) else {
            throw EngineError.invalidResponse
        }
        let previewURL = try workspace.generatedFile(response.preview.previewFile)
        let markdownURL = try workspace.generatedFile(response.persistence.masterFile)
        let markdown = try String(contentsOf: markdownURL, encoding: .utf8)

        // Export the design data without the process-specific paths in the envelope.
        guard let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let designDocument = envelope["design_system"] else {
            throw EngineError.invalidResponse
        }
        let json = try JSONSerialization.data(
            withJSONObject: designDocument,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        let design = response.designSystem
        return GeneratedDesign(
            project: design.projectName,
            category: design.category,
            style: design.style,
            pattern: design.pattern,
            colors: design.colors,
            typography: design.typography,
            keyEffects: design.keyEffects,
            motionSnippet: design.motionSnippet ?? [:],
            antiPatterns: design.antiPatterns,
            colorMode: design.colorMode,
            previewURL: previewURL,
            markdown: markdown,
            json: String(decoding: json, as: UTF8.self) + "\n",
            workspace: workspace
        )
    }

    /// Run on a background task. Pass a domain, a stack, or neither for automatic routing.
    static func search(query: String, domain: String?, stack: String?) throws -> [GuidelineResult] {
        try validateQuery(query)
        guard domain == nil || stack == nil else {
            throw EngineError.invalidSearchScope
        }
        var arguments = ["--json", "--max-results", "8"]
        if let domain {
            arguments.append("--domain=\(domain)")
        }
        if let stack {
            arguments.append("--stack=\(stack)")
        }

        let workspace = try makeWorkspace()
        let data = try searchCommand(arguments + ["--", query], in: workspace)
        guard let response = try? JSONDecoder().decode(SearchResponse.self, from: data) else {
            throw EngineError.invalidResponse
        }
        if let error = response.error {
            throw EngineError.commandFailed(error)
        }
        guard let rows = response.results else {
            throw EngineError.invalidResponse
        }
        return rows.enumerated().map { index, fields in
            let title = titleFields.lazy.compactMap { fields[$0] }
                .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            return GuidelineResult(id: index, title: title ?? "匹配 \(index + 1)", fields: fields)
        }
    }

    private static let titleFields = [
        "Guideline", "Issue", "Style Category", "Pattern Name", "Product Type", "Best Chart Type",
        "Font Pairing Name", "Family", "Icon Name", "Trigger", "Category"
    ]

    private static let sessionFolder = Result {
        try TemporaryFolder(in: FileManager.default.temporaryDirectory, prefix: "UIUXProMax-")
    }

    private static let python = Result {
        try findPython()
    }

    private static func validateQuery(_ query: String) throws {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw EngineError.emptyQuery
        }
    }

    private static func makeWorkspace() throws -> TemporaryFolder {
        try TemporaryFolder(in: sessionFolder.get().url)
    }

    private static func searchCommand(_ arguments: [String], in workspace: TemporaryFolder) throws -> Data {
        let environment = ProcessInfo.processInfo.environment
        let engineURL = environment["UIPRO_ENGINE_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? Bundle.main.resourceURL?.appendingPathComponent("Engine", isDirectory: true)
        guard let engineURL else {
            throw EngineError.missingResources
        }
        let scriptURL = engineURL.appendingPathComponent("scripts/search.py")
        let dataURL = engineURL.appendingPathComponent("data", isDirectory: true)
        guard FileManager.default.isReadableFile(atPath: scriptURL.path),
              FileManager.default.isReadableFile(atPath: dataURL.path) else {
            throw EngineError.missingResources
        }

        let result = try execute(
            python.get(), arguments: ["-B", "-I", "-S", "-X", "utf8", scriptURL.path] + arguments,
            in: workspace
        )
        guard result.status == 0 else {
            let detail = result.error.trimmingCharacters(in: .whitespacesAndNewlines)
            throw EngineError.commandFailed(detail.isEmpty ? "退出状态为 \(result.status)" : detail)
        }
        return result.output
    }

    private static func findPython() throws -> URL {
        let environment = ProcessInfo.processInfo.environment
        let workspace = try makeWorkspace()
        let versionArguments = ["-E", "-S", "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"]
        let fileManager = FileManager.default

        if let override = environment["UIPRO_PYTHON"], !override.isEmpty {
            let executable = URL(fileURLWithPath: override)
            guard fileManager.isExecutableFile(atPath: executable.path),
                  let result = try? execute(executable, arguments: versionArguments, in: workspace),
                  result.status == 0 else {
                throw EngineError.invalidPythonOverride
            }
            return executable
        }

        // The release carries a relocatable runtime. Never search the host's PATH first.
        if let runtime = Bundle.main.resourceURL?.appendingPathComponent("Python"),
           fileManager.fileExists(atPath: runtime.path) {
            let bundled = runtime.appendingPathComponent("bin/python3")
            guard fileManager.isExecutableFile(atPath: bundled.path) else {
                throw EngineError.missingResources
            }
            return bundled
        }

        let pathDirectories = (environment["PATH"] ?? "").split(separator: ":").filter { $0.hasPrefix("/") }
        var candidates = pathDirectories.map { "\($0)/python3" }
        candidates += [
            "/opt/homebrew/bin/python3",
            "/usr/local/bin/python3",
            "/opt/local/bin/python3",
            "/Library/Frameworks/Python.framework/Versions/Current/bin/python3",
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent(
                ".cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3"
            ).path,
            "/usr/bin/python3"
        ]

        var tried = Set<String>()
        for candidate in candidates where tried.insert(candidate).inserted && fileManager.isExecutableFile(atPath: candidate) {
            let executable = URL(fileURLWithPath: candidate)
            if let result = try? execute(executable, arguments: versionArguments, in: workspace), result.status == 0 {
                return executable
            }
        }
        throw EngineError.pythonNotFound
    }

    private static func execute(
        _ executable: URL, arguments: [String], in workspace: TemporaryFolder
    ) throws -> (output: Data, error: String, status: Int32) {
        let capture = try TemporaryFolder(in: workspace.url)
        let stdoutURL = capture.url.appendingPathComponent("stdout")
        let stderrURL = capture.url.appendingPathComponent("stderr")
        try Data().write(to: stdoutURL)
        try Data().write(to: stderrURL)
        let stdout = try FileHandle(forWritingTo: stdoutURL)
        defer { try? stdout.close() }
        let stderr = try FileHandle(forWritingTo: stderrURL)
        defer { try? stderr.close() }

        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = workspace.url
        process.standardInput = FileHandle.nullDevice
        // Files let Python write both streams without blocking on an undrained pipe.
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()

        return try withExtendedLifetime(capture) {
            (
                try Data(contentsOf: stdoutURL),
                String(decoding: try Data(contentsOf: stderrURL), as: UTF8.self),
                process.terminationStatus
            )
        }
    }
}

private struct DesignResponse: Decodable {
    let designSystem: DesignSystem
    let persistence: Persistence
    let preview: Preview

    enum CodingKeys: String, CodingKey {
        case designSystem = "design_system"
        case persistence, preview
    }

    struct DesignSystem: Decodable {
        let projectName: String
        let category: String
        let style: [String: String]
        let pattern: [String: String]
        let colors: [String: String]
        let typography: [String: String]
        let keyEffects: String
        let motionSnippet: [String: String]?
        let antiPatterns: String
        let colorMode: String

        enum CodingKeys: String, CodingKey {
            case projectName = "project_name"
            case category, style, pattern, colors, typography
            case keyEffects = "key_effects"
            case motionSnippet = "motion_snippet"
            case antiPatterns = "anti_patterns"
            case colorMode = "color_mode"
        }
    }

    struct Persistence: Decodable {
        let masterFile: String

        enum CodingKeys: String, CodingKey {
            case masterFile = "master_file"
        }
    }

    struct Preview: Decodable {
        let previewFile: String

        enum CodingKeys: String, CodingKey {
            case previewFile = "preview_file"
        }
    }
}

private struct SearchResponse: Decodable {
    let results: [[String: String]]?
    let error: String?
}

fileprivate final class TemporaryFolder: Sendable {
    let url: URL

    init(in parent: URL, prefix: String = "") throws {
        let url = parent.appendingPathComponent(prefix + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(
            at: url, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]
        )
        self.url = url
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    func generatedFile(_ path: String) throws -> URL {
        let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard file.path.hasPrefix(url.resolvingSymlinksInPath().path + "/"),
              FileManager.default.isReadableFile(atPath: file.path) else {
            throw EngineError.missingOutput
        }
        return file
    }
}

private enum EngineError: LocalizedError {
    case emptyQuery
    case invalidSearchScope
    case missingResources
    case pythonNotFound
    case invalidPythonOverride
    case commandFailed(String)
    case invalidResponse
    case missingOutput

    var errorDescription: String? {
        switch self {
        case .emptyQuery: "请输入要查询的内容。"
        case .invalidSearchScope: "每次搜索请选择一个领域或一个技术栈。"
        case .missingResources: "找不到随应用附带的 UI UX Pro Max 引擎或数据。"
        case .pythonNotFound: "找不到 Python 3.10 或更新版本。可安装 Python，或用 UIPRO_PYTHON 指定解释器。"
        case .invalidPythonOverride: "UIPRO_PYTHON 必须指向可执行的 Python 3.10 或更新版本。"
        case .commandFailed(let detail): "设计引擎运行失败。\n\(detail)"
        case .invalidResponse: "设计引擎返回了无法读取的数据。"
        case .missingOutput: "设计引擎未生成预期的预览或文档文件。"
        }
    }
}
