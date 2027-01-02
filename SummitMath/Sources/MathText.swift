import SwiftUI
import WebKit

func containsMathMarkup(_ text: String) -> Bool {
    mathPattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).contains { match in
        let display = Range(match.range(at: 1), in: text).map { String(text[$0]) } ?? ""
        let inline = Range(match.range(at: 2), in: text).map { String(text[$0]) } ?? ""
        let inner = display.isEmpty ? inline : display
        return !looksLikeCurrencySpan(inner)
    }
}

private func looksLikeCurrencySpan(_ inner: String) -> Bool {
    inner.trimmingCharacters(in: .whitespacesAndNewlines).range(of: #"^\d[\d,]*(?:\.\d+)?(?:\s+[A-Za-z][\w,]*)+$"#, options: .regularExpression) != nil
}

private let mathPattern = try! NSRegularExpression(pattern: #"\$\$([\s\S]+?)\$\$|\$((?:\\\$|[^$])+?)\$"#)

func mathMarkupToHtml(_ text: String) -> String {
    var placeholders: [String] = []
    let ns = text as NSString
    let matches = mathPattern.matches(in: text, range: NSRange(location: 0, length: ns.length))
    var protected = ""
    var last = 0
    for match in matches {
        protected += ns.substring(with: NSRange(location: last, length: match.range.location - last))
        let display = match.range(at: 1).location != NSNotFound ? ns.substring(with: match.range(at: 1)) : ""
        let inline = match.range(at: 2).location != NSNotFound ? ns.substring(with: match.range(at: 2)) : ""
        let html = display.isEmpty
            ? "\\(\(escapeHtml(inline))\\)"
            : "<div class=\"display\">\\[\(escapeHtml(display))\\]</div>"
        placeholders.append(html)
        protected += "@@MATH\(placeholders.count - 1)@@"
        last = match.range.location + match.range.length
    }
    protected += ns.substring(from: last)

    var escaped = protected
        .replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")

    if let regex = try? NSRegularExpression(pattern: #"@@MATH(\d+)@@"#) {
        let current = escaped as NSString
        let found = regex.matches(in: escaped, range: NSRange(location: 0, length: current.length)).reversed()
        var mutable = escaped
        for match in found {
            let index = Int((escaped as NSString).substring(with: match.range(at: 1))) ?? 0
            mutable = (mutable as NSString).replacingCharacters(in: match.range, with: placeholders[index])
        }
        escaped = mutable
    }

    let bolded = escaped.replacingOccurrences(of: #"\*\*(.+?)\*\*"#, with: "<strong>$1</strong>", options: .regularExpression)
    return bolded
        .components(separatedBy: "\n\n")
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
        .map { "<p>\($0.replacingOccurrences(of: "\n", with: "<br/>"))</p>" }
        .joined()
}

private func escapeHtml(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
}

struct MathBlock {
    var text: String
    var textSize: Int = 16
    var textColor: String = "#1C2434"
    var fontWeight: Int = 400
    var label: String? = nil
    var labelColor: String = "#5C6778"
}

func wrapMathHtml(body: String, textSize: Int, textColor: String, fontWeight: Int) -> String {
    wrapMathGroupHtml(
        blocks: [MathBlock(text: body, textSize: textSize, textColor: textColor, fontWeight: fontWeight)],
        bodyIsHtml: true
    )
}

func wrapMathGroupHtml(blocks: [MathBlock], bodyIsHtml: Bool = false, centerVertically: Bool = false) -> String {
    let centerFlag = centerVertically ? "true" : "false"
    let items = blocks.enumerated().map { index, block -> String in
        let content = bodyIsHtml ? block.text : mathMarkupToHtml(block.text)
        let label = block.label.map { "<div class=\"label\" style=\"color:\(block.labelColor)\">\(escapeHtml($0))</div>" } ?? ""
        return """
        <div class="item" style="color:\(block.textColor);font-size:\(block.textSize)px;font-weight:\(block.fontWeight);">
          \(label)
          <div class="body">\(content)</div>
        </div>
        """
    }.joined()
    return """
    <!DOCTYPE html>
    <html>
    <head>
      <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0"/>
      <style>
        html, body { margin: 0; padding: 0; background: transparent; height: auto; overflow: visible; }
        body { line-height: 1.7; font-family: -apple-system, sans-serif; }
        .item { margin: 0 0 0.55em 0; }
        .item:last-child { margin-bottom: 0; }
        .label { font-size: 14px; font-weight: 600; margin: 0.45em 0 0.15em 0; }
        p { margin: 0 0 0.7em 0; }
        p:last-child { margin-bottom: 0; }
        .display { margin: 0.4em 0 0.8em 0; overflow-x: auto; }
        .katex { font-size: 1.21em; }
      </style>
    </head>
    <body>
      \(items)
      <script>
        var centerVertically = \(centerFlag);
        function decodeTex(tex) {
          var box = document.createElement('textarea');
          box.innerHTML = tex;
          return box.value;
        }
        function renderAll() {
          var nodes = document.body.querySelectorAll('p, .display');
          nodes.forEach(function(node) {
            var html = node.innerHTML;
            html = html.replace(/\\\\\\[([\\s\\S]+?)\\\\\\]/g, function(_, tex) {
              return katex.renderToString(decodeTex(tex), {displayMode: true, throwOnError: false});
            });
            html = html.replace(/\\\\\\(([\\s\\S]+?)\\\\\\)/g, function(_, tex) {
              var decoded = decodeTex(tex);
              if (decoded.indexOf('\\\\frac') !== -1 && decoded.indexOf('\\\\displaystyle') === -1) {
                decoded = '\\\\displaystyle ' + decoded;
              }
              return katex.renderToString(decoded, {displayMode: false, throwOnError: false});
            });
            node.innerHTML = html;
          });
        }
        function itemBounds() {
          var nodes = document.body.querySelectorAll('.item');
          var top = 1e9;
          var bottom = 0;
          nodes.forEach(function(node) {
            var rect = node.getBoundingClientRect();
            if (rect.height <= 0) return;
            top = Math.min(top, rect.top);
            bottom = Math.max(bottom, rect.bottom);
          });
          return {top: top, bottom: bottom};
        }
        function centerContent() {
          if (!centerVertically) return;
          document.body.style.paddingTop = '0px';
          var bounds = itemBounds();
          if (bounds.bottom <= bounds.top) return;
          var content = bounds.bottom - bounds.top;
          var targetTop = Math.max(0, (window.innerHeight - content) / 2);
          var delta = targetTop - bounds.top;
          if (delta > 0.5) document.body.style.paddingTop = delta + 'px';
        }
        function reportHeight() {
          var savedPad = document.body.style.paddingTop;
          if (centerVertically) document.body.style.paddingTop = '0px';
          var bounds = itemBounds();
          if (centerVertically) document.body.style.paddingTop = savedPad;
          if (bounds.bottom <= bounds.top) return 0;
          var height = centerVertically
            ? Math.ceil(bounds.bottom - bounds.top)
            : Math.ceil(bounds.bottom - Math.min(bounds.top, 0));
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.summitMath && height > 0) {
            window.webkit.messageHandlers.summitMath.postMessage(height);
          }
          centerContent();
          return height;
        }
        renderAll();
        reportHeight();
        if (window.ResizeObserver) {
          new ResizeObserver(function() { reportHeight(); }).observe(document.body);
        }
        setTimeout(reportHeight, 80);
        setTimeout(reportHeight, 240);
        setTimeout(centerContent, 120);
        setTimeout(centerContent, 280);
      </script>
    </body>
    </html>
    """
}

enum MathWebEnvironment {
    static let processPool = WKProcessPool()
    private static var warmed = false
    private static var warmer: WKWebView?
    private static let katexRoot = Bundle.main.resourceURL?.appendingPathComponent("katex")
    private static let katexJS = (try? String(contentsOf: katexRoot!.appendingPathComponent("katex.min.js"), encoding: .utf8)) ?? ""
    private static let katexCSS = (try? String(contentsOf: katexRoot!.appendingPathComponent("katex.min.css"), encoding: .utf8)) ?? ""

    static func configuration(handler: WKScriptMessageHandler) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.processPool = processPool
        config.userContentController.add(handler, name: "summitMath")
        if !katexCSS.isEmpty {
            let cssLiteral = String(data: try! JSONSerialization.data(withJSONObject: katexCSS, options: .fragmentsAllowed), encoding: .utf8) ?? "\"\""
            let css = "var s=document.createElement('style');s.textContent=\(cssLiteral);document.documentElement.appendChild(s);"
            config.userContentController.addUserScript(WKUserScript(source: css, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        if !katexJS.isEmpty {
            config.userContentController.addUserScript(WKUserScript(source: katexJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        return config
    }

    static func preload() {
        guard !warmed else { return }
        warmed = true
        let handler = WarmupHandler()
        let view = WKWebView(frame: .zero, configuration: configuration(handler: handler))
        warmer = view
        let base = Bundle.main.resourceURL?.appendingPathComponent("katex")
        view.loadHTMLString(wrapMathGroupHtml(blocks: [MathBlock(text: "$1+1$")]), baseURL: base)
    }

    private final class WarmupHandler: NSObject, WKScriptMessageHandler {
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {}
    }
}

enum MathHeightCache {
    private static var heights: [String: CGFloat] = [:]
    static func get(_ key: String) -> CGFloat? { heights[key] }
    static func put(_ key: String, _ height: CGFloat) {
        if height > 0 { heights[key] = height }
    }
}

func estimatedMathHeight(_ text: String, textSize: Int) -> CGFloat {
    let paragraphs = max(text.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count, 1)
    let lines = max(text.count / 34 + text.filter { $0 == "\n" }.count + paragraphs, 1)
    return CGFloat(lines) * CGFloat(textSize) * 1.7 + 12
}

func needsMathView(_ text: String) -> Bool {
    containsMathMarkup(text) || text.contains("**")
}

struct MathText: View {
    var text: String
    var textSize: Int = 16
    var textColor: String = "#1C2434"
    var fontWeight: Int = 400
    var centerVertically: Bool = false

    var body: some View {
        MathGroup(
            blocks: [MathBlock(text: text, textSize: textSize, textColor: textColor, fontWeight: fontWeight)],
            centerVertically: centerVertically
        )
    }
}

struct MathGroup: View {
    var blocks: [MathBlock]
    var centerVertically: Bool = false
    @State private var height: CGFloat

    @State private var rendered = false

    init(blocks: [MathBlock], centerVertically: Bool = false) {
        self.blocks = blocks
        self.centerVertically = centerVertically
        let html = wrapMathGroupHtml(blocks: blocks, centerVertically: centerVertically)
        let estimated = blocks.reduce(CGFloat(0)) { $0 + estimatedMathHeight($1.text, textSize: $1.textSize) + ($1.label == nil ? 0 : 20) }
        _height = State(initialValue: MathHeightCache.get(html) ?? max(estimated, 28))
        _rendered = State(initialValue: MathHeightCache.get(html) != nil)
    }

    var body: some View {
        if blocks.allSatisfy({ !needsMathView($0.text) }) {
            nativeBlocks
        } else {
            let html = wrapMathGroupHtml(blocks: blocks, centerVertically: centerVertically)
            ZStack(alignment: .topLeading) {
                nativeBlocks
                    .opacity(rendered ? 0 : 1)
                MathWebView(html: html, height: $height, rendered: $rendered)
                    .frame(maxWidth: .infinity)
                    .frame(height: rendered ? max(height, 24) : nil)
                    .opacity(rendered ? 1 : 0)
                    .allowsHitTesting(false)
            }
        }
    }

    private var nativeBlocks: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                if let label = block.label {
                    Text(label)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Color(hex: block.labelColor))
                }
                Text(plainMathPreview(block.text))
                    .font(.system(size: CGFloat(block.textSize), weight: block.fontWeight >= 600 ? .semibold : .regular))
                    .foregroundColor(Color(hex: block.textColor))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

func plainMathPreview(_ text: String) -> String {
    var preview = text.replacingOccurrences(of: "**", with: "")
    preview = preview.replacingOccurrences(of: "$$", with: "")
    preview = preview.replacingOccurrences(of: "$", with: "")
    return plainFigureLabel(preview)
}

private struct MathWebView: UIViewRepresentable {
    var html: String
    @Binding var height: CGFloat
    @Binding var rendered: Bool

    func makeCoordinator() -> Coordinator { Coordinator(height: $height, rendered: $rendered) }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero, configuration: MathWebEnvironment.configuration(handler: context.coordinator))
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.bounces = false
        view.navigationDelegate = context.coordinator
        context.coordinator.webView = view
        context.coordinator.loadedHtml = html
        load(view)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.height = $height
        if context.coordinator.loadedHtml != html {
            load(view)
            context.coordinator.loadedHtml = html
        }
    }

    private func load(_ view: WKWebView) {
        let base = Bundle.main.resourceURL?.appendingPathComponent("katex")
            ?? Bundle.main.url(forResource: "katex", withExtension: nil)
        view.loadHTMLString(html, baseURL: base)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var height: Binding<CGFloat>
        var rendered: Binding<Bool>
        weak var webView: WKWebView?
        var loadedHtml: String = ""

        init(height: Binding<CGFloat>, rendered: Binding<Bool>) {
            self.height = height
            self.rendered = rendered
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            apply(message.body)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.evaluateJavaScript("reportHeight()") { result, _ in
                self.apply(result as Any)
            }
        }

        private func apply(_ value: Any) {
            let css: Double?
            if let number = value as? Double { css = number }
            else if let number = value as? Int { css = Double(number) }
            else if let number = value as? NSNumber { css = number.doubleValue }
            else { css = nil }
            guard let css, css > 0 else { return }
            let next = CGFloat(css) + 8
            MathHeightCache.put(loadedHtml, next)
            DispatchQueue.main.async {
                if abs(next - self.height.wrappedValue) > 1 {
                    self.height.wrappedValue = next
                }
                self.rendered.wrappedValue = true
            }
        }
    }
}

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
