import Foundation

// Pure logica voor Mole.app — geen SwiftUI/AppKit, zodat dit apart
// testbaar is (tests/LogicTests.swift draait in de GitHub-workflow).
//
// Veiligheidsregels die hier vastliggen:
// - Opruimen en optimaliseren starten ALTIJD met --dry-run. De echte
//   run bestaat alleen als aparte actie die de UI pas na een expliciete
//   bevestiging van Wesley aanbiedt.
// - Apps verwijderen gebeurt via `mo uninstall` in Terminal, omdat Mole
//   daar zelf een interactieve preview met bevestiging toont. De app
//   verwijdert zelf nooit bestanden.

enum MoleAction: String, CaseIterable {
    case cleanDryRun
    case cleanReal
    case optimizeDryRun
    case optimizeReal
    case analyzeJSON
    case statusJSON
    case uninstallList
    case version
    case update

    /// Argumenten voor het `mo`-commando.
    var arguments: [String] {
        switch self {
        case .cleanDryRun: return ["clean", "--dry-run"]
        case .cleanReal: return ["clean"]
        case .optimizeDryRun: return ["optimize", "--dry-run"]
        case .optimizeReal: return ["optimize"]
        case .analyzeJSON: return ["analyze", "--json", NSHomeDirectory()]
        case .statusJSON: return ["status", "--json"]
        case .uninstallList: return ["uninstall", "--list"]
        case .version: return ["--version"]
        case .update: return ["update"]
        }
    }

    /// Verwijdert deze actie echt bestanden? Alleen de "Real"-varianten,
    /// en die mag de UI pas na dry-run + bevestiging starten.
    var isDestructive: Bool {
        self == .cleanReal || self == .optimizeReal
    }

    var title: String {
        switch self {
        case .cleanDryRun: return "Opruimen — eerst kijken (dry-run)"
        case .cleanReal: return "Opruimen — echt uitvoeren"
        case .optimizeDryRun: return "Optimaliseren — eerst kijken (dry-run)"
        case .optimizeReal: return "Optimaliseren — echt uitvoeren"
        case .analyzeJSON: return "Schijf analyseren"
        case .statusJSON: return "Status ophalen"
        case .uninstallList: return "Apps ophalen"
        case .version: return "Versie controleren"
        case .update: return "Mole bijwerken"
        }
    }
}

/// Plekken waar de app naar een bestaande Mole-installatie zoekt,
/// in volgorde van voorkeur. ~/.local/bin is waar onze eigen
/// installatie terechtkomt (zonder admin-wachtwoord).
func moleCandidatePaths(home: String) -> [String] {
    [
        home + "/.local/bin/mo",
        "/opt/homebrew/bin/mo",
        "/usr/local/bin/mo",
    ]
}

/// Officieel installatiescript van Mole, geïnstalleerd in ~/.local/bin
/// zodat er geen administrator-wachtwoord nodig is voor de installatie.
func moleInstallCommand(home: String) -> String {
    "mkdir -p \"$HOME/.local/bin\" && "
        + "curl -fsSL https://raw.githubusercontent.com/tw93/Mole/main/install.sh "
        + "| bash -s -- --prefix \"$HOME/.local/bin\""
}

/// Haalt ANSI-kleurcodes en carriage returns uit terminaluitvoer,
/// zodat die netjes in de app te tonen is.
func stripANSI(_ text: String) -> String {
    var result = ""
    result.reserveCapacity(text.count)
    var iterator = text.unicodeScalars.makeIterator()
    while let scalar = iterator.next() {
        if scalar == "\u{1B}" {
            // Escape-reeks overslaan: ESC [ ... eindletter, of ESC ] ... BEL
            guard let next = iterator.next() else { break }
            if next == "[" {
                while let c = iterator.next() {
                    if ("@"..."~").contains(Character(c)) { break }
                }
            } else if next == "]" {
                while let c = iterator.next() {
                    if c == "\u{07}" { break }
                }
            }
            continue
        }
        if scalar == "\r" { continue }
        result.unicodeScalars.append(scalar)
    }
    return result
}

/// Menselijke bestandsgrootte, Nederlands (komma als decimaalteken).
func formatBytes(_ bytes: Int64) -> String {
    if bytes < 0 { return "onbekend" }
    let units = ["B", "KB", "MB", "GB", "TB"]
    var value = Double(bytes)
    var unit = 0
    while value >= 1000 && unit < units.count - 1 {
        value /= 1000
        unit += 1
    }
    if unit == 0 { return "\(bytes) B" }
    let text = String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    return "\(text) \(units[unit])"
}

struct DiskEntry: Identifiable {
    let id = UUID()
    let name: String
    let path: String
    let size: Int64
    let isDir: Bool
}

/// Parseert `mo analyze --json <map>`: entries met name/path/size/is_dir.
func parseAnalyzeJSON(_ data: Data) -> [DiskEntry] {
    guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let entries = root["entries"] as? [[String: Any]] else {
        return []
    }
    return entries.compactMap { entry in
        guard let name = entry["name"] as? String else { return nil }
        let size = (entry["size"] as? NSNumber)?.int64Value ?? 0
        return DiskEntry(
            name: name,
            path: entry["path"] as? String ?? "",
            size: size,
            isDir: entry["is_dir"] as? Bool ?? false)
    }.sorted { $0.size > $1.size }
}

struct AppEntry: Identifiable {
    let id = UUID()
    let name: String
    let bundleID: String
    let path: String
    let size: Int64
}

/// Parseert `mo uninstall --list`: JSON-lijst met
/// name/bundle_id/source/uninstall_name/path/size.
/// De uitvoer kan een kale array zijn of een object met een lijst erin;
/// beide vormen worden geaccepteerd.
func parseAppListJSON(_ data: Data) -> [AppEntry] {
    let object = try? JSONSerialization.jsonObject(with: data)
    var list: [[String: Any]] = []
    if let array = object as? [[String: Any]] {
        list = array
    } else if let dict = object as? [String: Any] {
        for key in ["apps", "items", "results"] {
            if let array = dict[key] as? [[String: Any]] {
                list = array
                break
            }
        }
    }
    return list.compactMap { entry in
        guard let name = entry["name"] as? String else { return nil }
        return AppEntry(
            name: name,
            bundleID: entry["bundle_id"] as? String ?? "",
            path: entry["path"] as? String ?? "",
            size: (entry["size"] as? NSNumber)?.int64Value ?? 0)
    }.sorted { $0.size > $1.size }
}

struct StatusSnapshot {
    var healthScore: Int?
    var cpuPercent: Double?
    var memoryUsedPercent: Double?
    var memoryUsed: Int64?
    var memoryTotal: Int64?
    var uptime: String?
}

/// Parseert `mo status --json` (alle velden optioneel in Mole's uitvoer).
func parseStatusJSON(_ data: Data) -> StatusSnapshot? {
    guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return nil
    }
    var snapshot = StatusSnapshot()
    snapshot.healthScore = (root["health_score"] as? NSNumber)?.intValue
    if let cpu = root["cpu"] as? [String: Any] {
        snapshot.cpuPercent = (cpu["usage"] as? NSNumber)?.doubleValue
    }
    if let memory = root["memory"] as? [String: Any] {
        snapshot.memoryUsedPercent = (memory["used_percent"] as? NSNumber)?.doubleValue
        snapshot.memoryUsed = (memory["used"] as? NSNumber)?.int64Value
        snapshot.memoryTotal = (memory["total"] as? NSNumber)?.int64Value
    }
    snapshot.uptime = root["uptime"] as? String
    return snapshot
}
