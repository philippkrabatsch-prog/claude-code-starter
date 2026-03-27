# Claude Code Starter Kit

Einstieg in Claude Code Skills, Hooks und Agents — mit Templates und Erklaerungen.

Dieses Repo zeigt dir wie du Claude Code von einem Chat-Tool zu einem spezialisierten Workflow-Automaten machst.

---

## Was sind Skills, Hooks und Agents?

| Komponente | Was es tut | Wann es feuert |
|---|---|---|
| **Skill** | Wiederverwendbarer Workflow mit Trigger-Bedingungen | Automatisch wenn der Kontext passt |
| **Hook** | Shell-Script das bei System-Events laeuft | Bei Tool-Calls, Session-Start/Stop, Komprimierung |
| **Agent** | Spezialisierter Sub-Prozess mit eigenem Tool-Set | Wenn der Haupt-Agent ihn spawnt |
| **Command** | Manuell aufrufbarer Slash-Command | Wenn du `/command-name` tippst |

---

## Ordnerstruktur

```
~/.claude/
├── skills/
│   └── mein-skill/
│       └── SKILL.md          ← Trigger + Anweisungen
├── hooks/
│   └── mein-hook.sh          ← Shell-Script
├── agents/
│   └── mein-agent.md         ← Agent-Definition
├── commands/
│   └── mein-command.md       ← Slash-Command
└── settings.json              ← Hook-Registrierung
```

---

## 1. Skill erstellen

Ein Skill besteht aus einer einzigen `SKILL.md` Datei. Claude liest sie automatisch wenn der Kontext passt.

### Template: `~/.claude/skills/example-skill/SKILL.md`

```markdown
---
name: example-audit
description: Analysiert eine Website auf technische Probleme
trigger: Wenn der User "audit", "pruefe" oder eine URL erwaehnt
---

# Example Audit Skill

## Wann aktivieren
- User erwaehnt "audit", "pruefe", "analysiere"
- User teilt eine URL

## Vorgehen
1. URL mit WebFetch laden
2. HTML auf folgende Probleme pruefen:
   - Fehlende Meta-Tags
   - Keine HTTPS-Weiterleitung
   - Fehlende Alt-Attribute bei Bildern
3. Ergebnis als strukturierte Liste ausgeben

## Output-Format
- Kategorie: Problem (Schweregrad)
- Konkrete Fix-Empfehlung pro Problem
```

### Wie es funktioniert
- Claude liest alle `SKILL.md` Dateien beim Session-Start
- Wenn deine Nachricht zu den Trigger-Bedingungen passt, wird der Skill aktiviert
- Du musst nichts explizit aufrufen — es passiert automatisch

---

## 2. Hook erstellen

Hooks sind Shell-Scripts die bei bestimmten Events feuern. Sie koennen Aktionen **blockieren** (Exit-Code 2), **warnen** oder **loggen**.

### Template: `~/.claude/hooks/pre-tool-check.sh`

```bash
#!/bin/bash
# Hook: Feuert vor jedem Tool-Call
# Exit 0 = erlauben, Exit 2 = blockieren

TOOL_NAME="$1"
# Weitere Infos kommen via stdin als JSON

# Beispiel: Bestimmte Dateien schuetzen
if [ "$TOOL_NAME" = "Write" ]; then
    INPUT=$(cat)
    FILE_PATH=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('file_path',''))" 2>/dev/null)

    if [[ "$FILE_PATH" == *".env"* ]]; then
        echo "BLOCKED: Schreibzugriff auf .env verhindert"
        exit 2
    fi
fi

exit 0
```

### Hook registrieren in `~/.claude/settings.json`

```json
{
  "hooks": {
    "PreToolCall": [
      {
        "matcher": "Bash|Write|Edit",
        "command": "~/.claude/hooks/pre-tool-check.sh \"$TOOL_NAME\""
      }
    ],
    "PostToolCall": [
      {
        "command": "~/.claude/hooks/log-action.sh"
      }
    ],
    "SessionStop": [
      {
        "command": "~/.claude/hooks/save-session.sh"
      }
    ]
  }
}
```

### Verfuegbare Events

| Event | Wann | Use Case |
|---|---|---|
| `PreToolCall` | Vor jedem Tool-Aufruf | Security-Guards, Validierung |
| `PostToolCall` | Nach jedem Tool-Aufruf | Logging, Metriken |
| `SessionStart` | Bei Session-Beginn | Context laden, Begruessung |
| `SessionStop` | Bei Session-Ende | State speichern, Cleanup |
| `PreCompact` | Vor Context-Komprimierung | Wichtiges sichern |

---

## 3. Agent erstellen

Agents sind spezialisierte Sub-Prozesse. Der Haupt-Agent spawnt sie fuer parallele oder isolierte Aufgaben.

### Template: `~/.claude/agents/example-agent.md`

```markdown
---
name: research-agent
model: haiku
tools: [Read, Grep, Glob, WebFetch, WebSearch]
---

# Research Agent

Du bist ein Research-Spezialist. Deine Aufgabe ist es,
Informationen zu sammeln und strukturiert zurueckzugeben.

## Regeln
- Nur recherchieren, keinen Code schreiben
- Ergebnisse als strukturierte Liste
- Quellen angeben
- Max. 5 Quellen pro Recherche

## Output-Format
Fuer jedes Ergebnis:
- **Quelle:** URL oder Dateiname
- **Relevanz:** Hoch/Mittel/Niedrig
- **Zusammenfassung:** 1-2 Saetze
```

### Wie Agents gewaehlt werden
- `model: haiku` — Schnell und guenstig fuer einfache Tasks
- `model: sonnet` — Standard fuer die meisten Aufgaben
- `model: opus` — Fuer komplexe Analyse und Architektur
- `tools: [...]` — Welche Tools der Agent nutzen darf

---

## 4. Command erstellen

Commands werden mit `/command-name` manuell aufgerufen.

### Template: `~/.claude/commands/example-command.md`

```markdown
# /example-command

Fuehre folgende Schritte aus:

1. Lies die aktuelle Git-Diff (`git diff --staged`)
2. Analysiere die Aenderungen
3. Erstelle eine Zusammenfassung mit:
   - Was wurde geaendert
   - Warum (aus dem Kontext ableiten)
   - Moegliche Risiken
```

---

## Best Practices

### Skills
- **Ein Skill pro Aufgabe** — nicht alles in einen Skill packen
- **Klare Trigger** — je spezifischer, desto weniger Fehlausloeser
- **Output-Format definieren** — Claude haelt sich daran

### Hooks
- **Schnell halten** — Hooks laufen synchron, langsame Hooks bremsen alles
- **Exit-Codes beachten** — 0 = OK, 2 = Blockieren, alles andere = Warnung
- **Fehler abfangen** — Ein kaputter Hook kann die ganze Session lahmlegen

### Agents
- **Haiku fuer einfache Tasks** — spart Geld und ist schneller
- **Tools einschraenken** — Agents brauchen nicht alle Tools
- **Klare Aufgabe** — Ein Agent, eine Spezialisierung

### Commands
- **Kurz und praegnant** — der Name sollte selbsterklaerend sein
- **Schritte nummerieren** — Claude arbeitet sie sequenziell ab

---

## Weitere Ressourcen

- [Claude Code Dokumentation](https://docs.anthropic.com/en/docs/claude-code)
- [Claude Code Hooks Guide](https://docs.anthropic.com/en/docs/claude-code/hooks)
- Meine anderen Claude Code Repos fuer produktionsreife Beispiele

---

## Lizenz

MIT
