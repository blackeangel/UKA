# UKA 5.39 — Universal localized installer

This package contains the installer framework for Magisk, KernelSU and APatch module managers.

## Languages

- Russian (`ru`)
- English (`en`)
- German (`de`)
- Ukrainian (`uk`)

The installer detects the Android system locale. To override it, create `/data/adb/uka-language` containing exactly one language code: `ru`, `en`, `de` or `uk`. If the file is absent or invalid, the system locale is used; English is the fallback.

Translations are stored in `lang/<code>.sh`. To add a language, copy `lang/en.sh`, translate every `T_*` value, and add its code to the language validation in `customize.sh`.

## Installation checks

The installer checks ARM64, write access to `/data`, required directories and the presence of all four payload archives before extracting payloads.

Required payloads (not included in this reduced development package):

- `bin64.tar.xz`
- `binary64.tar.xz`
- `python31_64.tar.xz`
- `aik64.tar.xz`

Copy these four original UKA 5.39 archives into the ZIP root before installing. This reduced package intentionally omits them; installation will stop with a localized error until they are added.

## Compatibility note

Install through the module manager's ZIP installer. The bundled `META-INF` recovery entry point remains the Magisk installer entry point; this package does not claim native recovery installation support for KernelSU/APatch. KernelSU system overlays may require a compatible metamodule, depending on the device and manager configuration.
