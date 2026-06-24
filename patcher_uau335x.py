#!/usr/bin/env python3
"""
Uau335x patcher for WoW 3.3.5a build 12340
============================================

Uau335x is an auditable client-extension project for private,
community-controlled WotLK environments.

This patcher is intentionally boring engineering: it reads a clean Wow.exe,
verifies exact bytes at known virtual addresses or PE-header file offsets,
and writes a separate
Wow.uau335x.exe that has the requested Uau335x feature state.

The input executable is never modified in place.

Project intent
--------------

Uau335x exists to enable client-side quality-of-life and information features
for old 3.3.5a clients: better UI state handling, richer FrameXML-facing data,
Lua extension points, and eventually an explicit Uau335x native runtime.

Automation is not supported. Uau335x should help interfaces present
information and manual choices; it should not turn those interfaces into input
or action automation.

That distinction matters. Some client restrictions are broad mechanical gates:
they block useful UI updates and also happen to block other behavior. Uau335x
chooses narrow patches over broad bypasses. When a feature only needs UI state,
we patch the specific UI-state call sites instead of disabling the shared global
protected-function check that many unrelated paths use.

In particular, combat-time UI-state changes and combat-time protected-action
mutation are not the same thing.

    UI state:
        Show(), Hide(), Enable(), Disable(), SetPoint(), ClearAllPoints()
        These affect presentation, layout, and manual availability of controls.

    Protected action meaning:
        SetAttribute() and similar action-definition mechanics.
        These can change what a secure control does. Uau335x deliberately does
        not patch that surface.

The original client policy was reasonable for its time, but it is not treated
as sacred. We preserve the parts that express the culture we want: transparent,
auditable QoL and information features, not automation.

Feature sections
----------------

The patcher is organized into named feature sections. Users can enable or
disable sections explicitly.

Current sections:

    ui-state
        Narrow UI-state branch patches for presentation/layout/manual state.

    loader
        Explicit Uau335x.dll bootstrap. The loader is kept small and auditable:
        one startup hook, one bootstrap stub, one DLL-name string, and one
        PE-header virtual-size normalization needed for the .text tail stub.

    dead-chat
        Reserved for a future chat-related QoL patch. No byte patches are
        defined here yet.

Default behavior
----------------

With no --enable/--disable flags, this script produces the default expected
state of Wow.uau335x.exe for the feature catalogue embedded in this file.

For each patch site:

    enabled feature:
        original bytes  -> patched bytes
        patched bytes   -> accepted as already enabled

    disabled feature:
        patched bytes   -> restored to original bytes
        original bytes  -> accepted as already disabled

Anything else is refused. This makes the output deterministic and keeps the
patch state auditable.

Safety behavior
---------------

The patcher:

    * never modifies the input executable in place;
    * writes a separate output executable;
    * maps virtual addresses through the PE section table;
    * treats PE-header edits as explicit file-offset patches;
    * verifies the exact original/patched bytes before changing a site;
    * is idempotent in both directions;
    * refuses files that do not match the expected bytes for build 12340;
    * can write a manifest describing the feature state and byte changes.

Recommended usage
-----------------

Keep a clean backup of your original client executable.

Default Uau335x state:

    python patcher_uau335x.py Wow.exe

Explicit output path:

    python patcher_uau335x.py Wow.exe -o Wow.uau335x.exe

List features:

    python patcher_uau335x.py --list-features

Customize feature state:

    python patcher_uau335x.py Wow.exe --disable ui-state
    python patcher_uau335x.py Wow.exe --enable loader

This tool is for users who understand what they are modifying and why. Use it
only in environments where you have permission to run a modified client.

Signed,
Some dude that still thinks readable engineering is a moral value.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import argparse
import shutil
import struct
import sys


# The client analyzed for this patch catalogue is WoW 3.3.5a build 12340.
# Most addresses are virtual addresses as shown by RE tooling when the PE image
# is loaded at its normal image base, usually 0x00400000.
#
# PE-header edits are represented as explicit file offsets because they do not
# live inside a mapped section and should not be forced through VA -> file-offset
# mapping.


@dataclass(frozen=True)
class BytePatch:
    """
    One exact byte patch at one location.

    Most patches use virtual_address and are mapped through the PE section table.
    PE-header patches use file_offset directly because they are outside normal
    section VA mapping.

    Exactly one of virtual_address or file_offset must be provided.
    """

    name: str
    virtual_address: int | None
    expected_bytes: bytes
    patched_bytes: bytes
    file_offset: int | None = None
    note: str = ""

    def __post_init__(self) -> None:
        if len(self.expected_bytes) != len(self.patched_bytes):
            raise ValueError(
                f"{self.name}: expected_bytes and patched_bytes must have equal length"
            )

        if (self.virtual_address is None) == (self.file_offset is None):
            raise ValueError(
                f"{self.name}: provide exactly one of virtual_address or file_offset"
            )


@dataclass(frozen=True)
class PatchFeature:
    """A user-selectable patch section."""

    key: str
    title: str
    description: str
    default_enabled: bool
    patches: tuple[BytePatch, ...]


@dataclass(frozen=True)
class Section:
    """A PE section table entry needed for VA -> file-offset mapping."""

    name: str
    virtual_address: int
    virtual_size: int
    raw_pointer: int
    raw_size: int

    def contains_rva(self, rva: int) -> bool:
        # Some PE files have VirtualSize smaller or larger than SizeOfRawData.
        # For address mapping, use the larger span, but still reject addresses
        # that land outside bytes actually present in the file.
        mapped_span = max(self.virtual_size, self.raw_size)
        return self.virtual_address <= rva < self.virtual_address + mapped_span

    def rva_to_file_offset(self, rva: int) -> int:
        offset_inside_section = rva - self.virtual_address

        if offset_inside_section >= self.raw_size:
            raise ValueError(
                f"RVA 0x{rva:08X} lands in virtual-only tail of section {self.name}"
            )

        return self.raw_pointer + offset_inside_section


@dataclass(frozen=True)
class PeImage:
    """Small PE32 parser result: image base plus section list."""

    image_base: int
    sections: tuple[Section, ...]

    def virtual_address_to_file_offset(self, virtual_address: int) -> tuple[int, Section]:
        rva = virtual_address - self.image_base

        if rva < 0:
            raise ValueError(
                f"VA 0x{virtual_address:08X} is below image base "
                f"0x{self.image_base:08X}"
            )

        for section in self.sections:
            if section.contains_rva(rva):
                return section.rva_to_file_offset(rva), section

        raise ValueError(f"Could not map VA 0x{virtual_address:08X} to a file offset")


@dataclass(frozen=True)
class PatchResult:
    feature_key: str
    feature_enabled: bool
    patch_name: str
    virtual_address: int | None
    file_offset: int
    location_kind: str
    section_name: str
    before: bytes
    after: bytes
    status: str


UI_STATE_FEATURE = PatchFeature(
    key="ui-state",
    title="UI state during combat",
    description=(
        "Narrow branch patches for existing UI presentation/layout/manual state "
        "methods. This section does not patch protected action-definition "
        "mechanics such as SetAttribute()."
    ),
    default_enabled=True,
    patches=(
        # Shared Show/Hide helpers. These are reached after Lua-facing wrappers.
        BytePatch("Hide helper", 0x0048F62A, b"\x75\x1B", b"\xEB\x1B"),
        BytePatch("Show helper", 0x0048F66A, b"\x75\x1B", b"\xEB\x1B"),
        # Lua-facing frame Show/Hide wrappers.
        BytePatch("Show wrapper", 0x0049FDA6, b"\x75\x1A", b"\xEB\x1A"),
        BytePatch("Hide wrapper", 0x0049FE06, b"\x75\x1A", b"\xEB\x1A"),
        # Lua-facing button Enable/Disable wrappers.
        BytePatch("Enable wrapper", 0x009770C6, b"\x75\x1A", b"\xEB\x1A"),
        BytePatch("Disable wrapper", 0x00977136, b"\x75\x1A", b"\xEB\x1A"),
        # Lua-facing anchor/layout wrappers.
        BytePatch("SetPoint wrapper", 0x0049DB4D, b"\x75\x21", b"\xEB\x21"),
        BytePatch("ClearAllPoints wrapper", 0x0049E046, b"\x75\x1A", b"\xEB\x1A"),
    ),
)

UAU335X_LOADER = PatchFeature(
    key="loader",
    title="Uau335x native runtime loader",
    description=(
        "Load Uau335x.dll once during client startup using a small auditable "
        "bootstrap stub placed in .text tail padding. This does not overwrite "
        "the original ScanDLLGlue path."
    ),
    default_enabled=True,
    patches=(
        BytePatch(
            name=".text virtual-size normalization",
            virtual_address=None,
            file_offset=0x00000210,
            expected_bytes=bytes.fromhex("B3 D3 5D 00"),
            patched_bytes=bytes.fromhex("00 E0 5D 00"),
            note=(
                "Rounds .text VirtualSize up to section alignment so the "
                "verified .text tail stub is inside the mapped image."
            ),
        ),
        BytePatch(
            name="startup fiber-entry hook",
            virtual_address=0x0040B7D0,
            expected_bytes=bytes.fromhex("55 8B EC E8 98 B5 FF FF"),
            patched_bytes=bytes.fromhex("E9 EB 2B 5D 00 90 90 90"),
            note=(
                "Redirects the one-shot startup fiber entry to the Uau335x "
                "loader stub, which replays these stolen original bytes."
            ),
        ),
        BytePatch(
            name="loader stub",
            virtual_address=0x009DE3C0,
            expected_bytes=bytes(26),
            patched_bytes=bytes.fromhex(
                "68 70 42 9E 00 "
                "E8 16 E1 E8 FF "
                "83 C4 04 "
                "55 "
                "8B EC "
                "E8 9B 89 A2 FF "
                "E9 FE D3 A2 FF"
            ),
            note=(
                "push \"Uau335x.dll\"; call LoadLibraryA wrapper; restore stack; "
                "replay original fiber-entry prologue/call; jump back."
            ),
        ),
        BytePatch(
            name="DLL name string",
            virtual_address=0x009E4270,
            expected_bytes=bytes(12),
            patched_bytes=b"Uau335x.dll\x00",
            note="Stores the explicit DLL name used by the loader stub.",
        ),
    ),
)

DEAD_CHAT_FEATURE = PatchFeature(
    key="dead-chat",
    title="Dead-chat QoL",
    description=(
        "Reserved for a future chat-related QoL patch. No byte patches are "
        "defined yet."
    ),
    default_enabled=False,
    patches=(),
)

FEATURES: tuple[PatchFeature, ...] = (
    UI_STATE_FEATURE,
    UAU335X_LOADER,
    DEAD_CHAT_FEATURE,
)

FEATURE_BY_KEY: dict[str, PatchFeature] = {feature.key: feature for feature in FEATURES}


# The default feature set defines the expected Wow.uau335x.exe state.
# Change default_enabled deliberately and document why; do not let feature state
# drift as a side effect of adding patch definitions.


def read_u16(buffer: bytes | bytearray, offset: int) -> int:
    return struct.unpack_from("<H", buffer, offset)[0]


def read_u32(buffer: bytes | bytearray, offset: int) -> int:
    return struct.unpack_from("<I", buffer, offset)[0]


def parse_pe32_image(buffer: bytes | bytearray) -> PeImage:
    """
    Parse just enough of a PE32 image to convert virtual addresses into file
    offsets.

    This is deliberately small and dependency-free. We do not need a full PE
    library for exact verified byte patches.
    """

    if len(buffer) < 0x40:
        raise ValueError("Input is too small to be an MZ executable")

    if buffer[:2] != b"MZ":
        raise ValueError("Input is not an MZ executable")

    pe_header_offset = read_u32(buffer, 0x3C)

    if pe_header_offset < 0 or pe_header_offset + 4 > len(buffer):
        raise ValueError("PE header offset is outside the file")

    if buffer[pe_header_offset:pe_header_offset + 4] != b"PE\0\0":
        raise ValueError("Input is not a PE executable")

    file_header_offset = pe_header_offset + 4

    number_of_sections = read_u16(buffer, file_header_offset + 2)
    optional_header_size = read_u16(buffer, file_header_offset + 16)

    optional_header_offset = file_header_offset + 20
    optional_header_magic = read_u16(buffer, optional_header_offset)

    if optional_header_magic != 0x10B:
        raise ValueError(
            f"Expected PE32 optional header magic 0x010B, "
            f"found 0x{optional_header_magic:04X}"
        )

    image_base = read_u32(buffer, optional_header_offset + 28)
    section_table_offset = optional_header_offset + optional_header_size

    sections: list[Section] = []

    for index in range(number_of_sections):
        entry_offset = section_table_offset + index * 40

        if entry_offset + 40 > len(buffer):
            raise ValueError("Section table extends outside the file")

        raw_name = buffer[entry_offset:entry_offset + 8]
        name = raw_name.rstrip(b"\0").decode("ascii", errors="replace")

        virtual_size = read_u32(buffer, entry_offset + 8)
        virtual_address = read_u32(buffer, entry_offset + 12)
        raw_size = read_u32(buffer, entry_offset + 16)
        raw_pointer = read_u32(buffer, entry_offset + 20)

        sections.append(
            Section(
                name=name,
                virtual_address=virtual_address,
                virtual_size=virtual_size,
                raw_pointer=raw_pointer,
                raw_size=raw_size,
            )
        )

    return PeImage(image_base=image_base, sections=tuple(sections))


def resolve_feature_state(enable_keys: list[str], disable_keys: list[str]) -> dict[str, bool]:
    """Return final desired feature state after CLI overrides."""

    unknown = sorted((set(enable_keys) | set(disable_keys)) - set(FEATURE_BY_KEY))
    if unknown:
        raise ValueError(
            "Unknown feature(s): " + ", ".join(unknown) +
            ". Use --list-features to see valid feature keys."
        )

    both = sorted(set(enable_keys) & set(disable_keys))
    if both:
        raise ValueError("Feature(s) cannot be both enabled and disabled: " + ", ".join(both))

    state = {feature.key: feature.default_enabled for feature in FEATURES}

    for key in enable_keys:
        state[key] = True

    for key in disable_keys:
        state[key] = False

    return state


def resolve_patch_location(
    pe_image: PeImage,
    patch: BytePatch,
) -> tuple[int, str, str]:
    """
    Resolve a patch location to a file offset.

    Returns:
        file_offset, location_kind, section_name

    location_kind is "VA" for section-mapped virtual-address patches and
    "file-offset" for explicit raw file-offset patches such as PE headers.
    """

    if patch.file_offset is not None:
        return patch.file_offset, "file-offset", "PE header/raw file"

    assert patch.virtual_address is not None
    file_offset, section = pe_image.virtual_address_to_file_offset(patch.virtual_address)
    return file_offset, "VA", section.name


def format_optional_va(virtual_address: int | None) -> str:
    if virtual_address is None:
        return "n/a"
    return f"0x{virtual_address:08X}"


def apply_one_patch(
    buffer: bytearray,
    pe_image: PeImage,
    feature: PatchFeature,
    feature_enabled: bool,
    patch: BytePatch,
) -> PatchResult:
    """Apply or restore one patch according to desired feature state."""

    file_offset, location_kind, section_name = resolve_patch_location(pe_image, patch)
    span = len(patch.expected_bytes)

    if file_offset < 0:
        raise ValueError(
            f"{feature.key}/{patch.name}: negative file offset 0x{file_offset:08X}"
        )

    if file_offset + span > len(buffer):
        raise ValueError(
            f"{feature.key}/{patch.name}: byte range extends outside the file "
            f"at file offset 0x{file_offset:08X}"
        )

    current_bytes = bytes(buffer[file_offset:file_offset + span])

    desired_bytes = patch.patched_bytes if feature_enabled else patch.expected_bytes
    alternate_bytes = patch.expected_bytes if feature_enabled else patch.patched_bytes

    if current_bytes == desired_bytes:
        status = "already enabled" if feature_enabled else "already disabled"
        after_bytes = current_bytes
    elif current_bytes == alternate_bytes:
        buffer[file_offset:file_offset + span] = desired_bytes
        status = "enabled" if feature_enabled else "disabled/restored"
        after_bytes = desired_bytes
    else:
        desired_state = "enabled" if feature_enabled else "disabled"
        raise RuntimeError(
            f"{feature.key}/{patch.name}: cannot set desired state {desired_state}. "
            f"Expected either {patch.expected_bytes.hex(' ')} or "
            f"{patch.patched_bytes.hex(' ')}, but found {current_bytes.hex(' ')} "
            f"at file offset 0x{file_offset:08X}. This executable may be a "
            f"different build or may already have unrelated modifications."
        )

    return PatchResult(
        feature_key=feature.key,
        feature_enabled=feature_enabled,
        patch_name=patch.name,
        virtual_address=patch.virtual_address,
        file_offset=file_offset,
        location_kind=location_kind,
        section_name=section_name,
        before=current_bytes,
        after=after_bytes,
        status=status,
    )


def apply_feature_state(
    buffer: bytearray,
    pe_image: PeImage,
    feature_state: dict[str, bool],
) -> list[PatchResult]:
    """Apply all patch sections to the requested enabled/disabled state."""

    results: list[PatchResult] = []

    print(f"Image base: 0x{pe_image.image_base:08X}")
    print()

    for feature in FEATURES:
        enabled = feature_state[feature.key]
        state_text = "enabled" if enabled else "disabled"

        print(f"[{feature.key}] {feature.title}")
        print(f"  desired: {state_text}")
        print(f"  {feature.description}")

        if not feature.patches:
            print("  patches: none defined yet")
            print()
            continue

        for patch in feature.patches:
            result = apply_one_patch(
                buffer=buffer,
                pe_image=pe_image,
                feature=feature,
                feature_enabled=enabled,
                patch=patch,
            )
            results.append(result)

            print(f"  {patch.name}")
            print(f"    location: {result.location_kind}")
            print(f"    VA:       {format_optional_va(result.virtual_address)}")
            print(f"    file off: 0x{result.file_offset:08X}")
            print(f"    section:  {result.section_name}")
            print(f"    before:   {result.before.hex(' ')}")
            print(f"    after:    {result.after.hex(' ')}")
            print(f"    status:   {result.status}")
            if patch.note:
                print(f"    note:     {patch.note}")

        print()

    return results


def any_result_changed(results: list[PatchResult]) -> bool:
    return any(result.before != result.after for result in results)


def default_output_path(input_path: Path) -> Path:
    """Produce a conservative default output name beside the input executable."""

    return input_path.with_name(f"{input_path.stem}.uau335x{input_path.suffix}")


def default_manifest_path(output_path: Path) -> Path:
    return output_path.with_suffix(output_path.suffix + ".manifest.txt")


def write_manifest(
    manifest_path: Path,
    input_path: Path,
    output_path: Path,
    pe_image: PeImage,
    feature_state: dict[str, bool],
    results: list[PatchResult],
) -> None:
    """Write a plain-text patch manifest beside the output executable."""

    lines: list[str] = []
    lines.append("Uau335x patch manifest")
    lines.append("======================")
    lines.append("")
    lines.append(f"Input:      {input_path}")
    lines.append(f"Output:     {output_path}")
    lines.append(f"Image base: 0x{pe_image.image_base:08X}")
    lines.append("")
    lines.append("Feature state:")

    for feature in FEATURES:
        state_text = "enabled" if feature_state[feature.key] else "disabled"
        lines.append(f"  {feature.key}: {state_text}")

    lines.append("")
    lines.append("Patch sites:")

    if not results:
        lines.append("  No byte patch sites were processed.")
    else:
        for result in results:
            lines.append(f"  [{result.feature_key}] {result.patch_name}")
            lines.append(f"    desired:  {'enabled' if result.feature_enabled else 'disabled'}")
            lines.append(f"    location: {result.location_kind}")
            lines.append(f"    VA:       {format_optional_va(result.virtual_address)}")
            lines.append(f"    file off: 0x{result.file_offset:08X}")
            lines.append(f"    section:  {result.section_name}")
            lines.append(f"    before:   {result.before.hex(' ')}")
            lines.append(f"    after:    {result.after.hex(' ')}")
            lines.append(f"    status:   {result.status}")

    lines.append("")
    manifest_path.write_text("\n".join(lines), encoding="utf-8")


def patch_executable(
    input_path: Path,
    output_path: Path,
    feature_state: dict[str, bool],
    write_manifest_file: bool,
    manifest_path: Path | None,
) -> None:
    """
    Copy input_path to output_path, then apply the requested feature state.

    The input file is never modified.
    """

    if not input_path.exists():
        raise FileNotFoundError(f"Input file does not exist: {input_path}")

    if input_path.resolve() == output_path.resolve():
        raise ValueError("Refusing to patch in place. Choose a separate output path.")

    print(f"Input:  {input_path}")
    print(f"Output: {output_path}")
    print()

    shutil.copy2(input_path, output_path)

    buffer = bytearray(output_path.read_bytes())
    pe_image = parse_pe32_image(buffer)

    results = apply_feature_state(buffer, pe_image, feature_state)

    output_path.write_bytes(buffer)

    if write_manifest_file:
        final_manifest_path = manifest_path or default_manifest_path(output_path)
        write_manifest(
            manifest_path=final_manifest_path,
            input_path=input_path,
            output_path=output_path,
            pe_image=pe_image,
            feature_state=feature_state,
            results=results,
        )
        print(f"Manifest: {final_manifest_path}")

    if any_result_changed(results):
        print(f"Done. Wrote requested Uau335x executable state: {output_path}")
    else:
        print(f"Done. Output executable already matched requested Uau335x state: {output_path}")


def print_feature_list() -> None:
    print("Available Uau335x patch features:")
    print()

    for feature in FEATURES:
        default_text = "enabled" if feature.default_enabled else "disabled"
        patch_count = len(feature.patches)
        patch_word = "patch" if patch_count == 1 else "patches"

        print(f"  {feature.key}")
        print(f"    title:   {feature.title}")
        print(f"    default: {default_text}")
        print(f"    patches: {patch_count} {patch_word}")
        print(f"    {feature.description}")
        print()


def parse_arguments(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Patch a WoW 3.3.5a build 12340 executable to the requested "
            "Uau335x feature state."
        )
    )

    parser.add_argument(
        "input",
        type=Path,
        nargs="?",
        help="Path to the input Wow.exe copy.",
    )

    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        help=(
            "Path for the patched executable. "
            "Default: <input-stem>.uau335x<extension>"
        ),
    )

    parser.add_argument(
        "--enable",
        action="append",
        default=[],
        metavar="FEATURE",
        help="Enable a feature section. May be passed multiple times.",
    )

    parser.add_argument(
        "--disable",
        action="append",
        default=[],
        metavar="FEATURE",
        help="Disable a feature section. May be passed multiple times.",
    )

    parser.add_argument(
        "--list-features",
        action="store_true",
        help="List available feature sections and exit.",
    )

    parser.add_argument(
        "--no-manifest",
        action="store_true",
        help="Do not write the sidecar patch manifest.",
    )

    parser.add_argument(
        "--manifest",
        type=Path,
        help="Custom path for the sidecar patch manifest.",
    )

    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_arguments(argv)

    if args.list_features:
        print_feature_list()
        return 0

    if args.input is None:
        print("ERROR: input executable is required unless --list-features is used", file=sys.stderr)
        return 1

    try:
        feature_state = resolve_feature_state(args.enable, args.disable)

        input_path = args.input
        output_path = args.output or default_output_path(input_path)

        patch_executable(
            input_path=input_path,
            output_path=output_path,
            feature_state=feature_state,
            write_manifest_file=not args.no_manifest,
            manifest_path=args.manifest,
        )
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
