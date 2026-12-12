# Agrar-Ökonomie

Wirtschaft für den Landwirtschafts-Simulator 25: Verkaufspreise, Fuhrpark-Steuer,
Reparaturkosten, Helferlöhne, Verbrauch, Zinsen und ein Hof-Tablet mit Kassenbuch
und Maschinenkonten. Die ausführliche Beschreibung steht in der `modDesc.xml`
und in der Spielhilfe (ESC - Hilfe - Agrar-Ökonomie). Nur PC/Mac.

## Installation

Die ZIP aus den [Releases](../../releases) herunterladen und in den
Mods-Ordner legen:

    Dokumente\My Games\FarmingSimulator2025\mods

Auf einem Dedicated Server gehört sie in dessen Mods-Ordner. Server und alle
Mitspieler brauchen dieselbe Fassung.

## Stand

Version 2.0.0.0, gebaut gegen descVersion 117 (Patch 1.26).

## Beim Update von einer älteren Version

Kein neuer Spielstand nötig, die alte ZIP wird einfach überschrieben.
Kassenbuch, Jahresbericht, Maschinenkonten und Reparaturen bleiben stehen.
Die Einstellungen liegen jetzt im Ordner des Spielstands
(`FS25_FarmEconomy_Settings.xml`). Beim ersten Laden werden sie einmal aus der
bisherigen `settings.xml` übernommen, die alte Datei bleibt unverändert.

## Aufbau

| Ordner | Aufgabe |
|---|---|
| `scripts/core` | Uhr, Rechte, Buchungen, Meldungen, Dateien, verteilte Arbeit |
| `scripts/settings` | Einstellungen je Spielstand |
| `scripts/taxes` | Preise, Steuern, Zinsen, Sicherheitsbremse |
| `scripts/helpers` | Helfermarkt und Löhne |
| `scripts/reports` | Kassenbuch, Jahresbericht, Abgaben |
| `scripts/machines` | Maschinenkonten, Fuhrpark-Datei, Garn, Netz und Folie |
| `scripts/repair`, `fuel`, `production` | Reparatur, Kraftstoff, Produktionstempo |
| `scripts/gui` | Hof-Tablet und Einstellungsseite |
| `scripts/compat` | Tabellen, die andere Mods lesen |

`py -I build.py` prüft Skripte, Texte und `modDesc.xml`, lässt die Prüfstände in
`tests` laufen und packt danach die ZIP. Das braucht Python mit `lupa`.

## Discord

Fragen, Fehler und Ideen zur Mod am besten auf unserem Discord-Server
"Furchenpfuscher": https://discord.gg/vsAhgaf43w

## Lizenz

Alle Rechte vorbehalten, Einzelheiten in LICENSE.txt. Der Quelltext liegt
offen, damit man sieht, was die Mod tut - eine Freigabe zur
Weiterverwendung ist das nicht.
