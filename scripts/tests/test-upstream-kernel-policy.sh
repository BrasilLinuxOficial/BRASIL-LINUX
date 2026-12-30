#!/usr/bin/env bash
set -Eeuo pipefail

trap 'status=$?; echo "ERRO: test-upstream-kernel-policy.sh falhou na linha ${LINENO}: ${BASH_COMMAND} (status ${status})." >&2; exit "$status"' ERR

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/build-upstream-kernel-deb.sh"
APT_BUILDER="$ROOT/scripts/build-apt-repository.sh"
WORKFLOW="$ROOT/.github/workflows/publish-upstream-kernel-apt.yml"
GRUB_DEFAULT_HELPER="$ROOT/scripts/brasil-linux-kernel-grub-default.sh"
GRUB_POST_UPDATE_HOOK="$ROOT/build/brasil-kernel-mok/brasil-grub-default"
GRUB_DEFAULT_TEST="$ROOT/scripts/tests/test-kernel-grub-default.sh"
DEBIAN_KERNEL_CONFIG="$ROOT/build/kernel-config/amd64-debian-trixie.config"

[[ -s "$BUILDER" && -s "$APT_BUILDER" && -s "$WORKFLOW" && -s "$GRUB_DEFAULT_HELPER" && -s "$GRUB_POST_UPDATE_HOOK" && -s "$GRUB_DEFAULT_TEST" && -s "$DEBIAN_KERNEL_CONFIG" ]] || {
    echo "Fluxo de empacotamento upstream 6.18 incompleto." >&2
    exit 1
}

grep -Fq 'https://cdn.kernel.org/pub/linux/kernel/v6.x' "$BUILDER"
grep -Fq '647F28654894E3BD457199BE38DBBDC86092693E' "$BUILDER"
grep -Fq 'linux-$VERSION.tar.sign' "$BUILDER"
grep -Fq 'xz -cd "$ARCHIVE"' "$BUILDER"
grep -Fq 'gpg --batch --homedir "$GNUPG_HOME" --status-fd 1 --verify "$SIGNATURE" -' "$BUILDER"
grep -Fq 'DEBIAN_KERNEL_CONFIG="$ROOT/build/kernel-config/amd64-debian-trixie.config"' "$BUILDER"
grep -Fq 'install -m 0644 "$DEBIAN_KERNEL_CONFIG" "$SOURCE_DIR/.config"' "$BUILDER"
grep -Fq 'make ARCH=x86_64 olddefconfig' "$BUILDER"
if grep -Fq 'x86_64_defconfig' "$BUILDER"; then
    echo "O construtor não pode retornar à configuração genérica mínima x86_64_defconfig." >&2
    exit 1
fi
for reference_config in CONFIG_X86_64=y CONFIG_GENERIC_CPU=y CONFIG_DRM_AMDGPU=m CONFIG_IWLWIFI=m CONFIG_THINKPAD_ACPI=m CONFIG_BLK_DEV_NVME=m CONFIG_NVME_CORE=m CONFIG_BT=m CONFIG_SND_SOC=m CONFIG_R8169=m; do
    grep -Fqx "$reference_config" "$DEBIAN_KERNEL_CONFIG" || {
        echo "Configuração Debian de referência ausente: $reference_config" >&2
        exit 1
    }
done
grep -Fq 'LOCALVERSION=-brasil kernelrelease' "$BUILDER"
grep -Fq 'LOCALVERSION=-brasil KDEB_PKGVERSION=' "$BUILDER"
grep -Fq 'KDEB_PKGVERSION="$DEBIAN_PACKAGE_VERSION"' "$BUILDER"
grep -Fq 'DEBIAN_PACKAGE_REVISION="9"' "$BUILDER"
grep -Fq 'DEBIAN_PACKAGE_VERSION="$VERSION-$DEBIAN_PACKAGE_REVISION"' "$BUILDER"
grep -Fq 'MOK_PACKAGE_VERSION="1.1.4"' "$BUILDER"
grep -Fq 'brasil-linux-kernel-mok (= 1.1.4)' "$APT_BUILDER"
grep -Fq '1.1.4' "$APT_BUILDER"
grep -Fq 'Version: 1.1.4' "$BUILDER"
grep -Fq 'MOK_PACKAGE_VERSION="1.1.4"' "$BUILDER"
grep -Fq 'Depends: mokutil, openssl, kdialog | zenity, pkexec, grub2-common' "$BUILDER"
grep -Fq 'On first KDE Plasma or Xfce login' "$BUILDER"
grep -Fq 'brasil-linux-kernel-mok-assistant.sh' "$BUILDER"
grep -Fq 'brasil-linux-kernel-mok-root.sh' "$BUILDER"
grep -Fq 'assistant.desktop' "$BUILDER"
grep -Fq 'autostart.desktop' "$BUILDER"
grep -Fq 'CONFIG_MODULE_SIG_ALL=y' "$BUILDER"
grep -Fq 'CONFIG_MODULE_SIG_HASH="sha256"' "$BUILDER"
grep -Fq 'hash_algorithm" == "sha256"' "$BUILDER"
for required_t495_config in CONFIG_DRM_AMDGPU=m CONFIG_IWLWIFI=m CONFIG_THINKPAD_ACPI=m CONFIG_BLK_DEV_NVME=m CONFIG_NVME_CORE=m CONFIG_BT=m CONFIG_SND_SOC=m CONFIG_SND_HDA_INTEL=m CONFIG_R8169=m CONFIG_PINCTRL_AMD=y CONFIG_I2C_PIIX4=m CONFIG_EXT4_FS=m; do
    grep -Fq "$required_t495_config" "$BUILDER" || {
        echo "Opção de hardware Debian/T495 ausente do kernel: $required_t495_config" >&2
        exit 1
    }
done
grep -Fq 'Módulo de hardware essencial ausente do pacote de kernel' "$BUILDER"
# The live ISO root is SquashFS/XZ and live-boot mounts it through OverlayFS.
# These features must be built into the BRASIL kernel, not left at x86_64_defconfig's unset defaults.
for live_kernel_config in \
    'scripts/config --enable CONFIG_BLK_DEV_LOOP' \
    'scripts/config --enable CONFIG_ISO9660_FS' \
    'scripts/config --enable CONFIG_SQUASHFS' \
    'scripts/config --enable CONFIG_SQUASHFS_XZ' \
    'scripts/config --enable CONFIG_OVERLAY_FS' \
    'CONFIG_BLK_DEV_LOOP=y' \
    'CONFIG_ISO9660_FS=y' \
    'CONFIG_SQUASHFS=y' \
    'CONFIG_SQUASHFS_XZ=y' \
    'CONFIG_XZ_DEC=y' \
    'CONFIG_OVERLAY_FS=y'; do
    grep -Fq "$live_kernel_config" "$BUILDER" || {
        echo "Configuração obrigatória do kernel live ausente: $live_kernel_config" >&2
        exit 1
    }
done
# The vanilla defconfig omits core desktop/live features that must be explicit.
for desktop_kernel_config in \
    'scripts/config --module CONFIG_DRM_BOCHS' \
    'scripts/config --enable CONFIG_FUSE_FS' \
    'scripts/config --enable CONFIG_USER_NS' \
    'scripts/config --enable CONFIG_MEMCG' \
    'scripts/config --module CONFIG_ZRAM' \
    'CONFIG_DRM_BOCHS=m' \
    'CONFIG_FUSE_FS=y' \
    'CONFIG_USER_NS=y' \
    'CONFIG_MEMCG=y' \
    'CONFIG_DRM_AMDGPU=m' \
    'CONFIG_IWLWIFI=m' \
    'CONFIG_THINKPAD_ACPI=m' \
    'CONFIG_BLK_DEV_NVME=m' \
    'CONFIG_NVME_CORE=m' \
    'CONFIG_BT=m' \
    'CONFIG_SND_SOC=m' \
    'CONFIG_SND_HDA_INTEL=m' \
    'CONFIG_R8169=m' \
    'CONFIG_PINCTRL_AMD=y' \
    'CONFIG_I2C_PIIX4=m' \
    'CONFIG_EXT4_FS=m' \
    'CONFIG_ZRAM=m'; do
    grep -Fq "$desktop_kernel_config" "$BUILDER" || {
        echo "Configuração de desktop/serviços ausente do kernel: $desktop_kernel_config" >&2
        exit 1
    }
done
grep -Fq 'ZRAM_MODULE=' "$BUILDER"
grep -Fq "Módulo zram ausente do pacote de kernel" "$BUILDER"
grep -Fq 'sbsign --key' "$BUILDER"
grep -Fq 'sbverify --cert' "$BUILDER"
grep -Fq 'linux-brasil-6.18' "$BUILDER"
grep -Fq 'linux-image-$KERNEL_RELEASE' "$BUILDER"
grep -Fq 'linux-headers-$KERNEL_RELEASE' "$BUILDER"

if grep -Eq 'git apply|patch[[:space:]]+-p[0-9]|quilt[[:space:]]+push|git am' "$BUILDER"; then
    echo "O fluxo upstream não deve aplicar patches." >&2
    exit 1
fi

grep -Fq 'KERNEL_PACKAGE_DIR' "$APT_BUILDER"
grep -Fq 'linux-image-6.18.' "$APT_BUILDER"
grep -Fq 'linux-headers-6.18.' "$APT_BUILDER"
grep -Fq 'linux-brasil-6.18' "$APT_BUILDER"
grep -Fq 'apt-get update' "$ROOT/scripts/tests/test-build-apt-repository.sh"
grep -Fq 'linux-brasil-6.18' "$ROOT/scripts/tests/test-build-apt-repository.sh"

grep -Fq 'debhelper' "$WORKFLOW"
grep -Fq 'https://www.kernel.org/releases.json' "$WORKFLOW"
grep -Fq 'moniker == "longterm"' "$WORKFLOW"
grep -Fq 'EXPECTED_VERSION="${VERSION}-9"' "$WORKFLOW"
grep -Fq 'package_version: ${{ steps.resolve.outputs.package_version }}' "$WORKFLOW"
grep -Fq 'echo "package_version=$EXPECTED_VERSION" >>"$GITHUB_OUTPUT"' "$WORKFLOW"
grep -Fq 'PACKAGE_VERSION: ${{ needs.resolve.outputs.package_version }}' "$WORKFLOW"
if grep -Fq 'PACKAGE_VERSION="${KERNEL_VERSION}-5"' "$WORKFLOW"; then
    echo "A reutilização APT não pode fixar uma revisão diferente da versão validada pelo resolver." >&2
    exit 1
fi
# Package-only pushes must republish the APT repository without compiling the
# upstream kernel. Reuse is permitted only through the authenticated APT source.
for reuse_guard in \
    'kernel_rebuild: ${{ steps.resolve.outputs.kernel_rebuild }}' \
    'KERNEL_REBUILD=false' \
    'scripts/build-upstream-kernel-deb.sh|' \
    'build/kernel-config/amd64-debian-trixie.config|' \
    'apt-get download' \
    'APT_SANDBOX_GROUP="$(id -gn _apt)"' \
    'install -d -o _apt -g "$APT_SANDBOX_GROUP" -m 0700 "$RUNNER_TEMP/kernel-packages"' \
    'URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/' \
    'Signed-By: $KEYRING' \
    'Acquire::AllowInsecureRepositories=false' \
    'sha256sum --check --strict SHA256SUMS' \
    "if: needs.resolve.outputs.kernel_rebuild == 'true'" \
    "if: needs.resolve.outputs.kernel_rebuild != 'true'"; do
    grep -Fq "$reuse_guard" "$WORKFLOW" || {
        echo "Separação entre recompilação e reutilização APT ausente: $reuse_guard" >&2
        exit 1
    }
done
if grep -Fq 'Prepare protected signing material and verify archive identity' "$WORKFLOW"; then
    echo "O fluxo antigo de assinatura misturada do kernel e do APT não deve voltar." >&2
    exit 1
fi
grep -Fq 'Prepare protected APT signing material and verify archive identity' "$WORKFLOW"
grep -Fq 'Prepare protected kernel MOK signing key' "$WORKFLOW"
# Package-only repository updates do not need the kernel compiler/toolchain.
APT_DEPENDENCY_BLOCK="$(sed -n '/Install Debian APT and BRASIL package dependencies/,/Install Debian kernel compilation dependencies/p' "$WORKFLOW")"
KERNEL_DEPENDENCY_BLOCK="$(sed -n '/Install Debian kernel compilation dependencies/,/Checkout/p' "$WORKFLOW")"
grep -Fq 'apt-utils' <<<"$APT_DEPENDENCY_BLOCK"
grep -Fq 'python3' <<<"$APT_DEPENDENCY_BLOCK"
for compiler_dependency in build-essential bison flex dwarves fakeroot sbsigntool libssl-dev; do
    if grep -Fq "$compiler_dependency" <<<"$APT_DEPENDENCY_BLOCK"; then
        echo "A dependência exclusiva da compilação foi movida para o bloco comum: $compiler_dependency" >&2
        exit 1
    fi
    grep -Fq "$compiler_dependency" <<<"$KERNEL_DEPENDENCY_BLOCK" || {
        echo "Dependência necessária à compilação do kernel ausente: $compiler_dependency" >&2
        exit 1
    }
done
grep -Fq "if: needs.resolve.outputs.kernel_rebuild == 'true'" <<<"$KERNEL_DEPENDENCY_BLOCK"
grep -Fq 'KERNEL_INPUT_CHANGED=true' "$WORKFLOW"
grep -Fq 'DEBIAN_PACKAGE_REVISION' "$WORKFLOW"
# APT publication must accept a new Debian package revision while keeping
# image, headers and metapackage pinned to the exact same package version.
for kernel_revision_guard in \
    'KERNEL_IMAGE_DEBIAN_VERSION="$package_version"' \
    'KERNEL_HEADERS_DEBIAN_VERSION="$package_version"' \
    'KERNEL_DEBIAN_VERSION" == "$KERNEL_IMAGE_DEBIAN_VERSION"' \
    'KERNEL_DEBIAN_VERSION" == "$KERNEL_HEADERS_DEBIAN_VERSION"' \
    'KERNEL_DEBIAN_VERSION" == "$KERNEL_VERSION-"*'; do
    grep -Fq "$kernel_revision_guard" "$APT_BUILDER" || {
        echo "O publicador APT precisa validar a revisão Debian do kernel sem fixá-la em -1: $kernel_revision_guard" >&2
        exit 1
    }
done
grep -Fq 'KERNEL_MOK_SIGNING_PEM' "$WORKFLOW"
grep -Fq 'APT_REPO_SIGNING_PRIVATE_KEY' "$WORKFLOW"
grep -Fq 'APT_REPO_SIGNING_PASSPHRASE' "$WORKFLOW"
grep -Fq 'actions/upload-pages-artifact@' "$WORKFLOW"
grep -Fq 'actions/deploy-pages@' "$WORKFLOW"
grep -Fq 'pages: write' "$WORKFLOW"
grep -Fq 'id-token: write' "$WORKFLOW"

if grep -Eq '^  pull_request:' "$WORKFLOW"; then
    echo "A publicação assinada não deve executar em pull requests." >&2
    exit 1
fi
grep -Fq '  push:' "$WORKFLOW"
grep -Fq '    branches: [main]' "$WORKFLOW"
grep -Fq '    - "build/brasil-wallpaper/**"' "$WORKFLOW"
grep -Fq '    - "build/brasil-release/**"' "$WORKFLOW"
grep -Fq '    - "build/brasil-t495-power/**"' "$WORKFLOW"
grep -Fq 'GITHUB_EVENT_NAME' "$WORKFLOW"
grep -Fq '    - cron: "17 4 * * *"' "$WORKFLOW"
if grep -Eq 'workflow_dispatch|FORCE_BUILD' "$WORKFLOW"; then
    echo "A publicação não deve exigir acionamento manual." >&2
    exit 1
fi

ISO_BUILDER="$ROOT/scripts/build-base-iso.sh"
GRUB_VALIDATION_HELPER="$ROOT/scripts/grub-entry-validation.sh"
[[ -s "$GRUB_VALIDATION_HELPER" ]] || {
    echo "Helper de validação literal das entradas GRUB ausente." >&2
    exit 1
}
source "$GRUB_VALIDATION_HELPER"
KERNEL_APT_ORIGIN_HOOK="$ROOT/build/hooks/9900-verify-brasil-kernel-apt-origin.hook.chroot"
[[ -s "$KERNEL_APT_ORIGIN_HOOK" ]] || {
    echo "Hook de verificação da origem APT do kernel ausente." >&2
    exit 1
}
grep -Fq 'apt-cache policy linux-brasil-6.18' "$KERNEL_APT_ORIGIN_HOOK"
grep -Fq 'https://brasillinuxoficial.github.io/BRASIL-LINUX' "$KERNEL_APT_ORIGIN_HOOK"
grep -Fq 'kernel-apt-policy.txt' "$KERNEL_APT_ORIGIN_HOOK"
grep -Fq '9900-verify-brasil-kernel-apt-origin.hook.chroot' "$ISO_BUILDER"
grep -Fq 'BUILD_KERNEL_APT_POLICY=' "$ISO_BUILDER"
grep -Fq 'kernel-apt-policy.txt' "$ISO_BUILDER"
# The image and the installed target must use Debian's signed UEFI chain
# and keep the Debian kernel first until the project's MOK is enrolled.
grep -Fq -- '--bootloaders "grub-pc grub-efi"' "$ISO_BUILDER"
grep -Fq -- '--uefi-secure-boot enable' "$ISO_BUILDER"
grep -Fq -- '--linux-flavours amd64' "$ISO_BUILDER"
grep -Fq 'LIVE_DEBIAN_KERNEL_RELEASE=' "$ISO_BUILDER"
grep -Fq 'GRUB_TOP_LEVEL="/boot/vmlinuz-%s"' "$ISO_BUILDER"
grep -Fq 'menuentry "Live system (amd64)"' "$ISO_BUILDER"
grep -Fq 'GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE"' "$ISO_BUILDER"
grep -Fq 'GRUB_EXPLICIT_ENTRY="$(awk -v title="$GRUB_EXPLICIT_ENTRY_TITLE"' "$ISO_BUILDER"
grep -Fq 'index($0, title) { in_entry=1 }' "$ISO_BUILDER"
grep -Fq 'source "$ROOT/scripts/grub-entry-validation.sh"' "$ISO_BUILDER"
grep -Fq 'brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE"' "$ISO_BUILDER"
grep -Fq 'brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"' "$ISO_BUILDER"
grep -Fq 'awk -v directive="$directive" -v expected_path="$expected_path"' "$GRUB_VALIDATION_HELPER"

# Debian kernel releases include a literal plus sign; the GRUB validator must
# compare parsed fields, not reinterpret the release as an extended regex.
GRUB_FIXTURE=$(
    cat <<'EOF'
menuentry "Live system (amd64)" {
    linux /live/vmlinuz-6.12.122+deb13-amd64 boot=live
    initrd /live/initrd.img-6.12.122+deb13-amd64
}
EOF
)
brasil_grub_entry_references_path "$GRUB_FIXTURE" linux "/live/vmlinuz-6.12.122+deb13-amd64"
brasil_grub_entry_references_path "$GRUB_FIXTURE" initrd "/live/initrd.img-6.12.122+deb13-amd64"
if brasil_grub_entry_references_path "$GRUB_FIXTURE" linux "/live/vmlinuz-6.12.122-deb13-amd64"; then
    echo "O validador GRUB aceitou incorretamente uma versão sem o caractere +." >&2
    exit 1
fi
grep -Fq 'CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"' "$ISO_BUILDER"
grep -Fq 'build/installer/calamares-bootloader-config' "$ISO_BUILDER"
grep -Fq 'EXPECTED_BUILD_KERNEL_PACKAGE_VERSION="${BUILD_KERNEL_RELEASE%-brasil}-9"' "$ISO_BUILDER"
grep -Fq 'EXPECTED_LIVE_KERNEL_PACKAGE_VERSION="${LIVE_BRASIL_KERNEL_RELEASE%-brasil}-9"' "$ISO_BUILDER"
# Installed-system kernel updates must refresh GRUB before Debian rebuilds grub.cfg.
bash -n "$GRUB_DEFAULT_HELPER"
sh -n "$GRUB_POST_UPDATE_HOOK"
bash -n "$GRUB_DEFAULT_TEST"
grep -Fq 'vmlinuz-*-amd64' "$GRUB_DEFAULT_HELPER"
grep -Fq 'vmlinuz-6.18.*-brasil' "$GRUB_DEFAULT_HELPER"
grep -Fq 'initrd.img-$release' "$GRUB_DEFAULT_HELPER"
grep -Fq 'GRUB_TOP_LEVEL' "$GRUB_DEFAULT_HELPER"
grep -Fq '"$MOKUTIL" --sb-state' "$GRUB_DEFAULT_HELPER"
grep -Fq '"$MOKUTIL" --test-key "$MOK_CERT"' "$GRUB_DEFAULT_HELPER"
grep -Fq 'exec "$HELPER" --select' "$GRUB_POST_UPDATE_HOOK"
grep -Fq '[ "$#" -eq 2 ]' "$GRUB_POST_UPDATE_HOOK"
grep -Fq '/etc/initramfs/post-update.d/brasil-grub-default' "$BUILDER"
grep -Fq '/usr/libexec/brasil-linux-kernel-grub-default' "$BUILDER"
grep -Fq '/usr/libexec/brasil-linux-kernel-grub-default --refresh' "$BUILDER"
grep -Fq 'scripts/brasil-linux-kernel-grub-default.sh|' "$WORKFLOW"
grep -Fq 'scripts/tests/test-kernel-grub-default.sh' "$WORKFLOW"
for required_live_config in \
    'CONFIG_BLK_DEV_LOOP=y' \
    'CONFIG_ISO9660_FS=y' \
    'CONFIG_SQUASHFS=y' \
    'CONFIG_SQUASHFS_XZ=y' \
    'CONFIG_XZ_DEC=y' \
    'CONFIG_OVERLAY_FS=y' \
    'CONFIG_DRM_BOCHS=m' \
    'CONFIG_USER_NS=y' \
    'CONFIG_MEMCG=y' \
    'CONFIG_DRM_AMDGPU=m' \
    'CONFIG_IWLWIFI=m' \
    'CONFIG_THINKPAD_ACPI=m' \
    'CONFIG_BLK_DEV_NVME=m' \
    'CONFIG_NVME_CORE=m' \
    'CONFIG_BT=m' \
    'CONFIG_SND_SOC=m' \
    'CONFIG_SND_HDA_INTEL=m' \
    'CONFIG_R8169=m' \
    'CONFIG_PINCTRL_AMD=y' \
    'CONFIG_I2C_PIIX4=m' \
    'CONFIG_EXT4_FS=m' \
    'CONFIG_ZRAM=m' \
    'CONFIG_FUSE_FS=y'; do
    grep -Fq "$required_live_config" "$ISO_BUILDER" || {
        echo "A validação da ISO não exige suporte completo ao kernel live: $required_live_config" >&2
        exit 1
    }
done

# apt-cache policy imprime a URI base sem a barra final. As fontes APT
# configuradas no build continuam usando a barra final, como antes.
APT_POLICY_REPO_URI='https://brasillinuxoficial.github.io/BRASIL-LINUX'
grep -Fq "REPOSITORY_URI='$APT_POLICY_REPO_URI'" "$KERNEL_APT_ORIGIN_HOOK"
grep -Fq 'grep -Fq "$REPOSITORY_URI"' "$KERNEL_APT_ORIGIN_HOOK"
grep -Fq "! grep -Fq '$APT_POLICY_REPO_URI' \"\$BUILD_KERNEL_APT_POLICY\"" "$ISO_BUILDER"
if grep -Fq "! grep -Fq '$APT_POLICY_REPO_URI/' \"\$BUILD_KERNEL_APT_POLICY\"" "$ISO_BUILDER"; then
    echo "A verificação da saída apt-cache policy não pode exigir barra final." >&2
    exit 1
fi
grep -Fq 'URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/' "$ISO_BUILDER"

# The local packages.chroot inputs are used only for the first chroot install.
# They must be removed before live-build's later binary archive passes.
LOCAL_PACKAGE_CLEANUP_LINE="$(grep -nF 'rmdir config/packages.chroot' "$ISO_BUILDER" | cut -d: -f1)"
CHROOT_INSTALL_LINE="$(grep -nF 'lb chroot' "$ISO_BUILDER" | head -n 1 | cut -d: -f1)"
INSTALLER_PHASE_LINE="$(grep -nF 'lb installer' "$ISO_BUILDER" | cut -d: -f1)"
if [[ -z "$LOCAL_PACKAGE_CLEANUP_LINE" || -z "$CHROOT_INSTALL_LINE" || -z "$INSTALLER_PHASE_LINE" ||
    "$LOCAL_PACKAGE_CLEANUP_LINE" -le "$CHROOT_INSTALL_LINE" ||
    "$LOCAL_PACKAGE_CLEANUP_LINE" -ge "$INSTALLER_PHASE_LINE" ]]; then
    echo "Os pacotes locais BRASIL devem ser removidos depois de lb chroot e antes das fases installer/binary." >&2
    exit 1
fi
grep -Fq 'package_status' "$ISO_BUILDER"
grep -Fq 'config/packages.chroot' "$ISO_BUILDER"
grep -Fq 'file:/packages' "$ISO_BUILDER"

APT_BINARY_POLICY_DIAGNOSTICS="$ROOT/build/apt/brasil-binary-apt-policy.conf.binary"
[[ -s "$APT_BINARY_POLICY_DIAGNOSTICS" ]] || {
    echo "Diagnóstico da política APT na fase binary ausente." >&2
    exit 1
}
grep -Fq 'APT::Update::Post-Invoke-Success' "$APT_BINARY_POLICY_DIAGNOSTICS"
grep -Fq 'apt-cache policy brasil-linux-archive-keyring brasil-release brasil-t495-power brasil-wallpaper 2>&1 || true' "$APT_BINARY_POLICY_DIAGNOSTICS"
grep -Fq 'apt-cache madison brasil-linux-archive-keyring brasil-release brasil-t495-power brasil-wallpaper 2>&1 || true' "$APT_BINARY_POLICY_DIAGNOSTICS"
grep -Fq 'apt-get -s -V -o Debug::NoLocking=1 -o Debug::pkgProblemResolver=true dist-upgrade 2>&1 || true' "$APT_BINARY_POLICY_DIAGNOSTICS"
grep -Fq 'dpkg-query -W brasil-linux-archive-keyring brasil-release brasil-t495-power brasil-wallpaper 2>&1 || true' "$APT_BINARY_POLICY_DIAGNOSTICS"
grep -Fq 'Debug::pkgPolicy "true"' "$APT_BINARY_POLICY_DIAGNOSTICS"
grep -Fq 'config/archives/brasil-apt-policy.conf.binary' "$ISO_BUILDER"
if grep -Eiq 'trusted=yes|allow-insecure|allow-downgrades|allow-unauthenticated' "$APT_BINARY_POLICY_DIAGNOSTICS"; then
    echo "O diagnóstico APT não pode relaxar autenticação nem permitir downgrades." >&2
    exit 1
fi

if grep -Fq 'chroot "$BUILD_ROOT" /usr/bin/apt-cache policy linux-brasil-6.18' "$ISO_BUILDER"; then
    echo "A origem APT não pode ser verificada depois da limpeza das fontes pelo live-build." >&2
    exit 1
fi
ISO_WORKFLOW="$ROOT/.github/workflows/iso-base.yml"
README="$ROOT/README.md"
SECURITY_DOC="$ROOT/docs/SECURITY.md"
APT_DOC="$ROOT/docs/APT-REPOSITORY.md"
for path in "$ISO_BUILDER" "$ISO_WORKFLOW" "$README" "$SECURITY_DOC" "$APT_DOC"; do
    [[ -s "$path" ]] || {
        echo "Arquivo necessário à política de kernel ausente: $path" >&2
        exit 1
    }
    if grep -Eiq 'zabbly|BRASIL_ZABBLY_KERNEL_DIR|kernel-artifacts' "$path"; then
        echo "Referência residual ao kernel Zabbly encontrada em $path." >&2
        exit 1
    fi
done

for obsolete in \
    "$ROOT/.github/workflows/sign-zabbly-kernel.yml" \
    "$ROOT/docs/ZABBLY-KERNEL.md" \
    "$ROOT/scripts/sign-zabbly-kernel.sh" \
    "$ROOT/scripts/prepare-zabbly-kernel-iso-bundle.sh" \
    "$ROOT/scripts/tests/test-zabbly-iso-integration.sh"; do
    [[ ! -e "$obsolete" ]] || {
        echo "Arquivo obsoleto do fluxo Zabbly ainda existe: $obsolete" >&2
        exit 1
    }
done

grep -Fq 'DEBIAN_KERNEL_META_STATUS=' "$ISO_BUILDER"
grep -Fq 'linux-image-amd64' "$ISO_BUILDER"
grep -Fq 'BUILD_KERNEL_INITRAMFS="$BUILD_ROOT/boot/initrd.img-$BUILD_KERNEL_RELEASE"' "$ISO_BUILDER"
grep -Fq 'chroot "$BUILD_ROOT" /usr/sbin/update-initramfs -c -k "$BUILD_KERNEL_RELEASE"' "$ISO_BUILDER"
grep -Fq 'chroot "$BUILD_ROOT" /usr/sbin/update-initramfs -u -k "$BUILD_KERNEL_RELEASE"' "$ISO_BUILDER"
grep -Fq 'BUILD_KERNEL_INITRAMFS' "$ISO_BUILDER"
grep -Fq 'docs/UPSTREAM-KERNEL.md' "$README"

echo "Política upstream 6.18: fonte kernel.org, assinatura PGP fixada, ausência de patches, assinatura Secure Boot e publicação APT conferidas."
