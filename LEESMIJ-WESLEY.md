# Mole.app voor je MacBook Air (en Mac mini)

Gratis grafische schil om de open-source Mole CLI. Eén Apple
Silicon-app, werkt op je MacBook Air M4 én je Mac mini M4.

## Eerst even dit (eerlijk)

- Mole heeft ook een officiële **betaalde** Mac-app (mole.fit).
  Dit is onze gratis schil om de open-source commandoregelversie.
- De Mole CLI is GPL-3.0: broncode openbaar houden als je het deelt;
  voor eigen gebruik prima.
- Mole verwijdert bestanden. Daarom draait opruimen/optimaliseren
  in de app **altijd eerst als dry-run** (alleen kijken). Pas na jouw
  bevestiging gebeurt er echt iets. Apps verwijderen gaat via
  Terminal, waar Mole zelf een preview met bevestiging toont.
- De app vraagt nooit om je wachtwoord. Mole vraagt zelf om admin
  als dat nodig is.

## Wat jij één keer moet doen (GitHub)

Slaaf kan geen repo aanmaken en geen workflow-bestand pushen
(GitHub-limiet). Daarom twee kleine stappen van jou; de rest doet
Slaaf. Verwacht daarna een paar toegangsmeldingen van GitHub —
één keer per repo, daarna per push.

1. Maak een nieuwe **openbare** repo aan met de naam `Mac-mole`,
   mét een README (vink "Add a README file" aan):
   https://github.com/new
2. Geef de Muse GitHub-app toegang tot die repo (via de
   installatie-instellingen van de app op GitHub).
3. Zeg "klaar" in de chat. Slaaf pusht dan alle bestanden en geeft
   je één link om het workflow-bestand te plakken. Daarna bouwt
   GitHub de app en verschijnt de DMG als release.

## Daarna installeren op je MacBook Air

1. Download `Mole-1.0.0-macos-arm64.dmg` uit de release.
2. Open de DMG, sleep **Mole** naar **Programma's**.
3. Eerste keer openen: rechtsklik op Mole → **Open**. Lukt dat niet:
   Systeeminstellingen → Privacy en beveiliging → **Open toch**.
4. In de app: klik op **Installeer Mole** (alleen de eerste keer;
   Mole komt in ~/.local/bin, zonder admin-wachtwoord).
5. Klaar. Op je Mac mini werkt dezelfde DMG.

## Wat de app kan

- **Status**: live gezondheidsscore, CPU, geheugen, schijf.
- **Schijf**: grootste mappen in je thuismap.
- **Opruimen**: caches/logs/restjes — eerst dry-run, dan bevestigen.
- **Apps**: overzicht met groottes; verwijderen via Terminal met
  Mole's eigen preview en bevestiging.
- **Optimaliseren**: Finder/netwerk/database verversen — eerst
  dry-run, dan bevestigen.
