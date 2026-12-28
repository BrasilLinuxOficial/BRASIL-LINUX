# Bluetooth OBEX compatibility on Debian Trixie

## Problem

Debian 13 Trixie currently ships `bluez-obexd 5.82-1.1`. On KDE systems
without Evolution Data Server, this version can try to contact
`org.gnome.evolution.dataserver.Sources5` during OBEX initialization. The
failed phonebook backend may cause the OBEX daemon to miss registration of
its server profiles, including Object Push and File Transfer.

The issue is tracked upstream in BlueZ #2694 and in Debian bug #1123793.
The upstream registration-order fix is included in BlueZ 5.88.

## BRASIL workaround

The optional `brasil-bluez-obex-policy` package installs only a drop-in for
the Debian `obex.service` **user** unit and a small launcher. It does not
replace `bluetooth.service`, change controller settings, add GNOME packages,
or alter the system Bluetooth daemon.

For vulnerable `bluez-obexd` versions earlier than 5.88, the launcher starts
OBEX with `-P pbap,irmc`. This skips the two phonebook/contact-dependent
plugins while allowing Object Push, File Transfer, Message Access Server and
Message Notification Server profiles to register.

**Trade-off:** server-side PBAP phonebook and IrMC contact synchronisation
are unavailable while this workaround is active. File transfer profiles
remain enabled. The workaround is version-aware: once Debian supplies
`bluez-obexd 5.88` or newer, the launcher uses the normal OBEX defaults,
so PBAP and IrMC are no longer disabled.

## Applying and reverting

The package is installed through the signed BRASIL APT repository and in the
Calamares live system. Its hidden KDE/Xfce autostart helper reloads the current
user's systemd manager at the next desktop login and restarts `obex.service`
only if it is already active. It performs this refresh once per package
version. A package update made during an active session therefore takes
effect after the next login to either installed desktop; no system-wide Bluetooth restart is needed.

Removing `brasil-bluez-obex-policy` removes the drop-in, launcher and
autostart helper. The normal Debian `obex.service` is restored for new user
sessions. An already-running user manager keeps its in-memory unit state
until that session logs out or reloads its own units.

## Validation

The package test checks the generated .deb, the exact user-unit drop-in,
the two excluded plugin names, version-based restoration on BlueZ 5.88+,
and the one-time user-session refresh. The test does not require Bluetooth
hardware or install Evolution Data Server.
