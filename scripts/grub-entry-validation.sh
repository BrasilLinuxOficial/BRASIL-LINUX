#!/usr/bin/env bash
# Verify a GRUB directive and its image path as literal fields.
# This deliberately avoids interpolating kernel releases into grep -E patterns:
# Debian releases such as 6.12.122+deb13-amd64 contain regex metacharacters.
brasil_grub_entry_references_path() {
    local entry="$1"
    local directive="$2"
    local expected_path="$3"

    awk -v directive="$directive" -v expected_path="$expected_path" '
        $1 == directive && $2 == expected_path { found = 1 }
        END { exit !found }
    ' <<<"$entry"
}
