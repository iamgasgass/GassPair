import SwiftUI
import GassPairFFI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    /// The device-initiated "Pair with …" entry in Settings › Developer Mode
    /// exists from iOS 27. Older systems can still host pairing for another device.
    static var thisDeviceCanSelfPair: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0))
    }

    @ObservedObject private var service = OnDevicePairingService.shared
    @ObservedObject private var muxCompanion = IntegratedUsbmuxdCompanion.shared
    @State private var appleTVPIN = ""
    @State private var pairingAppleTV = false
    @AppStorage("keepAliveAudio") private var keepAliveAudio = true
    @AppStorage("keepAliveLocation") private var keepAliveLocation = true
    @FocusState private var pinFieldFocused: Bool
    @State private var showingLockdownFileImporter = false
    @State private var showingIntegratedCompanion = false
    @State private var lockdownImportMessage: String?
    @State private var lockdownImportSucceeded = false
    @State private var lockdownPairingLoaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                appIcon
                    .padding(.top, 40)

                Text("GassPair")
                    .font(.largeTitle.bold())

                content
                    .frame(maxWidth: 340)
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .animation(.default, value: service.phase)
        .fileImporter(isPresented: $showingLockdownFileImporter,
                      allowedContentTypes: [.propertyList, .xml, .data],
                      allowsMultipleSelection: false) { result in
            importLockdownPairingFile(result)
        }
        .sheet(isPresented: $showingIntegratedCompanion) {
            NavigationStack {
                IntegratedUsbmuxdCompanionView()
            }
        }
        .onAppear {
            lockdownPairingLoaded = FileManager.default.fileExists(atPath: importedLockdownFileURL.path)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch service.phase {
        case .idle:
            VStack(spacing: 20) {
                Button {
                    pairingAppleTV = false
                    service.start(discoverAppleTVs: false)
                } label: {
                    Label("Pair iPhone or iPad", systemImage: "iphone")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .pillButton()
                .controlSize(.large)

                Button {
                    pairingAppleTV = true
                    service.start(advertisePhone: false)
                } label: {
                    Label("Pair Apple TV", systemImage: "appletv")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .pillButton()
                .controlSize(.large)

                if !Self.thisDeviceCanSelfPair {
                    selfPairNotice
                }

                integratedUsbmuxdCard

                keepAliveOptions
            }

        case .discovering:
            if pairingAppleTV {
                VStack(spacing: 16) {
                    Text("Choose an Apple TV")
                        .font(.headline)
                    Text("On Apple TV, open **Settings › Remotes and Devices › Remote App and Devices** and keep that screen open.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    if service.appleTVDevices.isEmpty {
                        ProgressView("Looking for Apple TVs…")
                    } else {
                        ForEach(service.appleTVDevices) { device in
                            Button {
                                appleTVPIN = ""
                                service.pairAppleTV(device)
                            } label: {
                                Label(device.name, systemImage: "appletv")
                                    .frame(maxWidth: .infinity)
                            }
                            .pillButton()
                            .controlSize(.large)
                        }
                    }

                    HStack(spacing: 12) {
                        Button("Refresh") {
                            service.cancel()
                            pairingAppleTV = true
                            service.start(advertisePhone: false)
                        }
                        .pillButton()
                        cancelButton
                    }
                }
            } else {
                VStack(spacing: 16) {
                    ProgressView()
                    Text("Waiting for a device to connect…")
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 12) {
                        Text(Self.thisDeviceCanSelfPair
                             ? "On this device or another iPhone/iPad:"
                             : "On the iPhone/iPad to pair (iOS 27 or later):")
                            .font(.subheadline.weight(.semibold))
                        guideStep(1, "Open the **Settings** app on the device being paired")
                        guideStep(2, "Go to **Privacy & Security › Developer Mode**")
                        guideStep(3, "Tap **Pair with \(service.hostname)**")
                        guideStep(4, "Enter the code shown by GassPair or in its notification")
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(cornerRadius: 20)

                    Text("For this device, GassPair stays active while you open Settings. For another device, keep this screen open to see its code.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 12) {
                        Button("Restart") {
                            service.cancel()
                            pairingAppleTV = false
                            service.start(discoverAppleTVs: false)
                        }
                        .pillButton()
                        cancelButton
                    }
                }
            }

        case .waiting:
            VStack(spacing: 16) {
                ProgressView()
                Text(service.mode == .appleTV
                     ? "Pairing with \(service.selectedAppleTVName ?? "Apple TV")…"
                     : "Confirming the iPhone or iPad pairing…")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                cancelButton
            }

        case .pin(let pin):
            VStack(spacing: 16) {
                Text(service.mode == .localDevice
                     ? "Enter this code in Settings on this device"
                     : "Enter this code on the other device")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Text(pin)
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .tracking(8)
                    .textSelection(.enabled)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .glassCapsule()
                Text("Settings › Privacy & Security › Developer Mode › Pair with \(service.hostname)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ProgressView()
                cancelButton
            }

        case .appleTVPIN:
            VStack(spacing: 16) {
                Text("Pair with \(service.selectedAppleTVName ?? "Apple TV")")
                    .font(.headline)
                Text("Enter the six-digit code shown on your Apple TV.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                TextField("Six-digit code", text: $appleTVPIN)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .focused($pinFieldFocused)
                    .onChange(of: appleTVPIN) { newValue in
                        appleTVPIN = String(newValue.filter { $0 >= "0" && $0 <= "9" }.prefix(6))
                    }
                    .padding()
                    .glassCard(cornerRadius: 16)
                Button("Pair") {
                    service.submitAppleTVPIN(appleTVPIN)
                    appleTVPIN = ""
                }
                .pillButton()
                .controlSize(.large)
                .disabled(appleTVPIN.count != 6)
                cancelButton
            }
            .onAppear {
                appleTVPIN = ""
                pinFieldFocused = true
            }

        case .success(let name, let model, let isLocal):
            VStack(spacing: 12) {
                Label("Paired", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .font(.title3.bold())
                if !name.isEmpty || !model.isEmpty {
                    Text([name, model].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let exportURL = service.exportURL {
                    exportButton(for: exportURL)
                        .padding(.top, 4)
                }
                if isLocal {
                    Text("Also available in **Files › On My iPhone › GassPair**.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button("Done") { service.reset() }
                    .pillButton()
            }

        case .failed(let message):
            VStack(spacing: 10) {
                Label("Failed", systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                    .font(.title3.bold())
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                Button("Try Again") { service.reset() }
                    .pillButton()
                    .controlSize(.large)
                    .padding(.top, 4)
            }
        }
    }

    private var integratedUsbmuxdCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: muxCompanion.statusSymbol)
                    .font(.title3)
                    .foregroundStyle(muxCompanion.statusTint)
                    .frame(width: 44, height: 44)
                    .glassCircle()
                VStack(alignment: .leading, spacing: 2) {
                    Text("usbmuxd (integrated)")
                        .font(.headline)
                    Text(muxCompanion.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Text("Built into GassPair, no Mac needed. Import the Lockdown.plist: the device is found, the RPPairing record is created and independently verified automatically.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                showingIntegratedCompanion = true
            } label: {
                Label("Open usbmuxd (integrated)", systemImage: "cable.connector")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .prominentPillButton()
            .controlSize(.large)
            Button {
                showingLockdownFileImporter = true
            } label: {
                Label(lockdownPairingLoaded ? "Replace Lockdown.plist" : "Import Lockdown.plist",
                      systemImage: "doc.badge.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .pillButton()
            .disabled(muxCompanion.isBusy)
            if let lockdownImportMessage {
                Text(lockdownImportMessage)
                    .font(.caption)
                    .foregroundStyle(lockdownImportSucceeded ? .green : .orange)
                    .textSelection(.enabled)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }

    private var importedLockdownFileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("lockdown_pairing_imported.plist")
    }

    private func importLockdownPairingFile(_ result: Result<[URL], Error>) {
        do {
            guard let source = try result.get().first else { return }
            let scoped = source.startAccessingSecurityScopedResource()
            defer { if scoped { source.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: source, options: [.mappedIfSafe])
            try IntegratedUsbmuxdCompanion.storeLockdown(data)
            lockdownPairingLoaded = true
            lockdownImportSucceeded = true
            lockdownImportMessage = "Lockdown pairing record imported. The integrated usbmuxd companion is starting automatically."
            IntegratedUsbmuxdCompanion.shared.lockdownImported()
            showingIntegratedCompanion = true
        } catch {
            lockdownPairingLoaded = false
            lockdownImportSucceeded = false
            lockdownImportMessage = error.localizedDescription
        }
    }


    private var cancelButton: some View {
        Button("Cancel", role: .cancel) { service.cancel() }
            .pillButton()
    }

    private func exportButton(for url: URL) -> some View {
        ShareLink(item: url) {
            Label("Export Pairing File", systemImage: "square.and.arrow.up")
                .frame(maxWidth: .infinity)
        }
        .pillButton()
        .controlSize(.large)
    }

    private var selfPairNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("This iPhone runs iOS \(UIDevice.current.systemVersion)", systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
            Text("Apple added **Pair with…** in Developer Mode only in iOS 27, so this device can't pair to itself. From here you can pair an **Apple TV**, or host pairing for **another iPhone/iPad on iOS 27+** on the same Wi-Fi.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }

    private var keepAliveOptions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Background keep-alive")
                .font(.subheadline.weight(.semibold))
            Toggle("Silent audio", isOn: $keepAliveAudio)
                .onChange(of: keepAliveAudio) { enabled in
                    handleAudioKeepAliveChange(enabled)
                }
            Toggle("Location", isOn: $keepAliveLocation)
                .onChange(of: keepAliveLocation) { enabled in
                    handleLocationKeepAliveChange(enabled)
                }
            Text("Keeps GassPair running while you enter the code in Settings. Silent audio is recommended.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }

    private func handleAudioKeepAliveChange(_ enabled: Bool) {
        if !enabled, !keepAliveLocation {
            keepAliveLocation = true
            BackgroundLocationManager.shared.requestAuthorizationIfNeeded()
        }
        BackgroundAudioManager.shared.configurationDidChange()
        BackgroundLocationManager.shared.configurationDidChange()
    }

    private func handleLocationKeepAliveChange(_ enabled: Bool) {
        if enabled {
            BackgroundLocationManager.shared.requestAuthorizationIfNeeded()
        } else if !keepAliveAudio {
            keepAliveAudio = true
        }
        BackgroundAudioManager.shared.configurationDidChange()
        BackgroundLocationManager.shared.configurationDidChange()
    }

    private var appIcon: some View {
        Image("AppLogo")
            .resizable()
            .scaledToFit()
            .frame(width: 116, height: 116)
    }

    private func guideStep(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(.tint, in: Circle())
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    ContentView()
}

// MARK: - iOS 16-compatible styling (Liquid Glass on iOS 26+)

extension View {
    @ViewBuilder
    func pillButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    func glassCard(cornerRadius: CGFloat) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .capsule)
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}
