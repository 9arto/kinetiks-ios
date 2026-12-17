import UIKit
import WebKit

private let siteURL = URL(string: "https://9arto.github.io/Kinetiks/")!
private let accent = UIColor(red: 0xF0 / 255, green: 0xA3 / 255, blue: 0x0A / 255, alpha: 1)
private let pageColor = UIColor { $0.userInterfaceStyle == .dark
    ? UIColor(red: 0x0D / 255, green: 0x0E / 255, blue: 0x11 / 255, alpha: 1)
    : UIColor(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xEF / 255, alpha: 1) }

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.tintColor = accent
        w.backgroundColor = pageColor
        // « -classic » : l'appli web telle quelle, pour comparer sur le même iPhone simulé.
        let classic = ProcessInfo.processInfo.arguments.contains("-classic")
        w.rootViewController = classic ? ClassicController() : ShellController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

// MARK: - Page web partagée

/// Crée la page web Kinetiks et gère ce qu'un navigateur fait d'habitude (liens externes, confirmations, hors-ligne).
final class KinetiksPage: NSObject, WKNavigationDelegate, WKUIDelegate {
    let webView: WKWebView
    weak var presenter: UIViewController?

    init(bridge: WKScriptMessageHandler?) {
        let config = WKWebViewConfiguration()
        config.limitsNavigationsToAppBoundDomains = true
        config.allowsInlineMediaPlayback = true
        if let bridge, let url = Bundle.main.url(forResource: "bridge", withExtension: "js"),
           let source = try? String(contentsOf: url, encoding: .utf8) {
            config.userContentController.add(bridge, name: "shell")
            config.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        // « -marges » : comportement d'Apple sans correction, pour comparer.
        let raw = ProcessInfo.processInfo.arguments.contains("-marges")
        webView = raw ? WKWebView(frame: .zero, configuration: config) : SteadyWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = pageColor
        webView.underPageBackgroundColor = pageColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.load(URLRequest(url: siteURL))
    }

    func run(_ js: String) { webView.evaluateJavaScript(js) { _, error in
        if let error { print("JS:", error.localizedDescription) }
    } }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url, action.targetFrame?.isMainFrame != false else { return .allow }
        if url.host == siteURL.host || url.scheme == "about" || url.scheme == "blob" { return .allow }
        await UIApplication.shared.open(url)
        return .cancel
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url { UIApplication.shared.open(url) }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        #if DEBUG
        // Parcours automatique : ouvre le profil démo, puis une action facultative.
        let env = ProcessInfo.processInfo.environment
        if let js = env["KTX_JS"] { run(js) }
        #endif
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let alert = UIAlertController(title: "Pas de connexion", message: "Kinetiks n'a pas pu se charger.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Réessayer", style: .default) { _ in webView.load(URLRequest(url: siteURL)) })
        presenter?.present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        guard let presenter else { return completionHandler() }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        presenter.present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard let presenter else { return completionHandler(false) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Annuler", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        presenter.present(alert, animated: true)
    }
}

/// Page web dont les marges sûres ne changent pas quand la barre d'onglets se réduit :
/// sinon la page se remet en forme pendant le défilement.
final class SteadyWebView: WKWebView {
    override var safeAreaInsets: UIEdgeInsets { window?.safeAreaInsets ?? super.safeAreaInsets }
}

private func fill(_ child: UIView, in parent: UIView) {
    child.translatesAutoresizingMaskIntoConstraints = false
    parent.insertSubview(child, at: 0)
    NSLayoutConstraint.activate([
        child.topAnchor.constraint(equalTo: parent.topAnchor),
        child.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
        child.trailingAnchor.constraint(equalTo: parent.trailingAnchor)
    ])
}

final class ClassicController: UIViewController {
    private let page = KinetiksPage(bridge: nil)
    override func viewDidLoad() {
        super.viewDidLoad()
        page.presenter = self
        view.backgroundColor = pageColor
        fill(page.webView, in: view)
    }
}

// MARK: - Coque en Liquid Glass

/// Un onglet vide : il reçoit l'unique page web quand il devient visible.
final class TabHost: UIViewController {
    var onAppear: ((TabHost) -> Void)?
    override func viewDidLoad() { super.viewDidLoad(); view.backgroundColor = pageColor }
    override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); onAppear?(self) }
}

final class ShellController: UITabBarController, UITabBarControllerDelegate, WKScriptMessageHandler {
    private static let catalog: [(id: String, title: String, symbol: String)] = [
        ("today", "Aujourd'hui", "house"),
        ("programme", "Entraînement", "dumbbell"),
        ("nutrition", "Nutrition", "fork.knife"),
        ("scanstats", "Progrès", "chart.xyaxis.line"),
        ("club", "Club", "person.2")
    ]

    private var page: KinetiksPage!
    private let profile = UIButton(type: .system)
    private let restBar = RestBar()
    private let haptics = UIImpactFeedbackGenerator(style: .light)
    private var tabIDs: [String] = []
    private var covered = true
    private var scrolling: NSKeyValueObservation?
    private var lastY: CGFloat = 0
    private var climbed: CGFloat = 0
    /// Icônes seules (choix de la v0.33), comme la barre web.
    private let iconsOnly = ProcessInfo.processInfo.arguments.contains("-icones")

    override func viewDidLoad() {
        super.viewDidLoad()
        page = KinetiksPage(bridge: self)
        page.presenter = self
        delegate = self
        view.backgroundColor = pageColor
        tabBarMinimizeBehavior = .onScrollDown
        scrolling = page.webView.scrollView.observe(\.contentOffset) { [weak self] view, _ in
            MainActor.assumeIsolated { self?.followScroll(view) }
        }
        rebuildTabs(Self.catalog.map(\.id))
        setTabBarHidden(true, animated: false)

        profile.accessibilityIdentifier = "profil"
        profile.translatesAutoresizingMaskIntoConstraints = false
        profile.alpha = 0
        profile.addAction(UIAction { [weak self] _ in self?.page.run("KShell.profile()") }, for: .touchUpInside)
        view.addSubview(profile)
        NSLayoutConstraint.activate([
            profile.widthAnchor.constraint(equalToConstant: 44),
            profile.heightAnchor.constraint(equalToConstant: 44),
            profile.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            profile.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 2)
        ])
        restBar.onOpen = { [weak self] in self?.page.run("KShell.rest()") }
        restBar.onSkip = { [weak self] in self?.page.run("KShell.skip()") }
    }

    /// Apple réduit la barre en descendant ; avec une page web elle ne revenait pas, même tout en haut.
    /// On la redéploie en remontant ou en haut de page, puis on rend la main à Apple.
    private func followScroll(_ view: UIScrollView) {
        let y = view.contentOffset.y, step = y - lastY
        lastY = y
        let bottom = view.contentSize.height - view.bounds.height
        climbed = step < 0 && y < bottom - 1 ? climbed - step : 0
        if y <= 4 || climbed > 24 {
            if tabBarMinimizeBehavior != .never { tabBarMinimizeBehavior = .never }
        } else if step > 0, tabBarMinimizeBehavior == .never {
            tabBarMinimizeBehavior = .onScrollDown
        }
    }

    private func rebuildTabs(_ ids: [String]) {
        guard ids != tabIDs else { return }
        tabIDs = ids
        tabs = Self.catalog.filter { ids.contains($0.id) }.map { item in
            let image = UIImage(systemName: item.symbol)
            image?.accessibilityLabel = item.title
            return UITab(title: iconsOnly ? "" : item.title, image: image, identifier: item.id) { [weak self] _ in
                let host = TabHost()
                host.onAppear = { self?.attach(to: $0) }
                return host
            }
        }
    }

    private func attach(to host: TabHost) {
        guard page.webView.superview !== host.view else { return }
        page.webView.removeFromSuperview()
        fill(page.webView, in: host.view)
        // La barre d'onglets d'Apple suit le défilement de la page (elle se réduit en descendant).
        host.setContentScrollView(page.webView.scrollView)
    }

    func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        page.run("KShell.tab('\(tab.identifier)')")
        return true
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        if body["type"] as? String == "haptic" { haptics.impactOccurred(); return }

        switch body["theme"] as? String {
        case "dark": view.window?.overrideUserInterfaceStyle = .dark
        case "light": view.window?.overrideUserInterfaceStyle = .light
        default: view.window?.overrideUserInterfaceStyle = .unspecified
        }
        rebuildTabs(body["tabs"] as? [String] ?? tabIDs)
        let current = body["tab"] as? String ?? "today"
        if let tab = tab(forIdentifier: current), selectedTab !== tab { selectedTab = tab }
        styleProfile(letter: body["letter"] as? String ?? "K", open: current == "profil")

        let time = body["rest"] as? String ?? ""
        if time.isEmpty {
            if bottomAccessory != nil { setBottomAccessory(nil, animated: true) }
        } else {
            restBar.session = body["session"] as? Bool ?? false
            restBar.time = time
            if bottomAccessory == nil { setBottomAccessory(UITabAccessory(contentView: restBar), animated: true) }
        }

        let nowCovered = body["covered"] as? Bool ?? false
        if nowCovered != covered {
            covered = nowCovered
            setTabBarHidden(covered, animated: true)
            UIView.animate(withDuration: 0.25) { self.profile.alpha = self.covered ? 0 : 1 }
        }
    }

    private func styleProfile(letter: String, open: Bool) {
        var c: UIButton.Configuration = open ? .prominentGlass() : .glass()
        c.cornerStyle = .capsule
        c.contentInsets = .zero
        c.baseForegroundColor = open ? .black : .label
        if open { c.baseBackgroundColor = accent }
        c.attributedTitle = AttributedString(letter, attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 17, weight: .semibold)]))
        profile.configuration = c
        profile.accessibilityLabel = open ? "Fermer mon profil" : "Mon profil et réglages"
    }
}

/// Bandeau de repos posé au-dessus des onglets, comme le mini-lecteur de Musique.
final class RestBar: UIView {
    var onOpen: (() -> Void)?
    var onSkip: (() -> Void)?
    var time = "" { didSet { timeLabel.text = time; accessibilityLabel = "\(title.text ?? "") \(time)" } }
    var session = false { didSet { title.text = session ? "Séance" : "Repos"; skip.isHidden = session } }
    private let timeLabel = UILabel()
    private let title = UILabel()
    private let skip = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        let icon = UIImageView(image: UIImage(systemName: "timer"))
        icon.tintColor = accent
        icon.setContentHuggingPriority(.required, for: .horizontal)
        title.text = "Repos"
        title.font = .systemFont(ofSize: 15, weight: .medium)
        title.textColor = .secondaryLabel
        title.setContentHuggingPriority(.required, for: .horizontal)
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 19, weight: .bold)
        skip.setTitle("Passer", for: .normal)
        skip.setTitleColor(.label, for: .normal)
        skip.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        skip.setContentHuggingPriority(.required, for: .horizontal)
        skip.addAction(UIAction { [weak self] _ in self?.onSkip?() }, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [icon, title, timeLabel, skip])
        row.spacing = 10
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(open)))
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func open() { onOpen?() }
}
