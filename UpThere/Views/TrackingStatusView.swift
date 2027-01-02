import SwiftUI

/// Fills the empty flight list with the reason why there are no flights
struct TrackingStatusPlaceholder: View {
    let status: TrackingStatus
    
    var body: some View {
        ContentUnavailableView {
            if status.isInProgress {
                ProgressView()
                    .controlSize(.large)
                Text(status.title)
            } else {
                Label(status.title, systemImage: status.systemImage)
            }
        } description: {
            if let message = status.message {
                Text(message)
            }
        } actions: {
            if status.offersLocationSettings {
                LocationSettingsButton()
            }
        }
    }
}

/// Compact version for the bottom of the map
struct TrackingStatusBanner: View {
    let status: TrackingStatus
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                if status.isInProgress {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: status.systemImage)
                }
                Text(status.title)
                    .fontWeight(.semibold)
            }
            if let message = status.message {
                Text(message)
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }
            if status.offersLocationSettings {
                LocationSettingsButton()
            }
        }
        .padding()
        .frame(maxWidth: 400)
        .fixedSize(horizontal: status.message == nil, vertical: true)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Opens the system settings where location access can be allowed
private struct LocationSettingsButton: View {
    @Environment(\.openURL) private var openURL
    
    var body: some View {
        Button("Open Settings") {
            if let url = Self.settingsURL {
                openURL(url)
            }
        }
        .buttonStyle(.borderedProminent)
    }
    
    private static var settingsURL: URL? {
        #if os(macOS)
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
        #else
        URL(string: UIApplication.openSettingsURLString)
        #endif
    }
}

/// Says how old the shown flights are, and counts on by itself
struct OldFlightsText: View {
    let date: Date
    
    var body: some View {
        TimelineView(.periodic(from: .now, by: 10)) { context in
            Text("Not current: flights from \(Self.age(of: date, now: context.date))")
        }
    }
    
    static func age(of date: Date, now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        return minutes < 1 ? "less than 1 min ago" : "\(minutes) min ago"
    }
}
