import SwiftUI
import WebKit
import UIKit

/// Экран с локальным калькулятором из assets/index.html (офлайн, без интернета).
/// Мост `window.AndroidBridge` инжектируется в страницу, поэтому HTML не изменён:
///  - saveCsv(name, text) -> системный «Поделиться» (Сохранить в «Файлы», почта, мессенджер)
///  - printPage()         -> системный диалог печати iOS (принтер / Сохранить в PDF)
struct WebViewScreen: UIViewRepresentable {

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()

        let controller = WKUserContentController()
        controller.addUserScript(WKUserScript(source: Self.bridgeJS,
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true))
        controller.add(context.coordinator, name: "saveCsv")
        controller.add(context.coordinator, name: "printPage")
        config.userContentController = controller
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0xF4 / 255.0, green: 0xF5 / 255.0, blue: 0xF7 / 255.0, alpha: 1.0)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        webView.allowsBackForwardNavigationGestures = false
        context.coordinator.webView = webView

        // HTML лежит в бандле папкой assets (folder reference) — ищем и там, и в корне.
        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "assets") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    /// JS-мост с тем же именем и API, что в Android-версии. Страница не меняется.
    static let bridgeJS = """
    (function () {
      if (window.AndroidBridge) { return; }
      window.AndroidBridge = {
        saveCsv: function (name, content) {
          try {
            window.webkit.messageHandlers.saveCsv.postMessage({
              name: String(name || 'raschet.csv'),
              content: String(content || '')
            });
          } catch (e) {}
        },
        printPage: function () {
          try { window.webkit.messageHandlers.printPage.postMessage(''); } catch (e) {}
        }
      };
    })();
    """

    final class Coordinator: NSObject, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
        weak var webView: WKWebView?

        // MARK: JS -> native

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            switch message.name {
            case "saveCsv":
                guard let body = message.body as? [String: Any],
                      let name = body["name"] as? String,
                      let content = body["content"] as? String else { return }
                DispatchQueue.main.async { [weak self] in
                    self?.shareCsv(fileName: name, content: content)
                }
            case "printPage":
                DispatchQueue.main.async { [weak self] in
                    self?.printPage()
                }
            default:
                break
            }
        }

        // MARK: CSV: пишем во временный файл и открываем системный «Поделиться»

        private func shareCsv(fileName: String, content: String) {
            let safeName = Self.sanitizedFileName(fileName)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(safeName)
            do {
                try content.data(using: .utf8)?.write(to: url, options: .atomic)
            } catch {
                Self.showAlert(title: "Не удалось сохранить файл", message: error.localizedDescription)
                return
            }

            guard let presenter = Self.topViewController() else { return }
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            activity.setValue("Расчёт монтажных работ", forKey: "subject") // тема письма
            if let popover = activity.popoverPresentationController {
                popover.sourceView = presenter.view
                popover.sourceRect = CGRect(x: presenter.view.bounds.midX,
                                            y: presenter.view.bounds.midY,
                                            width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            presenter.present(activity, animated: true)
        }

        // MARK: Печать / PDF через системный диалог iOS

        private func printPage() {
            guard let webView = webView else { return }
            let info = UIPrintInfo(dictionary: nil)
            info.outputType = .general
            info.jobName = "Расчёт монтажных работ"

            let controller = UIPrintInteractionController.shared
            controller.printInfo = info
            controller.printFormatter = webView.viewPrintFormatter()
            controller.showsPageRange = true
            controller.present(animated: true) { _, _, error in
                if let error = error {
                    Self.showAlert(title: "Печать недоступна", message: error.localizedDescription)
                }
            }
        }

        // MARK: helpers

        private static func sanitizedFileName(_ name: String) -> String {
            let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
            var out = String(name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
            if out.isEmpty { out = "raschet_montazhnyh_rabot.csv" }
            if !out.lowercased().hasSuffix(".csv") { out += ".csv" }
            return out
        }

        private static func topViewController() -> UIViewController? {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? scenes.first?.windows.first
            var top = window?.rootViewController
            while let presented = top?.presentedViewController { top = presented }
            return top
        }

        private static func showAlert(title: String, message: String) {
            guard let presenter = topViewController() else { return }
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "ОК", style: .default))
            presenter.present(alert, animated: true)
        }
    }
}
