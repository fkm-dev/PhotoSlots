# PhotoSlots

Native iOS-App mit sechs Foto-Slots pro Widgetgröße und einem konfigurierbaren Widget. Jeder Slot erhält ein Bild aus der Fotomediathek und eine optionale Beschriftung. Mehrere Widgets können gleichzeitig unterschiedliche Slots anzeigen.

## Öffnen

`PhotoSlots.xcodeproj` in Xcode öffnen, oben das Schema **PhotoSlots** (die App, nicht **PhotoSlotsWidget**) und das angeschlossene iPhone oder iPad auswählen und mit **Run** installieren. Das Gerät benötigt iOS 17 oder neuer und muss für die Entwicklung freigegeben sein. Die App erscheint danach mit eigenem Icon als **PhotoSlots** auf dem Home-Bildschirm beziehungsweise in der App-Mediathek.

Für ein echtes Gerät unter **Signing & Capabilities** bei **beiden** Targets dasselbe Entwicklungsteam auswählen und die App Group `group.de.fkm.photoslots` für beide Targets registrieren. Die Bundle-IDs können bei Bedarf angepasst werden; bei Änderung der App Group muss derselbe Wert auch in `Shared/PhotoSlotStore.swift` stehen. Wenn die App den gemeinsamen Speicher nicht öffnen kann, zeigt sie einen entsprechenden Hinweis an. Nach Änderungen an der Signierung die bisherige Installation auf dem Gerät entfernen und die App erneut mit **Run** installieren.

## Widget-Größen

- Home-Bildschirm: klein, mittel, groß und extra groß (iPad)
- Sperrbildschirm: Inline, Kreis und Rechteck

Beim Inline-Widget zeigt iOS nur die Beschriftung beziehungsweise die Platznummer an. Das ist eine Einschränkung dieses Widget-Formats.

In der App wählst du die Widgetgröße über das Dropdown. Auf dem iPhone zeigt die App nur die dort verfügbaren Größen; „Extra groß“ erscheint zusätzlich auf dem iPad. Darunter erscheinen die sechs zugehörigen Slots. Ein Tipp auf einen Slot öffnet die Bild- und Beschriftungsbearbeitung. Die endgültige Widgetgröße wird beim Hinzufügen auf dem Home-Bildschirm beziehungsweise Sperrbildschirm durch iOS gewählt.

Über das Menü oben links öffnest du **Einstellungen**. Dort lassen sich Deutsch, Englisch oder die Systemsprache sowie hell, dunkel oder automatisch wählen. Kreis und Rechteck zeigen in der App eine zweifarbige Vorschau des Sperrbildschirm-Widgets. Inline zeigt nur Text. Die endgültige Tönung auf dem Sperrbildschirm bestimmt iOS anhand des Hintergrundbilds.

## Nutzung

Bild und Beschriftung in der App einem Slot der gewünschten Größe zuweisen. Danach auf dem Home-Bildschirm oder Sperrbildschirm „PhotoSlots“ hinzufügen und in der Widget-Bearbeitung die Slotnummer auswählen. Auf dem Home-Bildschirm lässt sich das Widget über das Menü nach langem Drücken zwischen klein, mittel und groß umschalten; Platz 1 zeigt dabei jeweils das Bild aus Platz 1 der gewählten Größe. Extra groß ist nur auf dem iPad verfügbar. Widgets aus der vorigen Version müssen einmal entfernt und neu hinzugefügt werden; gespeicherte Bilder und Beschriftungen bleiben erhalten. Änderungen werden an WidgetKit gemeldet.

Nach der Fotoauswahl lässt sich der Ausschnitt verschieben und per Geste oder Regler zoomen. **Ausschnitt anpassen** öffnet die Bearbeitung später erneut, sofern die Originaldatei vorhanden ist. Die App zeigt für jede Bildgröße die empfohlene Ausgabe in Pixeln; Inline benötigt kein Foto. Das Original bleibt gespeichert, während das Widget eine zugeschnittene Version erhält.

Beim rechteckigen Sperrbildschirm-Widget ist der Bildausschnitt quadratisch. Der Zuschnitt-Dialog zeigt zusätzlich die zusammengesetzte Widget-Vorschau mit Bild links und Beschriftung rechts.
