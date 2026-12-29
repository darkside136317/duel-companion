import XCTest

/// Adds the web version to the home screen and walks through it, as somebody
/// with an iPhone would. The page draws itself, so taps go by position.
final class HomeScreenTest: XCTestCase {
  let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
  let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  let web = XCUIApplication(bundleIdentifier: "com.apple.webapp")
  let folder = URL(fileURLWithPath: "/tmp/web_phone")

  /// Where the page starts on the screen, and its size.
  var top: CGFloat = 0
  var size = CGSize(width: 402, height: 778)

  func shot(_ name: String) {
    let png = XCUIScreen.main.screenshot().pngRepresentation
    try? png.write(to: folder.appendingPathComponent("shots/\(name).png"))
  }

  func note(_ name: String, _ text: String) {
    let file = folder.appendingPathComponent("shots/\(name).txt")
    try? text.write(to: file, atomically: true, encoding: .utf8)
  }

  /// What the page told serve.py last.
  func page() -> [String: Any] {
    guard let data = try? Data(contentsOf: folder.appendingPathComponent("page.json")) else { return [:] }
    return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
  }

  func wait(_ seconds: Double, for done: () -> Bool = { false }) {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end && !done() { Thread.sleep(forTimeInterval: 0.5) }
  }

  func tap(_ x: CGFloat, _ y: CGFloat, wait seconds: Double = 1.5) {
    board.coordinate(withNormalizedOffset: .zero)
      .withOffset(CGVector(dx: x, dy: top + y)).tap()
    wait(seconds)
  }

  func openTab(_ index: Int) {
    tap(size.width * (CGFloat(index) + 0.5) / 5, size.height - 45)
  }

  func type(_ text: String) {
    for letter in text {
      let key = web.keyboards.keys[String(letter)]
      if key.waitForExistence(timeout: 3) { key.tap() }
    }
    wait(3)
  }

  func find(_ app: XCUIApplication, _ names: [String]) -> XCUIElement {
    app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier IN %@ OR label IN %@", names, names))
      .firstMatch
  }

  func openIcon() {
    XCUIDevice.shared.press(.home)
    wait(2)
    let icon = board.icons["Duel Companion"]
    _ = icon.waitForExistence(timeout: 10)
    // New icons go to the next page when the first one is full.
    for _ in 0..<3 where !icon.isHittable {
      board.swipeLeft()
      wait(1.5)
    }
    shot("05-icon")
    icon.tap()
  }

  func testHomeScreen() throws {
    continueAfterFailure = true
    XCUIDevice.shared.system.open(URL(string: "http://localhost:8000/duel-companion/")!)
    wait(25) { page()["first"] != nil }
    wait(3)
    shot("01-safari")
    note("01-safari", safari.debugDescription)

    // Safari hides sharing in a menu on small screens.
    var share = find(safari, ["ShareButton", "Share"])
    if !share.waitForExistence(timeout: 3) {
      find(safari, ["MoreMenuButton", "PageFormatMenuButton", "More", "Page Menu"]).tap()
      wait(2)
      shot("02-menu")
      note("02-menu", safari.debugDescription)
      share = find(safari, ["ShareButton", "Share"])
    }
    share.tap()
    wait(3)
    shot("03-share")
    note("03-share", safari.debugDescription)
    let add = find(safari, ["Add to Home Screen"])
    let more = find(safari, ["View More"])
    if !add.exists && more.exists {
      more.tap()
      wait(2)
    }
    for _ in 0..<4 where !(add.exists && add.isHittable) {
      safari.swipeUp()
      wait(1)
    }
    add.tap()
    let confirm = safari.buttons["Add"]
    wait(20) { confirm.exists && confirm.isEnabled }
    wait(1)
    shot("04-add")
    note("04-add", safari.debugDescription)
    confirm.tap()
    wait(3)

    try? FileManager.default.removeItem(at: folder.appendingPathComponent("page.json"))
    openIcon()
    wait(25) { page()["standalone"] as? Bool == true && page()["first"] != nil }
    wait(2)
    shot("05-app")
    note("05-app", "\(web.state.rawValue)\n\(web.debugDescription)")
    let now = page()
    XCTAssertEqual(now["standalone"] as? Bool, true, "It opens as an app")
    let screen = XCUIScreen.main.screenshot().image.size
    size = CGSize(width: now["width"] as? Double ?? 402, height: now["height"] as? Double ?? 778)
    // Without a full-screen page, the clock stays above it.
    top = size.height >= screen.height ? 0 : 62
    note("05-size", "screen \(screen) page \(size) \(now)")

    tap(95, (size.height - 80) / 2 + 114, wait: 2)
    shot("06-download")
    wait(240) { page()["cards"] as? Bool == true }
    XCTAssertEqual(page()["cards"] as? Bool, true, "It gets the cards")
    wait(10)
    shot("07-cards")

    tap(150, 29, wait: 3)
    shot("08-keyboard")
    note("08-keyboard", web.debugDescription)
    type("chaos")
    shot("09-chaos")
    tap(200, 190, wait: 5)
    shot("10-card")
    tap(size.width * 5 / 6, 80, wait: 9)
    shot("11-rulings")
    tap(28, 28)

    openTab(1)
    wait(6)
    shot("12-sets")
    tap(200, 215, wait: 9)
    shot("13-set")
    tap(28, 28)

    openTab(2)
    tap(size.width - 80, size.height - 125, wait: 3)
    type("thu")
    shot("14-new-deck")
    web.keyboards.buttons.matching(NSPredicate(format: "label IN {'done','return','Done','Return'}"))
      .firstMatch.tap()
    wait(3)
    shot("15-deck")
    XCTAssertEqual(page()["decks"] as? Int, 1, "It keeps the deck")
    tap(28, 28)

    openTab(3)
    shot("16-duel")
    openTab(4)
    shot("17-settings")

    // The app has to open from what the phone kept.
    web.terminate()
    FileManager.default.createFile(atPath: folder.appendingPathComponent("closed").path, contents: nil)
    try? FileManager.default.removeItem(at: folder.appendingPathComponent("page.json"))
    openIcon()
    wait(12)
    shot("18-without-server")
    openTab(2)
    shot("19-deck-kept")
  }
}
