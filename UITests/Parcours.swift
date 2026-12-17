import XCTest

/// Parcours automatique sur le profil démo : mêmes gestes pour la coque en verre et pour la version web actuelle.
final class Parcours: XCTestCase {
    private var app: XCUIApplication!
    private var prefix = ""

    override func setUp() { continueAfterFailure = true }

    private func start(_ label: String, classic: Bool, theme: String = "light", js: String = "", args: [String] = []) {
        prefix = label
        app = XCUIApplication()
        app.launchArguments = (classic ? ["-classic"] : []) + args
        app.launchEnvironment["KTX_JS"] = "startQuickDemo();K.profiles.active().tips={seen:{},off:true};K.db.save();K.tips.hide();K.theme.set('\(theme)');" + js + ";document.title = 'sw:' + ('serviceWorker' in navigator);"
        app.launch()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 30))
        sleep(10)
    }

    private func shot(_ step: String) {
        guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return XCTFail("SHOTS manquant") }
        let file = URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)_\(step).png")
        do { try XCUIScreen.main.screenshot().pngRepresentation.write(to: file) } catch { XCTFail("\(error)") }
    }

    private func drag(_ from: CGFloat, _ to: CGFloat) {
        let w = app.windows.firstMatch
        w.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
            .press(forDuration: 0.05, thenDragTo: w.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)),
                   withVelocity: 450, thenHoldForDuration: 0.1)
        sleep(1)
    }

    private func tour(classic: Bool) {
        shot("1_accueil")
        drag(0.75, 0.55); shot("2_defile")
        drag(0.75, 0.35); shot("3_defile_plus")
        drag(0.35, 0.85); drag(0.35, 0.85); shot("3b_remonte")
        for (i, label) in ["Entraînement", "Nutrition", "Progrès"].enumerated() {
            let b = (classic ? app.webViews.buttons : app.tabBars.buttons)[label].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 5), "onglet \(label) introuvable")
            b.tap(); sleep(2)
            shot("\(4 + i)_\(["entrainement", "nutrition", "progres"][i])")
            if i == 1 { drag(0.7, 0.45); shot("5b_nutrition_defile"); drag(0.35, 0.85) }
        }
        let p = classic ? app.webViews.buttons["Mon profil et réglages"].firstMatch : app.buttons["profil"]
        XCTAssertTrue(p.waitForExistence(timeout: 5)); p.tap(); sleep(2)
        shot("7_profil")
    }

    func testVerreSombre() { start("verre-sombre", classic: false, theme: "dark"); tour(classic: false) }
    func testVerreClair() { start("verre-clair", classic: false); tour(classic: false) }
    func testWebSombre() { start("web-sombre", classic: true, theme: "dark"); tour(classic: true) }
    func testWebClair() { start("web-clair", classic: true); tour(classic: true) }

    /// Repos en cours, puis une fenêtre du bas : le bandeau apparaît, la barre d'onglets s'efface.
    func testVerreRepos() { repos("verre-repos", []) }
    func testVerreReposMarges() { repos("verre-repos-marges", ["-marges"]) }
    private func repos(_ label: String, _ args: [String]) {
        start(label, classic: false, js: "K.timer.start(90)", args: args)
        shot("1_bandeau")
        drag(0.75, 0.45); shot("2_bandeau_reduit")
        drag(0.35, 0.85)
        app.staticTexts["Repos"].firstMatch.tap(); sleep(2)
        shot("3_feuille_repos")
    }
    /// Séance commencée puis quittée : le bandeau ramène dans la séance.
    func testVerreSeance() {
        start("verre-seance", classic: false, theme: "dark",
              js: "K.sessions.start(K.profiles.active(),0,{});K.db.save();switchTab('seance');setTimeout(()=>switchTab('today'),1500)")
        shot("1_bandeau")
        drag(0.75, 0.45); shot("2_bandeau_reduit")
        drag(0.35, 0.85)
        let bar = app.staticTexts["Séance"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "bandeau Séance introuvable")
        bar.tap(); sleep(2)
        shot("3_retour_seance")
    }
    func testVerreIcones() {
        start("verre-icones", classic: false, args: ["-icones"])
        shot("1_accueil")
    }
    func testVerreFenetre() {
        start("verre-fenetre", classic: false, js: "openProfileSwitcher()")
        shot("1_fenetre")
    }
}
