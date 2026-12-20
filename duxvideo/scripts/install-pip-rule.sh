#!/usr/bin/env bash
set -euo pipefail

NIRI_RULES="${HOME}/.config/niri/dms/windowrules.kdl"
if [ -f "$NIRI_RULES" ] && ! grep -q "DUX Video PiP" "$NIRI_RULES"; then
    cat >> "$NIRI_RULES" <<'EOF'

window-rule {
    match title="^DUX Video PiP$"
    open-floating true
}
EOF
    echo "Added DUX Video PiP rule to $NIRI_RULES"
fi

HYPR_RULES="${HOME}/.config/hypr/dms/windowrules.conf"
if [ -f "$HYPR_RULES" ] && ! grep -q "DUX Video PiP" "$HYPR_RULES"; then
    cat >> "$HYPR_RULES" <<'EOF'

windowrulev2 = float, title:^(DUX Video PiP)$
EOF
    echo "Added DUX Video PiP rule to $HYPR_RULES"
fi
