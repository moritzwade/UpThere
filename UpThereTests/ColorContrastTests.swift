import SwiftUI
import Testing

@testable import UpThere

/// Contrast after WCAG: 4.5:1 for text, 3:1 for icons
@MainActor
struct ColorContrastTests {
    private func resolved(_ color: Color, _ scheme: ColorScheme) -> Color.Resolved {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        return color.resolve(in: environment)
    }
    
    private func luminance(_ color: Color.Resolved) -> Double {
        0.2126 * Double(color.linearRed) + 0.7152 * Double(color.linearGreen) + 0.0722 * Double(color.linearBlue)
    }
    
    private func contrast(_ first: Color, _ second: Color, _ scheme: ColorScheme) -> Double {
        let values = [luminance(resolved(first, scheme)), luminance(resolved(second, scheme))].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }
    
    @Test(arguments: AltitudeBand.allCases)
    func testPlaneIsVisibleOnTheMarker(band: AltitudeBand) {
        #expect(contrast(band.symbolColor, band.color, .light) >= 4.5)
        #expect(contrast(band.symbolColor, band.color, .dark) >= 4.5)
    }
    
    @Test(arguments: [Color.highlight, Color("AccentColor")])
    func testColorsAreReadableOnTheBackground(color: Color) {
        #expect(contrast(color, .white, .light) >= 4.5)
        #expect(contrast(color, .black, .dark) >= 4.5)
    }
}
