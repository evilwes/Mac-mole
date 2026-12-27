import Foundation

// Logica-tests voor MoleLogic.swift. Draaien in de GitHub-workflow
// vóór de app gebouwd wordt:
//   swiftc MoleLogic.swift tests/LogicTests.swift -o /tmp/logic-tests && /tmp/logic-tests

@main
struct LogicTests {
    static func main() {
    var failures = 0
    func check(_ condition: Bool, _ label: String) {
        if condition {
            print("ok - \(label)")
        } else {
            failures += 1
            print("FOUT - \(label)")
        }
    }

    // Veiligheid: dry-run is altijd de eerste stap, echte runs zijn apart.
    check(MoleAction.cleanDryRun.arguments == ["clean", "--dry-run"], "clean start als dry-run")
    check(MoleAction.optimizeDryRun.arguments == ["optimize", "--dry-run"], "optimize start als dry-run")
    check(!MoleAction.cleanDryRun.isDestructive, "clean dry-run verwijdert niets")
    check(!MoleAction.optimizeDryRun.isDestructive, "optimize dry-run verwijdert niets")
    check(MoleAction.cleanReal.isDestructive, "clean echt is als destructief gemarkeerd")
    check(MoleAction.analyzeJSON.arguments.first == "analyze", "analyze-commando klopt")
    check(MoleAction.statusJSON.arguments == ["status", "--json"], "status-commando klopt")
    check(MoleAction.uninstallList.arguments == ["uninstall", "--list"], "app-lijst-commando klopt")

    // Installatieplekken en installatiecommando.
    let candidates = moleCandidatePaths(home: "/Users/test")
    check(candidates.first == "/Users/test/.local/bin/mo", "eigen installatieplek eerst")
    check(moleInstallCommand(home: "/Users/test").contains("--prefix \"$HOME/.local/bin\""),
          "installatie naar ~/.local/bin, geen admin nodig")
    check(moleInstallCommand(home: "/Users/test").contains("raw.githubusercontent.com/tw93/Mole"),
          "officieel installatiescript")

    // ANSI-stripper.
    check(stripANSI("\u{1B}[32mGroen\u{1B}[0m normaal") == "Groen normaal", "kleurcodes eruit")
    check(stripANSI("regel1\r\nregel2") == "regel1\nregel2", "carriage returns eruit")
    check(stripANSI("geen codes") == "geen codes", "gewone tekst ongemoeid")

    // Grootte-opmaak.
    check(formatBytes(500) == "500 B", "bytes")
    check(formatBytes(1500) == "1,5 KB", "kilobytes met komma")
    check(formatBytes(4_200_000_000) == "4,2 GB", "gigabytes")
    check(formatBytes(-1) == "onbekend", "negatief is onbekend")

    // Analyze-JSON parsen (voorbeeld uit Mole's README).
    let analyzeSample = """
    {"path":"/Users/test","overview":false,
     "entries":[{"name":"Library","path":"/Users/test/Library","size":80939438080,"is_dir":true},
                {"name":"Documents","path":"/Users/test/Documents","size":1000,"is_dir":true}],
     "large_files":[],"total_size":80939439080,"total_files":42187}
    """.data(using: .utf8)!
    let diskEntries = parseAnalyzeJSON(analyzeSample)
    check(diskEntries.count == 2, "analyze: twee entries")
    check(diskEntries.first?.name == "Library", "analyze: grootste eerst")
    check(parseAnalyzeJSON(Data("geen json".utf8)).isEmpty, "analyze: kapotte invoer geeft leeg")

    // App-lijst parsen, kale array én object-vorm.
    let appsArray = """
    [{"name":"Photoshop 2024","bundle_id":"com.adobe.Photoshop","source":"app",
      "uninstall_name":"Photoshop 2024","path":"/Applications/Photoshop.app","size":4200000000},
     {"name":"Klein","bundle_id":"nl.test.klein","path":"/Applications/Klein.app","size":100}]
    """.data(using: .utf8)!
    let apps = parseAppListJSON(appsArray)
    check(apps.count == 2 && apps.first?.name == "Photoshop 2024", "apps: array-vorm, grootste eerst")

    let appsObject = """
    {"apps":[{"name":"Alleen","bundle_id":"nl.test.alleen","path":"/Applications/Alleen.app","size":5}]}
    """.data(using: .utf8)!
    check(parseAppListJSON(appsObject).first?.name == "Alleen", "apps: object-vorm")

    // Status-JSON parsen (voorbeeld uit Mole's README).
    let statusSample = """
    {"host":"MacBook-Pro","health_score":92,"cpu":{"usage":45.2,"logical_cpu":8},
     "memory":{"total":34359738368,"used":20078972109,"used_percent":58.4},
     "disks":[],"uptime":"3d 12h 45m"}
    """.data(using: .utf8)!
    let status = parseStatusJSON(statusSample)
    check(status?.healthScore == 92, "status: health score")
    check(status?.cpuPercent == 45.2, "status: cpu")
    check(status?.memoryTotal == 34359738368, "status: geheugen totaal")
    check(parseStatusJSON(Data("{}".utf8))?.healthScore == nil, "status: lege velden blijven leeg")

    if failures > 0 {
        print("\(failures) test(s) gefaald")
        exit(1)
    }
    print("Alle logica-tests groen")
    }
}
