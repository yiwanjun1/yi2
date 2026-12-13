import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

private let canvas = Color(red: 0.965, green: 0.945, blue: 0.914)
private let paper = Color(red: 1, green: 0.988, blue: 0.969)
private let line = Color(red: 0.898, green: 0.851, blue: 0.8)
private let ink = Color(red: 0.153, green: 0.114, blue: 0.11)
private let muted = Color(red: 0.396, green: 0.333, blue: 0.31)
private let accent = Color(red: 0.557, green: 0.251, blue: 0.184)
private let selected = Color(red: 0.95, green: 0.889, blue: 0.847)
private let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "yi2"

@main
struct UIUXProMaxApp: App {
    var body: some Scene {
        WindowGroup(appName) {
            Workbench()
        }
        .defaultSize(width: 1200, height: 795)
    }
}

private enum Workspace: String, CaseIterable {
    case design = "设计系统"
    case search = "规范查询"

    var icon: String {
        switch self {
        case .design: "square.stack"
        case .search: "magnifyingglass"
        }
    }
}

private enum ResultView: String, CaseIterable {
    case summary = "方案概览"
    case preview = "HTML 预览"
}

private enum ExportFormat: String {
    case html = "html"
    case markdown = "md"
    case json = "json"

    var type: UTType {
        switch self {
        case .html: .html
        case .markdown: UTType(filenameExtension: "md") ?? .plainText
        case .json: .json
        }
    }
}

private struct Preset: Identifiable {
    let title: String
    let query: String
    let density: Int?

    var id: String { title }
}

private let presets = [
    Preset(title: "运维后台", query: "internal operations dashboard", density: 8),
    Preset(title: "美容门店", query: "beauty spa wellness service", density: nil),
    Preset(title: "SaaS 官网", query: "B2B SaaS landing page", density: nil)
]

private let domains: [(key: String, title: String)] = [
    ("ux", "用户体验与可访问性"), ("style", "视觉风格"), ("product", "产品类型"),
    ("color", "配色"), ("typography", "字体"), ("landing", "落地页结构"),
    ("chart", "图表"), ("icons", "图标"), ("gsap", "GSAP 动效"),
    ("web", "Web 界面"), ("react", "React 性能"), ("google-fonts", "Google Fonts")
]

private let stacks = [
    "html-tailwind", "react", "nextjs", "astro", "vue", "nuxtjs", "nuxt-ui",
    "svelte", "shadcn", "angular", "laravel", "threejs", "swiftui",
    "react-native", "flutter", "jetpack-compose", "javafx", "wpf", "winui",
    "uwp", "avalonia", "uno", "pyside6-qss"
]

private struct Workbench: View {
    @State private var workspace: Workspace = .design
    @State private var resultView: ResultView = .summary
    @State private var project = "运营控制台"
    @State private var query = presets[0].query
    @State private var density = 8
    @State private var motion = 0
    @State private var variance = 0
    @State private var design: GeneratedDesign?
    @State private var generating = false
    @State private var generationError: String?
    @State private var lastGeneration: (time: Date, matchesPrevious: Bool)?
    @State private var exportMessage: String?
    @State private var exportFailed = false
    @State private var didLoad = false

    @State private var searchQuery = ""
    @State private var searchMode = "domain"
    @State private var domain = "ux"
    @State private var stack = "swiftui"
    @State private var searchedQuery: String?
    @State private var guidelines: [GuidelineResult] = []
    @State private var searching = false
    @State private var searchError: String?

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle()
                .fill(line)
                .frame(height: 1)
            HStack(spacing: 0) {
                ScrollView {
                    Group {
                        switch workspace {
                        case .design: designForm
                        case .search: searchForm
                        }
                    }
                    .padding(25)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: 312)
                .background(paper)

                Rectangle()
                    .fill(line)
                    .frame(width: 1)
                Group {
                    switch workspace {
                    case .design: designResults
                    case .search: searchResults
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(ink)
        .background(canvas)
        .preferredColorScheme(.light)
        .frame(minWidth: 1000, minHeight: 680)
        .task {
            guard !didLoad else { return }
            didLoad = true
            generate()
        }
    }

    private var topBar: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(ink)
                Image(systemName: "square.stack")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color(red: 1, green: 0.84, blue: 0.76))
            }
            .frame(width: 42, height: 42)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(appName)
                    .font(.system(size: 20, weight: .semibold))
                Text("设计工作台")
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(Workspace.allCases, id: \.self) { item in
                    Button {
                        workspace = item
                    } label: {
                        Label(item.rawValue, systemImage: item.icon)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .foregroundStyle(workspace == item ? accent : muted)
                            .background(workspace == item ? selected : .clear, in: RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(workspace == item ? .isSelected : [])
                }
            }
            .padding(4)
            .background(paper, in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                RoundedRectangle(cornerRadius: 11).strokeBorder(line)
            }
        }
        .padding(.horizontal, 26)
        .frame(height: 76)
    }

    private var designForm: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 7) {
                Text("项目需求")
                    .font(.system(size: 24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("描述产品和页面，生成一套设计规范。")
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("项目名称").font(.system(size: 13, weight: .semibold))
                TextField("例如：运营控制台", text: $project)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 11)
                    .frame(height: 36)
                    .background(canvas, in: RoundedRectangle(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(line).allowsHitTesting(false) }
                    .accessibilityLabel("项目名称")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("产品与页面").font(.system(size: 13, weight: .semibold))
                TextEditor(text: $query)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(height: 75)
                    .background(canvas, in: RoundedRectangle(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(line).allowsHitTesting(false) }
                    .accessibilityLabel("产品与页面")

                HStack(spacing: 6) {
                    ForEach(presets) { preset in
                        Button {
                            query = preset.query
                            project = preset.title
                            density = preset.density ?? 0
                        } label: {
                            Text(preset.title)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(query == preset.query ? accent : muted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(query == preset.query ? selected : canvas, in: RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                Text("设计偏好")
                    .font(.system(size: 13, weight: .semibold))
                slider("信息密度", value: $density)
                slider("动效强度", value: $motion)
                slider("布局变化", value: $variance)
            }

            Button(action: generate) {
                Label(generating ? "正在生成…" : "生成设计系统", systemImage: "arrow.right")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButton())
            .keyboardShortcut(.return, modifiers: [.command])
            .disabled(generating || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func slider(_ title: String, value: Binding<Int>) -> some View {
        let displayValue = value.wrappedValue == 0 ? "自动" : "\(value.wrappedValue) / 10"
        let sliderValue = Binding<Double>(
            get: { Double(value.wrappedValue) },
            set: { value.wrappedValue = Int($0) }
        )
        return VStack(spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(displayValue)
                    .monospacedDigit()
                    .foregroundStyle(muted)
            }
            .font(.system(size: 12))
            Slider(value: sliderValue, in: 0...10, step: 1)
                .tint(accent)
                .accessibilityLabel(title)
                .accessibilityValue(displayValue)
        }
    }

    private var designResults: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ForEach(ResultView.allCases, id: \.self) { item in
                    Button {
                        resultView = item
                    } label: {
                        Text(item.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .foregroundStyle(resultView == item ? accent : muted)
                            .background(resultView == item ? selected : .clear, in: RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(resultView == item ? .isSelected : [])
                }
                Spacer()
                generationFeedback
                Menu {
                    Button("Markdown 规范") { export(.markdown) }
                    Button("HTML 预览") { export(.html) }
                    Button("JSON 推荐结果") { export(.json) }
                } label: {
                    Label("导出", systemImage: "square.and.arrow.up")
                }
                .disabled(design == nil || generating)
                .fixedSize()
            }
            .padding(.horizontal, 26)
            .frame(height: 59)
            .overlay(alignment: .bottom) { Rectangle().fill(line).frame(height: 1) }

            if let generationError {
                feedback(generationError, error: true)
            } else if let exportMessage {
                feedback(exportMessage, error: exportFailed)
            }

            if let design {
                switch resultView {
                case .summary:
                    ScrollView {
                        DesignSummary(design: design)
                            .padding(26)
                            .frame(maxWidth: 1000)
                            .frame(maxWidth: .infinity)
                    }
                case .preview:
                    LocalPreview(design: design)
                        .id(design.previewURL)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(line).allowsHitTesting(false) }
                        .padding(22)
                }
            } else if generating {
                VStack(spacing: 12) {
                    ProgressView().controlSize(.small)
                    Text("正在生成设计规范")
                        .foregroundStyle(muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyState(symbol: "square.stack", title: "还没有设计方案", subtitle: "填写产品与页面，然后生成设计系统。")
            }
        }
    }

    @ViewBuilder
    private var generationFeedback: some View {
        if generating, design != nil {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                    .accessibilityHidden(true)
                Text("正在生成…")
            }
            .font(.system(size: 12))
            .foregroundStyle(muted)
        } else if let lastGeneration {
            let message = lastGeneration.matchesPrevious ? "已重新生成，推荐方案相同" : "已生成设计系统"
            let time = Text(lastGeneration.time, format: .dateTime.hour().minute().second()).monospacedDigit()
            Label {
                Text("\(message) · \(time)")
            } icon: {
                Image(systemName: "checkmark.circle")
            }
            .font(.system(size: 12))
            .foregroundStyle(muted)
        }
    }

    private var searchForm: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 7) {
                Text("查找规范")
                    .font(.system(size: 24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("按主题或技术栈查找实现建议。")
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
            }
            Picker("查询方式", selection: $searchMode) {
                Text("按主题").tag("domain")
                Text("按技术栈").tag("stack")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("查询方式")

            if searchMode == "domain" {
                Picker("主题", selection: $domain) {
                    ForEach(domains, id: \.key) { item in
                        Text(item.title).tag(item.key)
                    }
                }
            } else {
                Picker("技术栈", selection: $stack) {
                    ForEach(stacks, id: \.self) { item in
                        Text(item).tag(item)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("关键词").font(.system(size: 13, weight: .semibold))
                TextField("例如 focus not obscured", text: $searchQuery)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 11)
                    .frame(height: 36)
                    .background(canvas, in: RoundedRectangle(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(line).allowsHitTesting(false) }
                    .accessibilityLabel("关键词")
                    .onSubmit(performSearch)
                Button("试试：键盘焦点") {
                    searchMode = "domain"
                    domain = "ux"
                    searchQuery = "focus not obscured"
                    performSearch()
                }
                .buttonStyle(.link)
                .tint(accent)
                .disabled(searching)
            }

            Button(action: performSearch) {
                Label(searching ? "正在查询…" : "查询规范", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButton())
            .disabled(searching || searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var searchResults: some View {
        VStack(spacing: 0) {
            if let searchError {
                feedback(searchError, error: true)
            }
            if searching {
                ProgressView("正在搜索")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let searchedQuery {
                if guidelines.isEmpty {
                    emptyState(symbol: "magnifyingglass", title: "没有找到匹配项", subtitle: "试试更短的关键词，或调整查询范围。")
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(searchedQuery)
                                .font(.system(size: 29, weight: .semibold))
                                .accessibilityAddTraits(.isHeader)
                                .textSelection(.enabled)
                            Text("找到 \(guidelines.count) 条结果")
                                .font(.system(size: 13))
                                .foregroundStyle(muted)
                            ForEach(guidelines) { item in
                                guidelineCard(item)
                            }
                        }
                        .padding(26)
                        .frame(maxWidth: 1000, alignment: .leading)
                        .frame(maxWidth: .infinity)
                    }
                }
            } else {
                emptyState(symbol: "magnifyingglass", title: "查找设计与实现规范", subtitle: "可以搜索可访问性、配色、图表或框架的实现建议。")
            }
        }
    }

    private func guidelineCard(_ guideline: GuidelineResult) -> some View {
        let priority = ["Category", "Platform", "Description", "Do", "Don't", "Code Example Good",
                        "Code Example Bad", "Code Good", "Code Bad", "Severity", "Applies To", "Docs URL"]
        let allKeys = priority.filter { guideline.fields[$0] != nil }
            + guideline.fields.keys.filter { !priority.contains($0) }.sorted()
        let visibleKeys = allKeys.filter {
            let value = guideline.fields[$0] ?? ""
            return !value.isEmpty && value != guideline.title
        }
        return VStack(alignment: .leading, spacing: 9) {
            Text(guideline.title)
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            ForEach(visibleKeys, id: \.self) { key in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(key)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(muted)
                        .frame(width: 112, alignment: .leading)
                    Text(guideline.fields[key] ?? "")
                        .font(.system(size: 13))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(line).allowsHitTesting(false) }
    }

    private func feedback(_ message: String, error: Bool) -> some View {
        Label(message, systemImage: error ? "exclamationmark.circle" : "checkmark.circle")
            .font(.system(size: 12))
            .foregroundStyle(error ? accent : muted)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(paper, in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 26)
            .padding(.top, 12)
    }

    private func emptyState(symbol: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .regular))
                .frame(width: 63, height: 63)
                .foregroundStyle(accent)
                .background(selected, in: RoundedRectangle(cornerRadius: 16))
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title).font(.system(size: 20, weight: .semibold))
            Text(subtitle).font(.system(size: 13)).foregroundStyle(muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @MainActor
    private func generate() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !generating, !trimmed.isEmpty else { return }
        let title = project.trimmingCharacters(in: .whitespacesAndNewlines)
        let selectedDensity = density > 0 ? density : nil
        let selectedMotion = motion > 0 ? motion : nil
        let selectedVariance = variance > 0 ? variance : nil
        generating = true
        generationError = nil
        lastGeneration = nil
        exportMessage = nil
        Task { @MainActor in
            defer { generating = false }
            do {
                let newDesign = try await Task.detached(priority: .userInitiated) {
                    try LocalEngine.generate(
                        query: trimmed, project: title, density: selectedDensity,
                        motion: selectedMotion, variance: selectedVariance
                    )
                }.value
                lastGeneration = (Date(), design?.json == newDesign.json)
                design = newDesign
            } catch {
                generationError = error.localizedDescription
            }
        }
    }

    @MainActor
    private func performSearch() {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !searching, !trimmed.isEmpty else { return }
        let selectedDomain = searchMode == "domain" ? domain : nil
        let selectedStack = searchMode == "stack" ? stack : nil
        searching = true
        searchError = nil
        Task { @MainActor in
            defer { searching = false }
            do {
                guidelines = try await Task.detached(priority: .userInitiated) {
                    try LocalEngine.search(query: trimmed, domain: selectedDomain, stack: selectedStack)
                }.value
                searchedQuery = trimmed
            } catch {
                searchError = error.localizedDescription
            }
        }
    }

    @MainActor
    private func export(_ format: ExportFormat) {
        guard let design else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.type]
        panel.canCreateDirectories = true
        let fileName = design.project.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = "\(fileName).\(format.rawValue)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            switch format {
            case .html:
                try Data(contentsOf: design.previewURL).write(to: url, options: .atomic)
            case .markdown:
                try design.markdown.write(to: url, atomically: true, encoding: .utf8)
            case .json:
                try design.json.write(to: url, atomically: true, encoding: .utf8)
            }
            exportFailed = false
            exportMessage = "已保存 \(url.lastPathComponent)"
        } catch {
            exportFailed = true
            exportMessage = "保存失败。\(error.localizedDescription)"
        }
    }
}

private struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.vertical, 12)
            .foregroundStyle(.white)
            .background(enabled ? accent.opacity(configuration.isPressed ? 0.78 : 1) : muted,
                        in: RoundedRectangle(cornerRadius: 9))
    }
}

private struct LocalPreview: NSViewRepresentable {
    let design: GeneratedDesign

    final class Coordinator {
        let design: GeneratedDesign

        init(design: GeneratedDesign) {
            self.design = design
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(design: design)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        let view = WKWebView(frame: .zero, configuration: config)
        let url = context.coordinator.design.previewURL
        view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {}
}
