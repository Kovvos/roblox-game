#!/usr/bin/env bash
# Publishes the game without GitHub Actions. Made for a GitHub Codespace: bash tools/publish.sh
# It asks for your Roblox API key, uses it for this run only, and never saves it.
set -euo pipefail
cd "$(dirname "$0")/.."
export UNIVERSE_ID=10793241480 PLACE_ID=113382286602977

if [ -z "${ROBLOX_API_KEY:-}" ]; then
  echo "Paste your Roblox API key, then press Enter. Nothing will show as you paste."
  read -rs ROBLOX_API_KEY
fi
export ROBLOX_API_KEY
[ -n "$ROBLOX_API_KEY" ] || { echo "No key was pasted. Run this again."; exit 1; }

echo "1/4 Getting tools"
tools=$(mktemp -d); trap 'rm -rf "$tools"' EXIT
get() { curl -fsSL --retry 3 -o "$tools/t.zip" "$1"; echo "$2  $tools/t.zip" | sha256sum -c --quiet -; unzip -qo "$tools/t.zip" -d "$tools"; }
WORKFLOW=.github/workflows/publish.yml
for name in rojo-rbx/rojo lune-org/lune; do
  line=$(grep "get https://github.com/$name/" "$WORKFLOW")
  get "$(awk '{print $2}' <<<"$line")" "$(awk '{print $3}' <<<"$line")"
done
chmod +x "$tools/rojo" "$tools/lune"; PATH="$tools:$PATH"

echo "2/4 Making the pixel models (about a minute)"
python3 -m venv "$tools/py"
"$tools/py/bin/pip" install --quiet numpy scipy trimesh pillow
rojo sourcemap default.project.json -o sourcemap.json
lune run tools/export.luau
"$tools/py/bin/python" tools/voxelize.py > /dev/null

echo "3/4 Uploading models and setting up the store"
python3 tools/upload_models.py
python3 tools/store.py
# Remember which models are uploaded, so the next publish doesn't send them again.
if [ -n "${CODESPACES:-}" ] && [ -n "$(git status --porcelain assets/uploaded.json)" ]; then
  git add assets/uploaded.json && git commit -qm "Record uploaded models [skip ci]" -- assets/uploaded.json && git pull -q --rebase --autostash && git push -q || echo "Could not save the model list. That's fine for now."
fi

echo "4/4 Publishing"
rojo build default.project.json -o "$tools/game.rbxl"
code=$(curl -sS -o "$tools/reply.json" -w '%{http_code}' -X PATCH "https://apis.roblox.com/assets/v1/assets/$PLACE_ID" \
  -H "x-api-key: $ROBLOX_API_KEY" -F "request={\"assetId\": $PLACE_ID, \"assetType\": \"Place\", \"published\": true}" \
  -F "fileContent=@$tools/game.rbxl;type=application/octet-stream")
if [ "$code" -ge 300 ]; then echo "Roblox refused the upload ($code):"; cat "$tools/reply.json"; echo; exit 1; fi
operation=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["path"])' "$tools/reply.json")
for _ in $(seq 1 40); do
  curl -sS "https://apis.roblox.com/assets/v1/$operation" -H "x-api-key: $ROBLOX_API_KEY" -o "$tools/status.json"
  state=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print("failed" if d.get("error") else "done" if d.get("done") else "wait")' "$tools/status.json")
  case $state in
    done) echo; echo "Published! Play it: https://www.roblox.com/games/$PLACE_ID"; exit 0 ;;
    failed) echo "Roblox could not publish it:"; cat "$tools/status.json"; echo; exit 1 ;;
  esac
  sleep 3
done
echo "Roblox is still working on it. Check the game page in a few minutes."
