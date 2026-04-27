#!/usr/bin/env bash
# sync-lmstudio-opencode.sh
# Syncs downloaded LM Studio models into ~/.config/opencode/opencode.json
# Requires: curl, jq

set -euo pipefail

OPENCODE_CONFIG="${HOME}/.config/opencode/opencode.json"
LM_STUDIO_URL="http://localhost:1234"
PROVIDER_KEY="lmstudio"

# ── helpers ──────────────────────────────────────────────────────────────────

die() { echo "error: $*" >&2; exit 1; }

require() {
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is required but not found. Install it first."
  done
}

# ── preflight ────────────────────────────────────────────────────────────────

require curl jq

# Check LM Studio server is running
if ! curl -sf "${LM_STUDIO_URL}/v1/models" -o /dev/null; then
  die "LM Studio server is not reachable at ${LM_STUDIO_URL}. Start it in the LM Studio app under Local Server."
fi

# ── fetch models from LM Studio ───────────────────────────────────────────────

echo "Fetching models from LM Studio..."

RAW_MODELS=$(curl -sf "${LM_STUDIO_URL}/v1/models")
MODEL_IDS=$(echo "$RAW_MODELS" | jq -r '.data[].id')

if [[ -z "$MODEL_IDS" ]]; then
  echo "No models found in LM Studio. Load at least one model in the app and try again."
  exit 0
fi

echo "Found models:"
echo "$MODEL_IDS" | sed 's/^/  - /'

# ── build the models object for the provider ─────────────────────────────────

# Each model becomes:
#   "model-id": {}
# You can add per-model options (e.g. temperature) inside the {} later.

MODELS_JSON=$(echo "$MODEL_IDS" | jq -Rn '
  reduce inputs as $id ({}; . + { ($id): {} })
')

# ── ensure config file exists ─────────────────────────────────────────────────

mkdir -p "$(dirname "$OPENCODE_CONFIG")"

if [[ ! -f "$OPENCODE_CONFIG" ]]; then
  echo "{}" > "$OPENCODE_CONFIG"
fi

# ── merge into existing config ────────────────────────────────────────────────

CURRENT=$(cat "$OPENCODE_CONFIG")

# Back up before mutating
BACKUP="${OPENCODE_CONFIG}.bak"
cp "$OPENCODE_CONFIG" "$BACKUP"
echo "Backup written to ${BACKUP}"

UPDATED=$(echo "$CURRENT" | jq \
  --arg key "$PROVIDER_KEY" \
  --arg base "${LM_STUDIO_URL}/v1" \
  --argjson models "$MODELS_JSON" '
  .provider[$key] = {
    "type": "openai-compatible",
    "name": "LM Studio",
    "baseURL": $base,
    "models": $models
  }
')

echo "$UPDATED" | jq . > "$OPENCODE_CONFIG"

# ── report ────────────────────────────────────────────────────────────────────

MODEL_COUNT=$(echo "$MODEL_IDS" | wc -l | tr -d ' ')
echo ""
echo "Done. ${MODEL_COUNT} model(s) synced to ${OPENCODE_CONFIG} under provider '${PROVIDER_KEY}'."
echo ""
echo "To use a model in opencode, set e.g.:"
FIRST=$(echo "$MODEL_IDS" | head -1)
echo "  \"model\": \"${PROVIDER_KEY}/${FIRST}\""
echo ""
echo "Or pick one interactively with /models inside opencode."
