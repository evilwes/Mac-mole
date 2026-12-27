import Foundation
import SwiftUI
import AppKit

// Mole.app — gratis grafische schil om de open-source Mole CLI (mo)
// van tw93 (https://github.com/tw93/Mole, GPL-3.0), gemaakt voor Wesley.
// Werkt op MacBook Air M4 en Mac mini M4 (Apple Silicon, macOS 13+).
//
// Veiligheid: opruimen en optimaliseren draaien altijd eerst als
// --dry-run; pas na expliciete bevestiging start de echte run.
// Apps verwijderen gebeurt in Terminal, waar Mole zelf een preview
// met bevestiging toont. Deze app verwijdert zelf nooit bestanden
// en vraagt nooit om een wachtwoord; Mole vraagt zelf om admin
// als dat nodig is (in Terminal of via een systeemvenster).

// Geen @main: dit bestand heet main.swift en @main mag niet in een
// module met top-level code. Onderaan staat MoleApp.main() als start.
struct MoleApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 760, minHeight: 560)
        }
    }
}

// MARK: - Procesuitvoering

final class CommandRunner: ObservableObject {
    @Published var output: String = ""
    @Published var isRunning = false
    @Published var lastExitCode: Int32?

    private var process: Process?
    private var stdinPipe: Pipe?

    static func environment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        env["PATH"] = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        env["TERM"] = "dumb"
        env["NO_COLOR"] = "1"
        return env
    }

    func run(executable: String, arguments: [String], title: String) {
        guard !isRunning else { return }
        output = "▶ \(title)\n"
        lastExitCode = nil
        isRunning = true

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        proc.environment = Self.environment()
        let outPipe = Pipe()
        let inPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = outPipe
        proc.standardInput = inPipe
        stdinPipe = inPipe
        process = proc

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                self.output += stripANSI(text)
                if self.output.count > 200_000 {
                    self.output = String(self.output.suffix(150_000))
                }
            }
        }
        proc.terminationHandler = { [weak self] finished in
            outPipe.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRunning = false
                self.lastExitCode = finished.terminationStatus
                self.output += "\n■ Klaar (exitcode \(finished.terminationStatus))\n"
            }
        }
        do {
            try proc.run()
        } catch {
            isRunning = false
            output += "Kon niet starten: \(error.localizedDescription)\n"
        }
    }

    /// Antwoord sturen als Mole tijdens een echte run iets vraagt.
    func send(_ text: String) {
        guard isRunning, let handle = stdinPipe?.fileHandleForWriting else { return }
        handle.write(Data((text + "\n").utf8))
        output += "↳ \(text.isEmpty ? "Enter" : text)\n"
    }

    func stop() {
        process?.terminate()
    }
}

/// Eenmalig commando uitvoeren en alle uitvoer teruggeven (voor JSON).
func runCapturing(executable: String, arguments: [String],
                  completion: @escaping (Data, Int32) -> Void) {
    DispatchQueue.global(qos: .userInitiated).async {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        proc.environment = CommandRunner.environment()
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
        } catch {
            DispatchQueue.main.async { completion(Data(), -1) }
            return
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        DispatchQueue.main.async { completion(data, proc.terminationStatus) }
    }
}

/// Interactieve Mole-commando's (uninstall/analyze/status-TUI) openen
/// in Terminal, waar Mole zelf preview en bevestiging regelt.
func openInTerminal(_ command: String) {
    let home = NSHomeDirectory()
    let full = "export PATH=\"\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH\"; \(command)"
    let escaped = full
        .replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "\"", with: "\\\"")
    let script = "tell application \"Terminal\"\nactivate\ndo script \"\(escaped)\"\nend tell"
    var error: NSDictionary?
    NSAppleScript(source: script)?.executeAndReturnError(&error)
}

// MARK: - Hoofdvenster

struct ContentView: View {
    @State private var molePath: String?
    @State private var moleVersion: String = ""
    @StateObject private var installRunner = CommandRunner()

    var body: some View {
        Group {
            if let molePath {
                TabView {
                    StatusView(molePath: molePath, version: moleVersion)
                        .tabItem { Label("Status", systemImage: "gauge.with.dots.needle.50percent") }
                    DiskView(molePath: molePath)
                        .tabItem { Label("Schijf", systemImage: "internaldrive") }
                    ActionView(
                        molePath: molePath,
                        title: "Opruimen",
                        explanation: "Mole ruimt caches, logs en restjes van verwijderde apps op. "
                            + "Eerst zie je met een dry-run precies wat er weg zou gaan; "
                            + "er wordt dan nog niets verwijderd. Pas daarna kun je bevestigen.",
                        dryRun: .cleanDryRun, real: .cleanReal)
                        .tabItem { Label("Opruimen", systemImage: "sparkles") }
                    AppsView(molePath: molePath)
                        .tabItem { Label("Apps", systemImage: "square.grid.2x2") }
                    ActionView(
                        molePath: molePath,
                        title: "Optimaliseren",
                        explanation: "Mole ververst onder andere Finder-, netwerk- en database-caches. "
                            + "Ook hier eerst een dry-run, daarna pas echt uitvoeren na je bevestiging.",
                        dryRun: .optimizeDryRun, real: .optimizeReal)
                        .tabItem { Label("Optimaliseren", systemImage: "wrench.and.screwdriver") }
                }
            } else {
                InstallView(runner: installRunner) { checkMole() }
            }
        }
        .onAppear { checkMole() }
    }

    func checkMole() {
        let home = NSHomeDirectory()
        molePath = moleCandidatePaths(home: home)
            .first { FileManager.default.isExecutableFile(atPath: $0) }
        if let molePath {
            runCapturing(executable: molePath, arguments: MoleAction.version.arguments) { data, _ in
                moleVersion = stripANSI(String(data: data, encoding: .utf8) ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
    }
}

// MARK: - Installatie (alleen als Mole nog ontbreekt)

struct InstallView: View {
    @ObservedObject var runner: CommandRunner
    let onInstalled: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("🐹 Mole installeren").font(.largeTitle).bold()
            Text("Deze app is een gratis grafische schil om de open-source Mole CLI "
                 + "(tw93/Mole, GPL-3.0). Mole zelf staat nog niet op deze Mac.")
            Text("Met de knop hieronder draait het officiële installatiescript van Mole "
                 + "en komt het programma in ~/.local/bin te staan. Daar is geen "
                 + "administrator-wachtwoord voor nodig.")
                .foregroundColor(.secondary)
            HStack {
                Button("Installeer Mole") {
                    runner.run(executable: "/bin/bash",
                               arguments: ["-c", moleInstallCommand(home: NSHomeDirectory())],
                               title: "Mole installeren in ~/.local/bin")
                }
                .buttonStyle(.borderedProminent)
                .disabled(runner.isRunning)
                if runner.isRunning { ProgressView().controlSize(.small) }
                if !runner.isRunning, runner.lastExitCode == 0 {
                    Button("Ga verder") { onInstalled() }
                        .buttonStyle(.borderedProminent)
                }
            }
            ConsoleView(text: runner.output)
        }
        .padding(20)
    }
}

// MARK: - Status

struct StatusView: View {
    let molePath: String
    let version: String
    @State private var snapshot: StatusSnapshot?
    @State private var diskFree: Int64 = 0
    @State private var diskTotal: Int64 = 0
    // Niet private: een private stored property maakt de memberwise
    // initializer van StatusView privé en onbereikbaar vanuit ContentView.
    let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("🐹 Mole").font(.largeTitle).bold()
                if !version.isEmpty {
                    Text(version).foregroundColor(.secondary)
                }
                Spacer()
                Button("Live dashboard in Terminal") { openInTerminal("mo status") }
            }
            if let snapshot {
                if let health = snapshot.healthScore {
                    MetricRow(label: "Gezondheidsscore", percent: Double(health),
                              detail: "\(health) / 100")
                }
                if let cpu = snapshot.cpuPercent {
                    MetricRow(label: "CPU", percent: cpu,
                              detail: String(format: "%.1f%%", cpu)
                                  .replacingOccurrences(of: ".", with: ","))
                }
                if let mem = snapshot.memoryUsedPercent {
                    MetricRow(label: "Geheugen", percent: mem,
                              detail: "\(formatBytes(snapshot.memoryUsed ?? 0)) van "
                                  + "\(formatBytes(snapshot.memoryTotal ?? 0))")
                }
                if let uptime = snapshot.uptime {
                    Text("Aan sinds: \(uptime)").foregroundColor(.secondary)
                }
            } else {
                HStack { ProgressView().controlSize(.small); Text("Status ophalen…") }
            }
            if diskTotal > 0 {
                MetricRow(label: "Schijf",
                          percent: Double(diskTotal - diskFree) / Double(diskTotal) * 100,
                          detail: "\(formatBytes(diskFree)) vrij van \(formatBytes(diskTotal))")
            }
            Spacer()
            Text("Status ververst elke 2 seconden via `mo status --json`. Alleen lezen, "
                 + "er wordt niets veranderd.")
                .font(.footnote).foregroundColor(.secondary)
        }
        .padding(20)
        .onAppear { refresh() }
        .onReceive(timer) { _ in refresh() }
    }

    func refresh() {
        runCapturing(executable: molePath, arguments: MoleAction.statusJSON.arguments) { data, _ in
            if let parsed = parseStatusJSON(data) { snapshot = parsed }
        }
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()) {
            diskFree = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
            diskTotal = (attrs[.systemSize] as? NSNumber)?.int64Value ?? 0
        }
    }
}

struct MetricRow: View {
    let label: String
    let percent: Double
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).bold()
                Spacer()
                Text(detail).foregroundColor(.secondary)
            }
            ProgressView(value: min(max(percent, 0), 100), total: 100)
        }
    }
}

// MARK: - Schijf analyseren

struct DiskView: View {
    let molePath: String
    @State private var entries: [DiskEntry] = []
    @State private var loading = false
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Schijf analyseren").font(.title).bold()
                Spacer()
                Button("Interactief in Terminal") { openInTerminal("mo analyze") }
                Button(loaded ? "Opnieuw scannen" : "Scan mijn thuismap") { scan() }
                    .buttonStyle(.borderedProminent)
                    .disabled(loading)
            }
            Text("De grootste mappen in je thuismap, gemeten door Mole. Alleen kijken; "
                 + "er wordt niets verwijderd.")
                .foregroundColor(.secondary)
            if loading {
                HStack { ProgressView().controlSize(.small); Text("Scannen kan even duren…") }
            }
            List(entries) { entry in
                HStack {
                    Image(systemName: entry.isDir ? "folder" : "doc")
                    Text(entry.name)
                    Spacer()
                    Text(formatBytes(entry.size)).foregroundColor(.secondary)
                }
            }
        }
        .padding(20)
    }

    func scan() {
        loading = true
        runCapturing(executable: molePath, arguments: MoleAction.analyzeJSON.arguments) { data, _ in
            entries = Array(parseAnalyzeJSON(data).prefix(30))
            loading = false
            loaded = true
        }
    }
}

// MARK: - Opruimen / Optimaliseren (dry-run eerst, dan bevestigen)

struct ActionView: View {
    let molePath: String
    let title: String
    let explanation: String
    let dryRun: MoleAction
    let real: MoleAction

    @StateObject private var runner = CommandRunner()
    @State private var dryRunDone = false
    @State private var confirmReal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title).bold()
            Text(explanation).foregroundColor(.secondary)
            HStack {
                Button("1. Eerst kijken (dry-run)") {
                    dryRunDone = false
                    runner.run(executable: molePath, arguments: dryRun.arguments,
                               title: dryRun.title)
                }
                .buttonStyle(.borderedProminent)
                .disabled(runner.isRunning)

                Button("2. Nu echt uitvoeren…") { confirmReal = true }
                    .disabled(runner.isRunning || !dryRunDone)

                if runner.isRunning {
                    ProgressView().controlSize(.small)
                    Button("Stop") { runner.stop() }
                }
            }
            if runner.isRunning {
                HStack {
                    Text("Vraagt Mole iets in de uitvoer hieronder? Antwoord dan:")
                        .font(.footnote).foregroundColor(.secondary)
                    Button("Ja (y)") { runner.send("y") }
                    Button("Nee (n)") { runner.send("n") }
                    Button("Enter") { runner.send("") }
                }
            }
            ConsoleView(text: runner.output)
        }
        .padding(20)
        .onChange(of: runner.isRunning) { running in
            if !running, runner.lastExitCode == 0, runner.output.contains("dry-run") {
                dryRunDone = true
            }
        }
        .confirmationDialog(
            "\(title) echt uitvoeren?",
            isPresented: $confirmReal, titleVisibility: .visible) {
            Button("Ja, echt uitvoeren", role: .destructive) {
                dryRunDone = false
                runner.run(executable: molePath, arguments: real.arguments, title: real.title)
            }
            Button("Annuleren", role: .cancel) {}
        } message: {
            Text("Je hebt de dry-run gezien. Mole voert het nu echt uit en verwijdert "
                 + "de getoonde bestanden. Dit kan niet ongedaan worden gemaakt.")
        }
    }
}

// MARK: - Apps

struct AppsView: View {
    let molePath: String
    @State private var apps: [AppEntry] = []
    @State private var loading = false
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Apps").font(.title).bold()
                Spacer()
                Button(loaded ? "Lijst verversen" : "Haal apps op") { load() }
                    .disabled(loading)
                Button("Apps verwijderen in Terminal…") { openInTerminal("mo uninstall") }
                    .buttonStyle(.borderedProminent)
            }
            Text("Overzicht van geïnstalleerde apps met hun grootte. Verwijderen gebeurt "
                 + "in Terminal: Mole toont daar eerst precies welke bestanden weggaan "
                 + "en vraagt om bevestiging. Deze app verwijdert zelf niets.")
                .foregroundColor(.secondary)
            if loading {
                HStack { ProgressView().controlSize(.small); Text("Apps ophalen…") }
            }
            List(apps) { app in
                HStack {
                    VStack(alignment: .leading) {
                        Text(app.name)
                        if !app.path.isEmpty {
                            Text(app.path).font(.footnote).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Text(formatBytes(app.size)).foregroundColor(.secondary)
                }
            }
        }
        .padding(20)
    }

    func load() {
        loading = true
        runCapturing(executable: molePath, arguments: MoleAction.uninstallList.arguments) { data, _ in
            apps = parseAppListJSON(data)
            loading = false
            loaded = true
        }
    }
}

// MARK: - Console-uitvoer

struct ConsoleView: View {
    let text: String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                Text(text.isEmpty ? "Nog geen uitvoer." : text)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id("consoleBottom")
            }
            .background(Color(nsColor: .textBackgroundColor))
            .cornerRadius(8)
            .onChange(of: text) { _ in
                proxy.scrollTo("consoleBottom", anchor: .bottom)
            }
        }
    }
}

MoleApp.main()
