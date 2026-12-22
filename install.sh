#!/bin/bash
# Baut RivalBar auf diesem Mac, prueft sie und legt sie in "Programme" ab.
set -euo pipefail
cd "$(dirname "$0")"

bash scripts/build.sh
pkill -x RivalBar 2>/dev/null || true
ditto build/RivalBar.app /Applications/RivalBar.app
open /Applications/RivalBar.app
echo "Fertig. RivalBar laeuft jetzt in der Menueleiste."
