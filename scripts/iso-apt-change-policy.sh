#!/usr/bin/env bash
# Return success when a changed file can alter a package or APT input that the
# ISO consumes. Infrastructure-only workflow/test changes must not force an ISO
# rebuild after the signed APT publication has completed.
brasil_iso_path_requires_apt_publication() {
    local changed_path="${1:-}"

    case "$changed_path" in
        scripts/build-upstream-kernel-deb.sh|\
        scripts/brasil-linux-kernel-mok-assistant.sh|\
        scripts/brasil-linux-kernel-mok-root.sh|\
        build/brasil-kernel-mok/*|\
        scripts/build-apt-repository.sh|\
        scripts/build-brasil-packages.sh|\
        build/packages/target-common.list|\
        scripts/configure-ptbr-defaults.sh|\
        scripts/configure-flathub-remote.sh|\
        scripts/blackstar-test.sh|\
        scripts/blackstar-nvidia-gpu-report.py|\
        scripts/blackstar-hw-audit.sh|\
        scripts/blackstar-redact.py|\
        scripts/blackstar-bug-report.py|\
        scripts/blackstar-mr9a-audit.sh|\
        build/includes.chroot/usr/share/applications/blackstar-*.desktop|\
        build/apt/*|\
        build/brasil-linux-archive-keyring/*|\
        build/brasil-release/*|\
        build/brasil-wallpaper/*|\
        build/brasil-xfce-branding/*|\
        build/brasil-t495-power/*|\
        build/brasil-t495-power-kde/*|\
        build/brasil-bluez-obex-policy/*|\
        scripts/blackstar-t495-power.py)
            return 0
            ;;
    esac

    return 1
}
