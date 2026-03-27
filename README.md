# Claude Code Starter Kit

Alles was du brauchst um [Claude Code](https://docs.anthropic.com/en/docs/claude-code) mit Skills, Hooks, Agents und Commands zu erweitern — mit fertigen Templates, Praxis-Beispielen und Best Practices.

> Claude Code ist Anthropics CLI-Agent. Von Haus aus kann er Code lesen, schreiben und ausfuehren. Mit den Erweiterungen in diesem Repo wird er zu einem spezialisierten Experten fuer jeden Bereich.

---

## Inhaltsverzeichnis

- [Ordnerstruktur](#ordnerstruktur)
- [Skills](#1-skills)
- [Hooks](#2-hooks)
- [Agents](#3-agents)
- [Commands](#4-commands)
- [settings.json Referenz](#5-settingsjson-referenz)
- [Fortgeschrittene Patterns](#6-fortgeschrittene-patterns)
- [Troubleshooting](#7-troubleshooting)

---

## Ordnerstruktur

```
~/.claude/
├── skills/
│   └── mein-skill/
│       ├── SKILL.md              ← Trigger-Bedingungen + Anweisungen
│       └── references/           ← Optionale Referenz-Dateien
│           └── checkliste.md
├── hooks/
│   └── mein-hook.sh              ← Shell-Script (muss ausfuehrbar sein)
├── agents/
│   └── mein-agent.md             ← Agent-Definition mit Modell + Tools
├── commands/
│   └── mein-command.md           ← Slash-Command Anweisungen
└── settings.json                  ← Hook-Registrierung + Permissions
```

---

## 1. Skills

Skills sind wiederverwendbare Workflows. Claude liest alle `SKILL.md`-Dateien beim Session-Start und aktiviert sie automatisch wenn der Kontext passt.

### Template: Einfacher Skill

📄 `templates/skill/SKILL.md`

```markdown
---
name: my-skill-name
description: Kurzbeschreibung (wird fuer Trigger-Matching genutzt)
---

# Skill Name

## Wann aktivieren
- Trigger-Bedingung 1
- Trigger-Bedingung 2

## Vorgehen
1. Schritt 1
2. Schritt 2

## Output-Format
Beschreibe wie das Ergebnis aussehen soll.
```

### Template: Skill mit Referenzen

Fuer komplexe Skills kannst du Referenz-Dateien mitgeben die Claude bei Bedarf liest:

```
skills/seo-audit/
├── SKILL.md                  ← Haupt-Skill
└── references/
    ├── on-page-checklist.md  ← Detaillierte Checkliste
    └── scoring-system.md     ← Bewertungskriterien
```

In der SKILL.md referenzierst du sie so:
```markdown
## Referenzen
Lies `references/on-page-checklist.md` fuer die vollstaendige Checkliste.
```

### Wie Trigger funktionieren

Der `description`-Text im Frontmatter und die "Wann aktivieren"-Section bestimmen wann Claude den Skill nutzt:

```markdown
---
description: Prueft Websites auf SEO-Probleme und gibt Optimierungsvorschlaege
---

## Wann aktivieren
- User erwaehnt "SEO", "Google Ranking", "Suchmaschine"
- User teilt eine URL und fragt nach Verbesserungen
- User sagt "optimiere", "pruefe", "analysiere"
```

**Tipps:**
- Je spezifischer die Trigger, desto weniger Fehlausloeser
- Negative Trigger helfen: "NICHT aktivieren wenn User nur nach Code-Review fragt"
- Synonyme auflisten: "SEO", "Suchmaschinenoptimierung", "Google-Ranking"

### Praxis-Beispiel: Website-Audit Skill

```markdown
---
name: website-audit
description: Technisches Website-Audit mit Checkliste fuer Performance, SEO, Accessibility und Sicherheit
---

# Website Audit

## Wann aktivieren
- User teilt eine URL und will ein Audit
- User sagt "pruefe die Website", "was ist falsch", "analysiere"
- NICHT bei reinem Code-Review oder Design-Feedback

## Vorgehen
1. URL mit WebFetch laden
2. HTML-Struktur pruefen:
   - Meta-Tags (title, description, og:tags)
   - Heading-Hierarchie (h1 > h2 > h3, nur ein h1)
   - Bilder mit alt-Text
   - Semantisches HTML (header, main, footer, nav)
3. Performance-Indikatoren:
   - Bildgroessen und -formate (WebP/AVIF vorhanden?)
   - Render-blockierende Ressourcen
   - Externe Abhaengigkeiten zaehlen
4. Sicherheit:
   - HTTPS aktiv?
   - Security-Headers (CSP, X-Frame-Options)
5. Accessibility Basis-Check:
   - Kontrast-Verhaeltnisse
   - Keyboard-Navigation
   - ARIA-Labels

## Output
Tabelle mit:
| Kategorie | Check | Status | Fix |
|---|---|---|---|
| SEO | Meta-Title | OK / FEHLT | Konkreter Fix |
```

---

## 2. Hooks

Hooks sind Shell-Scripts die bei System-Events feuern. Sie koennen Aktionen **erlauben** (Exit 0), **blockieren** (Exit 2) oder **warnen** (beliebiger anderer Exit-Code).

### Verfuegbare Events

| Event | Wann | Typischer Use Case |
|---|---|---|
| `PreToolCall` | Vor JEDEM Tool-Aufruf | Security: Destructive Commands blockieren |
| `PostToolCall` | Nach jedem Tool-Aufruf | Logging, Metriken, Notifications |
| `UserPromptSubmit` | Wenn User eine Nachricht sendet | Keyword-Detection, Context-Injection |
| `SessionStart` | Bei Session-Beginn | Begruessung, Context laden |
| `SessionStop` | Bei Session-Ende | State speichern, Cleanup |
| `PreCompact` | Vor Context-Komprimierung | Wichtiges sichern bevor es komprimiert wird |

### Template: PreToolCall Hook

📄 `templates/hook/pre-tool-guard.sh`

```bash
#!/bin/bash
# Exit 0 = erlauben | Exit 2 = blockieren

TOOL_NAME="$1"
INPUT=$(cat)  # JSON mit Tool-Parametern via stdin

# Dateipfad aus dem Tool-Input extrahieren
FILE_PATH=$(echo "$INPUT" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('file_path', data.get('path', '')))
" 2>/dev/null)

# Beispiel: .env Dateien schuetzen
if [[ "$FILE_PATH" == *".env"* ]]; then
    echo "BLOCKED: Zugriff auf .env verhindert"
    exit 2
fi

exit 0
```

### Template: PostToolCall Logger

```bash
#!/bin/bash
# Loggt jeden Tool-Call als JSON

TOOL_NAME="$1"
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
LOG_FILE="$HOME/.claude/tool-log.jsonl"

echo "{\"ts\":\"$TIMESTAMP\",\"tool\":\"$TOOL_NAME\"}" >> "$LOG_FILE"
exit 0
```

### Template: UserPromptSubmit Keyword-Detector

```bash
#!/bin/bash
# Erkennt Keywords in der User-Nachricht und injiziert Kontext

INPUT=$(cat)
PROMPT=$(echo "$INPUT" | python3 -c "
import sys, json
print(json.load(sys.stdin).get('prompt', ''))
" 2>/dev/null)

PROMPT_LOWER=$(echo "$PROMPT" | tr '[:upper:]' '[:lower:]')

# Keyword → Kontext-Injection
if echo "$PROMPT_LOWER" | grep -qE 'deploy|live|production'; then
    echo "HINWEIS: Deployment-Kontext erkannt. Checke vor dem Deploy:"
    echo "- Tests bestanden? - Build erfolgreich? - Environment-Variablen gesetzt?"
fi

exit 0
```

### Hook ausfuehrbar machen

```bash
chmod +x ~/.claude/hooks/mein-hook.sh
```

**Wichtig:** Hooks die nicht ausfuehrbar sind werden still ignoriert.

---

## 3. Agents

Agents sind spezialisierte Sub-Prozesse. Der Haupt-Agent spawnt sie fuer parallele oder isolierte Aufgaben.

### Template: Research Agent (schnell + guenstig)

📄 `templates/agent/research-agent.md`

```markdown
---
name: research-agent
model: haiku
tools: [Read, Grep, Glob, WebFetch, WebSearch]
---

# Research Agent

Sammle Informationen und gib sie strukturiert zurueck.

## Regeln
- Nur recherchieren, keinen Code schreiben
- Max. 5 Quellen
- Wenn nichts gefunden: klar sagen statt raten
```

### Template: Code-Review Agent (gruendlich)

```markdown
---
name: code-reviewer
model: sonnet
tools: [Read, Grep, Glob]
---

# Code Review Agent

Pruefe den Code auf Qualitaet, Sicherheit und Best Practices.

## Fokus
1. Sicherheitsluecken (XSS, SQL-Injection, CSRF)
2. Error-Handling (leere catch-Bloecke, unbehandelte Promises)
3. Performance (N+1 Queries, unnoetige Re-Renders)
4. Lesbarkeit (Magic Numbers, unklare Variablennamen)

## Output
Pro gefundenem Problem:
- Datei + Zeile
- Problem-Beschreibung
- Fix-Vorschlag mit Code
```

### Modell-Auswahl

| Modell | Wann nutzen | Kosten |
|---|---|---|
| `haiku` | Einfache Suchen, Formatierung, kurze Aufgaben | Guenstig |
| `sonnet` | Standard: Code-Review, Implementierung, Debugging | Mittel |
| `opus` | Architektur, komplexe Analyse, Security-Audit | Teuer |

**Regel:** Starte mit `haiku`, upgrade nur wenn die Qualitaet nicht reicht.

### Tool-Einschraenkung

Agents brauchen nicht alle Tools. Schraenke ein was sie koennen:

```markdown
# Reiner Leser (kann nichts veraendern)
tools: [Read, Grep, Glob]

# Web-Researcher
tools: [Read, WebFetch, WebSearch]

# Vollzugriff (nur fuer vertrauenswuerdige Agents)
tools: [Read, Write, Edit, Bash, Grep, Glob]
```

---

## 4. Commands

Commands werden mit `/command-name` manuell aufgerufen. Sie sind einfache Markdown-Dateien mit Anweisungen.

### Template: Analyse-Command

📄 `templates/command/example-command.md`

```markdown
# /analyze

1. Lies `git diff --staged`
2. Analysiere die Aenderungen
3. Erstelle eine Zusammenfassung:
   - Was wurde geaendert
   - Warum (aus Kontext ableiten)
   - Moegliche Risiken
4. Schlage eine Commit-Message vor
```

### Template: Checklisten-Command

```markdown
# /pre-deploy

Fuehre vor dem Deployment diese Checks durch:

1. `npm run build` — Build muss fehlerfrei sein
2. `npm test` — Alle Tests muessen bestehen
3. Pruefe `.env.production` — Alle Variablen gesetzt?
4. `git status` — Keine uncommitted Changes?
5. `git log -3` — Letzte 3 Commits sinnvoll?

Wenn alle Checks bestanden: Melde "Ready to deploy."
Wenn ein Check fehlschlaegt: Beschreibe das Problem und schlage einen Fix vor.
```

---

## 5. settings.json Referenz

Die zentrale Konfiguration fuer Hooks und Permissions:

📄 `templates/settings-example.json`

```json
{
  "hooks": {
    "PreToolCall": [
      {
        "matcher": "Bash",
        "command": "~/.claude/hooks/pre-bash-guard.sh \"$TOOL_NAME\""
      },
      {
        "matcher": "Write|Edit",
        "command": "~/.claude/hooks/pre-write-safety.sh \"$TOOL_NAME\""
      }
    ],
    "PostToolCall": [
      {
        "command": "~/.claude/hooks/log-action.sh \"$TOOL_NAME\""
      }
    ],
    "SessionStop": [
      {
        "command": "~/.claude/hooks/session-save.sh"
      }
    ]
  },
  "permissions": {
    "allow": [
      "Read",
      "Glob",
      "Grep",
      "WebFetch"
    ]
  }
}
```

### Matcher-Syntax

- `"Bash"` — Nur Bash-Tool
- `"Write|Edit"` — Write ODER Edit
- `"Bash|Write|Edit"` — Alle drei
- Ohne `matcher` — Feuert bei JEDEM Tool-Call

---

## 6. Fortgeschrittene Patterns

### Pattern: Skill mit Sub-Agent

Ein Skill kann Claude anweisen einen spezialisierten Agent zu spawnen:

```markdown
## Vorgehen
1. Spawne einen `research-agent` um Hintergrund-Infos zu sammeln
2. Warte auf das Ergebnis
3. Nutze die Recherche-Ergebnisse fuer die Implementierung
```

### Pattern: Hook-Chain (mehrere Hooks pro Event)

```json
{
  "PreToolCall": [
    { "matcher": "Bash", "command": "~/.claude/hooks/secret-guard.sh" },
    { "matcher": "Bash", "command": "~/.claude/hooks/disk-check.sh" },
    { "matcher": "Write", "command": "~/.claude/hooks/backup-file.sh" }
  ]
}
```

Hooks werden in Reihenfolge ausgefuehrt. Wenn einer Exit 2 liefert, wird die Aktion blockiert — die nachfolgenden Hooks laufen nicht mehr.

### Pattern: Skill mit Referenz-Dateien

Fuer Skills die umfangreiche Checklisten oder Regelwerke brauchen:

```
skills/compliance-audit/
├── SKILL.md
└── references/
    ├── wcag-checklist.md      ← 100+ Accessibility-Regeln
    ├── owasp-top-10.md        ← Security-Checkliste
    └── scoring.md             ← Bewertungssystem
```

In SKILL.md:
```markdown
## Bei Accessibility-Audit
Lies `references/wcag-checklist.md` und pruefe jeden Punkt.

## Bei Security-Audit
Lies `references/owasp-top-10.md` und pruefe jeden Punkt.
```

**Vorteil:** Die Referenzen werden nur geladen wenn sie gebraucht werden — spart Context-Window.

### Pattern: CLAUDE.md als Projekt-Skill

Die `CLAUDE.md` im Projekt-Root ist quasi ein "impliziter Skill" — Claude liest sie bei jedem Session-Start:

```markdown
# CLAUDE.md

## Projekt-Regeln
- TypeScript strict mode, keine `any`
- Tests mit Vitest
- Commits auf Deutsch, Conventional Commits

## Architektur
- Frontend: React + Vite
- Backend: Hono auf Cloudflare Workers
- Datenbank: D1 (SQLite)

## Deployment
- `npm run deploy` → Cloudflare Pages
- Environment: PROD / STAGING
```

---

## 7. Troubleshooting

### Hook feuert nicht
1. Ist er ausfuehrbar? → `chmod +x ~/.claude/hooks/mein-hook.sh`
2. Ist er in `settings.json` registriert?
3. Stimmt der `matcher`? (Case-sensitive: `"Bash"` nicht `"bash"`)
4. Test: `echo '{}' | ~/.claude/hooks/mein-hook.sh Bash` — laeuft er manuell?

### Skill wird nicht aktiviert
1. Liegt die Datei unter `~/.claude/skills/name/SKILL.md`? (Ordner + Datei noetig)
2. Ist die `description` spezifisch genug?
3. Starte eine neue Session — Skills werden nur beim Start gelesen

### Agent wird nicht gefunden
1. Liegt die Datei unter `~/.claude/agents/name.md`?
2. Ist das `model`-Feld korrekt? (`haiku`, `sonnet`, `opus`)
3. Sind die `tools` korrekt geschrieben? (Case-sensitive)

### Hook blockiert zu viel
- Pruefe den Exit-Code: Nur `exit 2` blockiert, `exit 0` erlaubt
- Teste den Hook isoliert mit echtem Input
- Fuege Logging hinzu: `echo "DEBUG: $TOOL_NAME $FILE_PATH" >> /tmp/hook-debug.log`

---

## Lizenz

MIT — Nutze was du brauchst, passe es an deine Workflows an.

**Gebaut mit [Claude Code](https://docs.anthropic.com/en/docs/claude-code) von Anthropic**
