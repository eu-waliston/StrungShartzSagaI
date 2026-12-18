#!/usr/bin/env python3
"""Importa os assets de viewmodel enviados para o layout esperado pelo Godot.

Uso:
  python3 tools/import_viewmodel_assets.py \
    --arms-zip "/caminho/psx-first-person-arms-free-game-assets.zip" \
    --guns-zip "/caminho/Ultimate Gun Pack by Quaternius.zip"
"""

from __future__ import annotations

import argparse
import shutil
import zipfile
from pathlib import Path


WEAPON_FILES = {
    "SniperRifle_1.fbx": "FBX/SniperRifle_1.fbx",
    "AssaultRifle2_1.fbx": "FBX/AssaultRifle2_1.fbx",
    "AssaultRifle_1.fbx": "FBX/AssaultRifle_1.fbx",
    "Pistol_1.fbx": "FBX/Pistol_1.fbx",
    "Shotgun_1.fbx": "FBX/Shotgun_1.fbx",
    "SniperRifle_2.fbx": "FBX/SniperRifle_2.fbx",
    "SubmachineGun_1.fbx": "FBX/SubmachineGun_1.fbx",
    "AssaultRifle2_4.fbx": "FBX/AssaultRifle2_4.fbx",
    "Revolver_1.fbx": "FBX/Revolver_1.fbx",
}


def copy_member(archive: zipfile.ZipFile, member: str, destination: Path) -> None:
    try:
        source = archive.open(member)
    except KeyError as exc:
        raise RuntimeError(f"Arquivo não encontrado no ZIP: {member}") from exc

    destination.parent.mkdir(parents=True, exist_ok=True)
    with source, destination.open("wb") as target:
        shutil.copyfileobj(source, target)


def main() -> int:
    parser = argparse.ArgumentParser(description="Importa rig PSX e armas Quaternius para o projeto.")
    parser.add_argument("--arms-zip", required=True, type=Path, help="ZIP do PSX First Person Arms.")
    parser.add_argument("--guns-zip", required=True, type=Path, help="ZIP do Ultimate Gun Pack by Quaternius.")
    parser.add_argument(
        "--project-root",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="Raiz do projeto Godot (padrão: raiz deste repositório).",
    )
    args = parser.parse_args()

    for archive_path in (args.arms_zip, args.guns_zip):
        if not archive_path.is_file():
            parser.error(f"ZIP não encontrado: {archive_path}")

    project_root = args.project_root.resolve()
    arms_destination = project_root / "assets" / "first_person" / "arms_rig.glb"
    guns_destination = project_root / "assets" / "weapons" / "quaternius"

    with zipfile.ZipFile(args.arms_zip) as arms_archive:
        copy_member(arms_archive, "arms_rig.glb", arms_destination)

    with zipfile.ZipFile(args.guns_zip) as guns_archive:
        for filename, member in WEAPON_FILES.items():
            copy_member(guns_archive, member, guns_destination / filename)
        copy_member(guns_archive, "License.txt", guns_destination / "License.txt")

    credits = """# Viewmodel asset credits

- **PSX First Person Arms** by Drillimpact. The supplied pack identifies this asset as CC0.
  Source: https://drillimpact.itch.io/psx-first-person-arms-free
- **Ultimate Gun Pack** by Quaternius. The supplied License.txt states CC0 1.0 Universal.
  Source: https://quaternius.com/

The GLB rig is imported with its embedded textures and animation clips. Weapon FBX files
are imported by the Godot editor when the project is opened.
"""
    credits_path = project_root / "assets" / "first_person" / "ASSET_CREDITS.md"
    credits_path.parent.mkdir(parents=True, exist_ok=True)
    credits_path.write_text(credits, encoding="utf-8")

    print("Assets importados:")
    print(f"  Rig de braços: {arms_destination.relative_to(project_root)}")
    for filename in WEAPON_FILES:
        print(f"  Arma: assets/weapons/quaternius/{filename}")
    print("\nAbra o projeto no Godot 4.3+ e aguarde a importação dos modelos.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
