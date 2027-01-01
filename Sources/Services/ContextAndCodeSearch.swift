import Foundation
import PDFKit

struct ContextRetrievalResult {
    let contextText: String
    let trace: [AgentTraceStep]
}

final class ContextAndCodeSearch {
    static let shared = ContextAndCodeSearch()
    private init() {}

    private let ignoredDirs: Set<String> = [
        ".git", ".next", ".nuxt", ".turbo", ".idea", ".vscode",
        "node_modules", "dist", "build", "release", "out", "target",
        "DerivedData", ".build", "Pods", "__pycache__", ".venv", "venv"
    ]

    private let readableExts: Set<String> = [
        "swift", "ts", "tsx", "js", "jsx", "mjs", "py", "java", "kt", "kts",
        "go", "rs", "c", "cpp", "h", "hpp", "sql", "md", "mdx", "json", "yaml", "yml", "toml"
    ]

    // MARK: - Multi-Document Reader (.md / .txt / .pdf)

    func loadDocuments(paths: [String], maxChars: Int) -> (text: String, loadedCount: Int, names: [String]) {
        var sections: [String] = []
        var names: [String] = []
        var remaining = maxChars

        for rawPath in paths where !rawPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard remaining > 200 else { break }
            let url = URL(fileURLWithPath: rawPath)
            let ext = url.pathExtension.lowercased()
            let content: String?

            if ext == "pdf" {
                content = extractPDFText(url: url)
            } else if ext == "md" || ext == "txt" || ext == "markdown" {
                content = try? String(contentsOf: url, encoding: .utf8)
            } else {
                content = nil
            }

            if let text = content?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                let clipped = String(text.prefix(remaining))
                sections.append("### 文档：\(url.lastPathComponent)\n\(clipped)")
                names.append(url.lastPathComponent)
                remaining -= clipped.count
            }
        }

        return (sections.joined(separator: "\n\n"), names.count, names)
    }

    private func extractPDFText(url: URL) -> String? {
        guard let doc = PDFDocument(url: url) else { return nil }
        var pages: [String] = []
        for idx in 0..<doc.pageCount {
            if let str = doc.page(at: idx)?.string, !str.isEmpty {
                pages.append(str)
            }
        }
        return pages.joined(separator: "\n")
    }

    // MARK: - Real Codebase Content Search (Not Just Filename Matching!)

    func retrieveForDeepAnswer(
        question: String,
        mode: DeepAnswerMode,
        documentPaths: [String],
        workspacePath: String
    ) async -> ContextRetrievalResult {
        var trace: [AgentTraceStep] = []
        var parts: [String] = []

        if mode == .context || mode == .hybrid {
            let docs = loadDocuments(paths: documentPaths, maxChars: 120_000)
            if docs.loadedCount > 0 {
                parts.append("## 个人简历与项目文档资料\n\(docs.text)")
                trace.append(AgentTraceStep(
                    icon: "doc.text.fill",
                    title: "已加载 \(docs.loadedCount) 份参考资料",
                    detail: docs.names.joined(separator: " · ")
                ))
            } else if mode == .context {
                trace.append(AgentTraceStep(
                    icon: "doc.text",
                    title: "未配置参考文档",
                    detail: "将基于通用工程最佳实践生成回答"
                ))
            }
        }

        if (mode == .codebase || mode == .hybrid) && !workspacePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let codeResult = await searchCodebaseContent(rootPath: workspacePath, question: question)
            trace.append(contentsOf: codeResult.trace)
            if !codeResult.snippet.isEmpty {
                parts.append("## 本地代码仓库内容检索命中\n\(codeResult.snippet)")
            }
        }

        return ContextRetrievalResult(
            contextText: parts.joined(separator: "\n\n"),
            trace: trace
        )
    }

    private func searchCodebaseContent(rootPath: String, question: String) async -> (snippet: String, trace: [AgentTraceStep]) {
        await Task.detached(priority: .userInitiated) {
            let rootURL = URL(fileURLWithPath: rootPath)
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: rootPath, isDirectory: &isDir), isDir.boolValue else {
                return ("", [AgentTraceStep(icon: "exclamationmark.triangle", title: "代码仓库路径不可用", detail: rootPath)])
            }

            var trace: [AgentTraceStep] = []
            let files = self.collectFiles(root: rootURL, limit: 800)
            trace.append(AgentTraceStep(icon: "folder.fill", title: "索引代码仓库", detail: "扫描到 \(files.count) 个可读源码文件"))

            let keywords = self.extractSearchKeywords(from: question)
            trace.append(AgentTraceStep(
                icon: "magnifyingglass",
                title: "内容全文检索",
                detail: keywords.isEmpty ? "提取核心架构文件" : "关键词：\(keywords.prefix(8).joined(separator: ", "))"
            ))

            struct ScoredSnippet {
                let relPath: String
                let score: Int
                let excerpt: String
            }

            var matches: [ScoredSnippet] = []

            for fileURL in files {
                let rel = fileURL.path.replacingOccurrences(of: rootURL.path + "/", with: "")
                guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
                      let fileSize = attrs[.size] as? Int,
                      fileSize < 350_000,
                      let text = try? String(contentsOf: fileURL, encoding: .utf8) else {
                    continue
                }

                let lowerPath = rel.lowercased()
                let lowerText = text.lowercased()
                var score = 0

                for kw in keywords {
                    if lowerPath.contains(kw) { score += 12 }
                    if lowerText.contains(kw) { score += 6 }
                }

                if lowerPath.contains("readme") || lowerPath.contains("architecture") {
                    score += 3
                }

                guard score > 0 else { continue }
                let excerpt = self.extractBestWindow(text: text, keywords: keywords, maxChars: 4200)
                matches.append(ScoredSnippet(relPath: rel, score: score, excerpt: excerpt))
            }

            let top = matches.sorted { $0.score > $1.score }.prefix(6)
            if top.isEmpty {
                trace.append(AgentTraceStep(icon: "doc.plaintext", title: "未命中特定代码片段", detail: "回退通用架构作答"))
                return ("", trace)
            }

            trace.append(AgentTraceStep(
                icon: "chevron.left.forwardslash.chevron.right",
                title: "命中 \(top.count) 个高相关源码文件",
                detail: top.map { $0.relPath }.joined(separator: " · ")
            ))

            let combined = top.map { "### `\($0.relPath)`\n```\n\($0.excerpt)\n```" }.joined(separator: "\n\n")
            return (String(combined.prefix(28_000)), trace)
        }.value
    }

    private func collectFiles(root: URL, limit: Int) -> [URL] {
        var result: [URL] = []
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return result }

        for case let url as URL in enumerator {
            if result.count >= limit { break }
            let name = url.lastPathComponent
            if ignoredDirs.contains(name) {
                enumerator.skipDescendants()
                continue
            }
            if readableExts.contains(url.pathExtension.lowercased()) {
                result.append(url)
            }
        }
        return result
    }

    private func extractSearchKeywords(from question: String) -> [String] {
        let conceptMap: [String: [String]] = [
            "鉴权": ["auth", "jwt", "token", "security", "filter"],
            "认证": ["auth", "login", "oauth", "session", "token"],
            "缓存": ["redis", "cache", "ttl", "lru"],
            "数据库": ["sql", "postgres", "mysql", "room", "jpa", "repository", "migration"],
            "并发": ["lock", "mutex", "async", "queue", "thread", "actor", "coroutine", "transaction"],
            "流式": ["stream", "sse", "websocket", "ws", "chunk"],
            "语音": ["asr", "audio", "pcm", "speech", "vad", "tts"],
            "重试": ["retry", "backoff", "fallback", "timeout"],
            "限流": ["rate", "limit", "quota", "throttle"],
            "架构": ["architecture", "service", "controller", "pipeline", "engine"],
            "状态": ["state", "store", "viewmodel", "redux", "zustand"]
        ]

        var tokens = Set<String>()
        for (zh, enList) in conceptMap where question.contains(zh) {
            enList.forEach { tokens.insert($0) }
        }

        let rawParts = question.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted)
        for p in rawParts where p.count >= 2 {
            tokens.insert(p)
        }
        return Array(tokens)
    }

    private func extractBestWindow(text: String, keywords: [String], maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let lines = text.components(separatedBy: .newlines)
        var bestLine = 0
        var bestScore = -1

        for (idx, line) in lines.enumerated() {
            let lower = line.lowercased()
            let hits = keywords.reduce(0) { $0 + (lower.contains($1) ? 1 : 0) }
            if hits > bestScore {
                bestScore = hits
                bestLine = idx
            }
        }

        let start = max(0, bestLine - 18)
        let end = min(lines.count, start + 110)
        let slice = lines[start..<end].enumerated().map { "\(start + $0.offset + 1): \($0.element)" }.joined(separator: "\n")
        return String(slice.prefix(maxChars))
    }
}
