#!/bin/bash
# Template: PreToolCall Hook
# Feuert vor jedem Tool-Aufruf
# Exit 0 = erlauben | Exit 2 = blockieren

TOOL_NAME="$1"
INPUT=$(cat)

# Beispiel: Schreibzugriff auf bestimmte Dateien blockieren
if [ "$TOOL_NAME" = "Write" ] || [ "$TOOL_NAME" = "Edit" ]; then
    FILE_PATH=$(echo "$INPUT" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('file_path', data.get('path', '')))
" 2>/dev/null)

    # Kritische Dateien schuetzen
    PROTECTED=(".env" ".env.local" "id_rsa" "credentials.json")
    for p in "${PROTECTED[@]}"; do
        if [[ "$FILE_PATH" == *"$p"* ]]; then
            echo "BLOCKED: Schreibzugriff auf $p verhindert"
            exit 2
        fi
    done
fi

# Beispiel: Destruktive Bash-Commands warnen
if [ "$TOOL_NAME" = "Bash" ]; then
    CMD=$(echo "$INPUT" | python3 -c "
import sys, json
print(json.load(sys.stdin).get('command', ''))
" 2>/dev/null)

    if echo "$CMD" | grep -qiE 'rm\s+-rf\s+/|drop\s+table|git\s+push.*--force'; then
        echo "WARNING: Potenziell destruktiver Befehl erkannt: $CMD"
        # Exit 0 = nur warnen, Exit 2 = blockieren
        exit 0
    fi
fi

exit 0
