import Foundation
import SwiftUI

final class AboutModel: ObservableObject {
    typealias Check = (_ version: String, _ completion: @escaping (Result<UpdateOutcome, UpdateError>) -> Void) -> URLSessionDataTask?

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String, pageURL: URL)
        case failed(message: String)
    }

    let version: String
    let build: String
    @Published private(set) var state: State = .idle
    private var task: URLSessionDataTask?
    private let check: Check

    init(version: String, build: String, check: @escaping Check) {
        self.version = version
        self.build = build
        self.check = check
    }

    convenience init(bundle: Bundle = .main) {
        let info = bundle.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info["CFBundleVersion"] as? String ?? ""
        self.init(version: version, build: build) { version, completion in
            UpdateChecker.check(currentVersion: version, completion: completion)
        }
    }

    func checkForUpdates() {
        guard state != .checking else { return }
        state = .checking
        task = check(version) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(.upToDate):
                self.state = .upToDate
            case .success(.available(let release)):
                self.state = .available(version: release.version.description, pageURL: release.pageURL)
            case .failure(let error):
                self.state = .failed(message: error.message)
            }
        }
    }

    deinit { task?.cancel() }
}

struct AboutView: View {
    @ObservedObject var model: AboutModel

    private var versionText: String {
        model.build.isEmpty ? "Version \(model.version)" : "Version \(model.version) (build \(model.build))"
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 88, height: 88)
            VStack(spacing: 4) {
                Text("DynamicTouchPad").font(.title2.bold())
                Text(versionText).font(.callout).foregroundStyle(.secondary).monospacedDigit()
                Text("Edge gestures for brightness, volume and playback.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Divider()
            updateStatus
            Divider()
            HStack(spacing: 18) {
                Button("GitHub") { open(UpdateChecker.repositoryPage) }
                Button("Releases") { open(UpdateChecker.releasesPage) }
            }.font(.callout)
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            Text("Update checks are manual: the app contacts GitHub only when you click Check for Updates.")
                .font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .frame(width: 390)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var updateStatus: some View {
        VStack(spacing: 10) {
            Group {
                switch model.state {
                case .idle:
                    Text("Check GitHub for the latest release.")
                        .foregroundStyle(.secondary)
                case .checking:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Checking for updates…")
                    }
                case .upToDate:
                    Label("You're up to date.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .available(let version, _):
                    Label("Version \(version) is available.", systemImage: "arrow.down.circle.fill")
                case .failed(let message):
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.callout)
            .frame(minHeight: 34, alignment: .center)

            HStack(spacing: 12) {
                Button("Check for Updates…") { model.checkForUpdates() }
                    .disabled(model.state == .checking)
                if case .available(_, let pageURL) = model.state {
                    Button("Download…") { open(pageURL) }
                }
            }
        }
    }

    private func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}
