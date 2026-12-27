# Mole.app — grafische schil om de Mole CLI

Gratis native macOS-app (Swift/SwiftUI) rond de open-source
[Mole CLI](https://github.com/tw93/Mole) van tw93 (GPL-3.0), gemaakt
voor Wesley. Werkt op Apple Silicon (MacBook Air M4, Mac mini M4),
macOS 13 of nieuwer.

> Let op: Mole heeft ook een officiële, betaalde Mac-app (mole.fit).
> Dit is een gratis, zelfgebouwde schil om de open-source
> commandoregelversie heen — geen officiële app van de maker.

## Wat de app doet

- **Status** — live gezondheidsscore, CPU, geheugen en schijf via
  `mo status --json`, elke 2 seconden ververst.
- **Schijf** — grootste mappen in je thuismap via `mo analyze --json`.
- **Opruimen** — `mo clean`, altijd eerst als `--dry-run`; pas na
  expliciete bevestiging echt uitvoeren.
- **Apps** — overzicht via `mo uninstall --list`; verwijderen gebeurt
  in Terminal, waar Mole zelf een preview met bevestiging toont.
- **Optimaliseren** — `mo optimize`, ook eerst dry-run.

Bij de eerste start installeert de app Mole in `~/.local/bin` via het
officiële installatiescript, als Mole nog niet op de Mac staat. Daar
is geen administrator-wachtwoord voor nodig. De app verwijdert zelf
nooit bestanden en vraagt nooit om een wachtwoord.

## Installeren

1. Download `Mole-1.0.0-macos-arm64.dmg` uit de releases.
2. Open de DMG en sleep **Mole** naar **Programma's**.
3. Eerste keer openen: rechtsklik op Mole → **Open**, of ga naar
   Systeeminstellingen → Privacy en beveiliging → **Open toch**
   (de app is ad-hoc gesigneerd, niet genotariseerd).
4. Klik in de app op **Installeer Mole** als daarom gevraagd wordt.

## Bouwen

GitHub Actions (`.github/workflows/macos-app.yml`) draait eerst de
logica-tests (`tests/LogicTests.swift`) en bouwt daarna de app met
`swiftc -target arm64-apple-macos13.0` op een Intel-runner
(cross-compile naar Apple Silicon), ad-hoc gesigneerd, als DMG in een
release.

## Licentie

De Mole CLI is GPL-3.0. Deze schil roept het `mo`-commando aan en
bevat geen Mole-code; de broncode van deze app staat openbaar in deze
repo. Voor eigen gebruik prima; wie dit verder deelt, houdt de
broncode openbaar.
