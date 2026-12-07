# Agrar-Ökonomie

Wirtschaftssimulation: Steuern, Reparaturen, Löhne, Spritverbrauch, Preise.

Im Grundspiel spielt Geld nach ein paar Ernten keine Rolle mehr. Die Erlöse sind hoch, und ein bezahlter Traktor kostet danach nur noch Diesel. Farm Economy dreht an beiden Enden.

Feldfrüchte und Erzeugnisse aus Produktionen bringen weniger ein. Milch, Tiere, Holz, Ballen und Aufträge bleiben, wie sie sind. Wie stark gekürzt wird, kann eine Automatik übernehmen: Einmal im Spieljahr schaut sie, was dein Hof pro Hektar verdient hat, und stellt nach, bis es zur gewählten Schwierigkeit passt.

Bei den Kosten zahlst du laufend für jedes eigene Fahrzeug und Gerät. Was im Abrechnungszeitraum nur herumstand oder in der Halle parkt, kommt günstiger weg. Reparaturen werden mit den Betriebsstunden teurer. Helfer gibt es in Lohnstufen, bei zu knappem Angebot sagen sie auch mal ab, und beim Festpreis zahlst du nur für fertige Arbeit. Pressen und Wickler brauchen mehr Garn, Netz und Folie. Wer mag, schaltet noch eine Grundsteuer auf gekauftes Land dazu.

Ab Werk aus, aber dabei: Spritverbrauch stufenlos statt Wenig/Normal/Hoch, getrennt für Feld und Straße, auf Wunsch aus der Motorleistung gerechnet und im Tacho angezeigt. Guthabenzinsen auf Kontostand minus Kredit, gestaffelt, damit ein volles Konto nicht von allein wächst. Und eine Produktionsgeschwindigkeit für alle Produktionen oder einzelne Gebäude.

Damit kein Spielstand kaputtgeht, gibt es eine Bremse. Die Mod darf pro Tag nur einen Teil der üblichen Einnahmen abbuchen, und unter einem Mindestkontostand zieht sie gar nichts mehr ab. Wer dagegen ein dickes Polster auf dem Konto hat, zahlt die Steuern voll.

Wohin das Geld fließt, zeigt der Hof-PC: Strg+K schaltet ihn ein, zu Fuß wie im Fahrzeug. Das Kassenbuch darin hat eine Rangliste der größten Posten und die letzten Buchungen, Monat für Monat und Jahr für Jahr. Der Fuhrpark führt für jede Maschine ein eigenes Konto mit Wertverlust, Reparaturen, Diesel und Steuer, dazu Kosten je Betriebsstunde. Unter Abgaben & Helfer stehen Steuern, Zinsen, Helferlöhne und wie viel Luft die Bremse noch lässt. Die Buchungen dieses und des vorigen Spieljahres landen mit Spielmonat, Gruppe und Betrag in einer Datei im Ordner des Spielstands: als Tabelle für die Tabellenkalkulation und als fertige Seite mit Diagrammen, die sich im Browser öffnen lässt. Posten, die im Sekundentakt anfallen, etwa Sprit und laufende Kosten, stehen als Tagessumme darin, sonst wäre die Datei nach einer Stunde nicht mehr lesbar. Und wer den Fuhrpark außerhalb des Spiels braucht, etwa für eine eigene Auswertung, lässt sich je Hof eine Datei schreiben: eine XML für andere Programme und daneben eine Übersicht mit Kacheln, Kostenbalken und Tabelle, die im Browser aufgeht. Im Mehrspieler bekommt jeder Spieler die Datei seines Hofs auf den eigenen PC, der Server hat alle.

Eingestellt wird im ESC-Menü unter Einstellungen, Reiter Agrar-Ökonomie, im Multiplayer nur von Admins. Die Hilfe im Spiel erklärt jeden Teil. Läuft auf jeder Karte, auch mit Früchten, die das Grundspiel nicht kennt. Zusammen mit der Mod Betriebsübersicht (Farm Overview) bekommst du außerdem einen Jahresvergleich deiner Finanzen, und deren Übersicht über Felder, Tiere und Lager steht dann auch im Hof-PC.

Nur PC/Mac.

Changelog 1.3.0.1:
- Fuhrpark-Datei: Auf Wunsch schreibt die Mod alle Fahrzeuge und Geräte eines Hofs in eine XML, mit Kategorie, eigen oder geleast, Alter, Stunden, Kaufpreis, Zeitwert, Zustand und Reparaturen, außerdem Marke, Leistung, Gewicht, Tankinhalt, Verschmutzung, Nutzung, Anhängung und Standort. Laufen die Maschinenkonten mit, stehen deren Kosten auch drin. Daneben liegt eine HTML-Seite für den Browser. Geschrieben wird beim Speichern und je nach Einstellung zusätzlich alle 5, 15 oder 60 Minuten. Ab Werk aus, eingeschaltet wird unter Einstellungen, Abschnitt Kassenbuch. Ein neuer Spielstand muss dafür einmal gespeichert sein, im Mehrspieler kommt die Datei, sobald der Server speichert.
- Im Mehrspieler legt der Server die Dateien aller Höfe in seinem modSettings-Ordner ab, jeder Spieler bekommt die seines Hofs in seinen eigenen.
- Geldarten anderer Mods lassen sich in modSettings/FS25_FarmEconomy/geldarten.xml ausnehmen, entweder nur aus dem Kassenbuch oder ganz. Welche Geldarten gebucht wurden, schreibt der Server beim Speichern in dieselbe Datei.
- Einstellungen: Der Scrollbalken rechts im Reiter Agrar-Ökonomie lässt sich wieder ziehen.
- Maschinenkonten: Der Unterhalt pro Tag aus dem Shop zählt nicht mehr mit. Das Spiel zieht ihn nie ab, im Konto stand also Geld, das nie geflossen ist.
- Hof-PC: Kleinstbeträge zu Beginn des Spieljahrs füllen die Kostenbalken im Fuhrpark nicht mehr ganz aus.
- Helferlohn: Die Verkehrsfahrzeuge der Mod Lebendige Straßen sind jetzt ausgenommen. Vorher sagte ihnen manchmal der Helfer ab, und sie blieben stehen.
- Sicherheitsbremse: Liegt auf dem Konto mindestens das 20-Fache der fälligen Steuer, setzt der Tagesdeckel aus. Einstellbar unter „Deckel aussetzen bei Konto ab“, „nie“ lässt alles wie bisher. Vorher bekam ein gut gefüllter Hof mit wenig Einnahmen die Steuern fast ganz erlassen.
- Grund- und Fuhrparksteuer werden am Monatswechsel jetzt wirklich gemeinsam gedeckelt. Die Fuhrparksteuer kam bis zu 30 Sekunden später und ging dann oft leer aus.

Update von 1.2: Kein neuer Spielstand nötig, die alte ZIP einfach ersetzen. Kassenbuch, Maschinenkonten und Einstellungen bleiben erhalten, die neue Fuhrpark-Datei ist ab Werk aus. Schon gebuchter Unterhalt bleibt in den Maschinenkonten stehen, es kommt nur keiner mehr dazu. Im Mehrspieler brauchen Server und alle Spieler 1.3.0.1. Neu ist, dass bei gut gefülltem Konto der Tagesdeckel nicht mehr greift. Wer das alte Verhalten will, stellt „Deckel aussetzen bei Konto ab“ auf „nie“. Die Tasten bleiben gleich, Patch 1.25.1 ist weiter Voraussetzung.

## Installation

Die ZIP aus den [Releases](../../releases) herunterladen und in den
Mods-Ordner legen:

    Dokumente\My Games\FarmingSimulator2025\mods

Auf einem Dedicated Server gehoert sie in dessen Mods-Ordner.

## Stand

Version 1.3.0.1, gebaut gegen descVersion 116.

## Discord

Fragen, Fehler und Ideen zur Mod am besten auf unserem Discord-Server
"Furchenpfuscher": https://discord.gg/vsAhgaf43w

## Lizenz

Alle Rechte vorbehalten, Einzelheiten in LICENSE.txt. Der Quelltext liegt
offen, damit man sieht, was die Mod tut - eine Freigabe zur
Weiterverwendung ist das nicht.
