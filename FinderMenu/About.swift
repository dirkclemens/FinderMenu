import AboutKit
import Foundation

extension AboutConfiguration {
    /// Contents of the “About FinderMenu” window (AboutKit).
    static let app = AboutConfiguration(
        tagline: String(localized: "More functions in the Finder’s context menu – copy paths, open in Terminal, new files, symbolic links and more."),
        links: [
            .sourceCode(URL(string: "https://github.com/dirkclemens/FinderMenu")!),
            .website(URL(string: "https://www.adcore.de/public/FinderMenu/landing.html")!),
            .feedback(URL(string: "https://github.com/dirkclemens/FinderMenu/issues")!)
        ],
        license: "PolyForm Noncommercial 1.0.0",
        publisher: "adcore.de",
        copyright: "© 2026 Dirk Clemens"
    )
}
