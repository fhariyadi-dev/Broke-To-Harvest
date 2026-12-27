#!/usr/bin/env python3
"""
build_rbxlx.py
Membangun file Roblox Studio native (.rbxlx) langsung dari folder src/
sehingga project "Desa Harmoni PKM" dapat langsung dibuka di Roblox Studio
tanpa perlu menginstal Rojo terlebih dahulu.
"""

from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent
SRC_DIR = ROOT / "src"
OUTPUT_FILE = ROOT / "DesaHarmoni_PKM.rbxlx"

_ref_counter = 0


def next_ref() -> str:
    global _ref_counter
    _ref_counter += 1
    return f"RBX{_ref_counter:06d}"


def escape_cdata(source: str) -> str:
    """Pastikan tidak ada urutan ]]> yang memotong blok CDATA XML."""
    return source.replace("]]>", "]]]]><![CDATA[>")


def xml_escape(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def script_item(class_name: str, name: str, source: str, indent: int = 4) -> str:
    pad = " " * indent
    p2 = " " * (indent + 2)
    p4 = " " * (indent + 4)
    disabled_line = ""
    if class_name in ("Script", "LocalScript"):
        disabled_line = f"\n{p4}<bool name=\"Disabled\">false</bool>"
    return (
        f'{pad}<Item class="{class_name}" referent="{next_ref()}">\n'
        f"{p2}<Properties>\n"
        f'{p4}<string name="Name">{xml_escape(name)}</string>{disabled_line}\n'
        f'{p4}<ProtectedString name="Source"><![CDATA[{escape_cdata(source)}]]></ProtectedString>\n'
        f"{p2}</Properties>\n"
        f"{pad}</Item>"
    )


def load_luau_folder(folder: Path, indent: int) -> list[str]:
    items: list[str] = []
    for file_path in sorted(folder.glob("*.luau")):
        stem = file_path.name
        if stem.endswith(".server.luau"):
            cls = "Script"
            name = stem[: -len(".server.luau")]
        elif stem.endswith(".client.luau"):
            cls = "LocalScript"
            name = stem[: -len(".client.luau")]
        else:
            cls = "ModuleScript"
            name = stem[: -len(".luau")]
        source = file_path.read_text(encoding="utf-8")
        items.append(script_item(cls, name, source, indent=indent))
    return items


def check_luau_syntax_basic(file_path: Path) -> list[str]:
    """Pengecekan statis Luau: keseimbangan tanda kurung dan blok kontrol (termasuk elseif & inline if)."""
    errors: list[str] = []
    text = file_path.read_text(encoding="utf-8")

    # Hapus string literal & komentar baris
    cleaned_lines: list[str] = []
    for line in text.splitlines():
        line_no_str = re.sub(r'"(?:\\.|[^"\\])*"', '""', line)
        line_no_str = re.sub(r"'(?:\\.|[^'\\])*'", "''", line_no_str)
        comment_idx = line_no_str.find("--")
        if comment_idx != -1:
            line_no_str = line_no_str[:comment_idx]
        cleaned_lines.append(line_no_str)
    cleaned = "\n".join(cleaned_lines)

    # Cek keseimbangan (), {}, []
    for opener, closer in [("(", ")"), ("{", "}"), ("[", "]")]:
        c_open = cleaned.count(opener)
        c_close = cleaned.count(closer)
        if c_open != c_close:
            errors.append(
                f"{file_path.relative_to(ROOT)}: jumlah '{opener}' ({c_open}) != '{closer}' ({c_close})"
            )

    # Cek keseimbangan blok kontrol per baris:
    # - statement `if` berada di awal baris (bukan ekspresi inline `x = if a then b else c`)
    # - `function`, `do` (baik for/while/standalone) menambah depth
    # - `end` mengurangi depth
    depth = 0
    for line_num, raw_line in enumerate(cleaned_lines, start=1):
        stripped = raw_line.strip()
        if not stripped:
            continue
        is_inline_if_expr = re.match(r"^if\b.*\bthen\b.*\belse\b", stripped) is not None
        starts_with_if = (re.match(r"^if\b", stripped) is not None) and (not is_inline_if_expr)
        words = re.findall(r"\b[A-Za-z_][A-Za-z0-9_]*\b", stripped)
        for idx, tok in enumerate(words):
            if tok == "function":
                depth += 1
            elif tok == "do":
                depth += 1
            elif tok == "if" and idx == 0 and starts_with_if:
                depth += 1
            elif tok == "end":
                depth -= 1
                if depth < 0:
                    errors.append(
                        f"{file_path.relative_to(ROOT)}:{line_num}: kelebihan 'end' (depth negatif)"
                    )
                    return errors

    if depth != 0:
        errors.append(
            f"{file_path.relative_to(ROOT)}: ketidakseimbangan blok end (sisa depth={depth})"
        )

    return errors


def extract_existing_custom_assets(rbxlx_path: Path) -> tuple[str, str]:
    """Pertahankan model 3D custom yang sudah disimpan user di ServerStorage/CustomAssets maupun Workspace + SharedStrings."""
    if not rbxlx_path.exists():
        return "", ""
    kept: list[str] = []
    protected_ws = {"Terrain", "Camera", "DesaHarmoniMap", "Vehicles", "VillageWalkers", "Baseplate"}
    try:
        tree = ET.parse(rbxlx_path)
        root = tree.getroot()
        for item in root.findall("Item"):
            cls = item.attrib.get("class")
            if cls == "ServerStorage":
                for folder in item.findall("Item"):
                    if folder.attrib.get("class") == "Folder":
                        fname = ""
                        props = folder.find("Properties")
                        if props is not None:
                            for s in props.findall("string"):
                                if s.attrib.get("name") == "Name":
                                    fname = s.text or ""
                        if fname == "CustomAssets":
                            for child in folder.findall("Item"):
                                cname = ""
                                cprops = child.find("Properties")
                                if cprops is not None:
                                    for s in cprops.findall("string"):
                                        if s.attrib.get("name") == "Name":
                                            cname = s.text or ""
                                if cname != "BACA_SAYA":
                                    kept.append(ET.tostring(child, encoding="unicode"))
            elif cls == "Workspace":
                for child in item.findall("Item"):
                    ccls = child.attrib.get("class")
                    if ccls not in ("Model", "MeshPart", "Part", "Folder"):
                        continue
                    cname = ""
                    cprops = child.find("Properties")
                    if cprops is not None:
                        for s in cprops.findall("string"):
                            if s.attrib.get("name") == "Name":
                                cname = s.text or ""
                    if cname and cname not in protected_ws:
                        kept.append(ET.tostring(child, encoding="unicode"))
        shared_xml = ""
        ss = root.find("SharedStrings")
        if ss is not None and len(list(ss)) > 0:
            shared_xml = "\n  " + ET.tostring(ss, encoding="unicode")
        if kept:
            print(f"Mempertahankan {len(kept)} aset 3D custom di ServerStorage/CustomAssets!")
            return "\n" + "\n".join(kept), shared_xml
        return "", shared_xml
    except Exception as exc:
        print(f"Catatan: tidak membaca CustomAssets lama ({exc})", file=sys.stderr)
    return "", ""


def build() -> int:
    luau_files = sorted(SRC_DIR.rglob("*.luau"))
    if not luau_files:
        print("Error: Tidak ada file .luau ditemukan di src/", file=sys.stderr)
        return 1

    all_errors: list[str] = []
    for f in luau_files:
        all_errors.extend(check_luau_syntax_basic(f))

    if all_errors:
        print("Ditemukan peringatan/error sintaks Luau:", file=sys.stderr)
        for err in all_errors:
            print("  -", err, file=sys.stderr)
        return 1

    preserved_custom_assets_xml, preserved_shared_strings_xml = extract_existing_custom_assets(OUTPUT_FILE)
    configs_xml = "\n".join(load_luau_folder(SRC_DIR / "shared" / "Configs", indent=6))
    services_xml = "\n".join(load_luau_folder(SRC_DIR / "server" / "Services", indent=6))
    main_server_src = (SRC_DIR / "server" / "MainServer.server.luau").read_text(encoding="utf-8")
    main_server_xml = script_item("Script", "MainServer", main_server_src, indent=4)

    controllers_xml = "\n".join(load_luau_folder(SRC_DIR / "client" / "Controllers", indent=8))
    main_client_src = (SRC_DIR / "client" / "MainClient.client.luau").read_text(encoding="utf-8")
    main_client_xml = script_item("LocalScript", "MainClient", main_client_src, indent=6)
    first_dir = SRC_DIR / "first"
    replicated_first_xml = "\n".join(load_luau_folder(first_dir, indent=4)) if first_dir.exists() else ""

    rbxlx = f'''<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="{next_ref()}">
    <Properties>
      <string name="Name">Workspace</string>
      <bool name="StreamingEnabled">false</bool>
    </Properties>
    <Item class="Terrain" referent="{next_ref()}">
      <Properties>
        <string name="Name">Terrain</string>
        <bool name="Decoration">true</bool>
        <float name="GrassLength">0.3</float>
      </Properties>
    </Item>
  </Item>
  <Item class="Players" referent="{next_ref()}">
    <Properties>
      <string name="Name">Players</string>
      <int name="MaxPlayersInternal">1</int>
      <int name="PreferredPlayersInternal">1</int>
    </Properties>
  </Item>
  <Item class="Lighting" referent="{next_ref()}">
    <Properties>
      <string name="Name">Lighting</string>
      <token name="Technology">2</token>
      <bool name="GlobalShadows">true</bool>
      <float name="ClockTime">8.5</float>
      <float name="Brightness">2.45</float>
    </Properties>
  </Item>
  <Item class="ServerStorage" referent="{next_ref()}">
    <Properties>
      <string name="Name">ServerStorage</string>
    </Properties>
    <Item class="Folder" referent="{next_ref()}">
      <Properties>
        <string name="Name">CustomAssets</string>
      </Properties>
      <Item class="StringValue" referent="{next_ref()}">
        <Properties>
          <string name="Name">BACA_SAYA</string>
          <string name="Value">Taruh Model 3D (Blender / Roblox Toolbox) di folder ini dengan nama: Pohon, PohonCemara, TANIRO, Tanaman_Tomat, Tanaman_Cabai, Tanaman_Jagung, Tanaman_Kubis, Tanaman_Padi, Tanaman_Stroberi, Hama, atau RumahWarga.</string>
        </Properties>
      </Item>{preserved_custom_assets_xml}
    </Item>
  </Item>
  <Item class="ReplicatedFirst" referent="{next_ref()}">
    <Properties>
      <string name="Name">ReplicatedFirst</string>
    </Properties>
{replicated_first_xml}
  </Item>
  <Item class="ReplicatedStorage" referent="{next_ref()}">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder" referent="{next_ref()}">
      <Properties>
        <string name="Name">Configs</string>
      </Properties>
{configs_xml}
    </Item>
  </Item>
  <Item class="ServerScriptService" referent="{next_ref()}">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
    <Item class="Folder" referent="{next_ref()}">
      <Properties>
        <string name="Name">Services</string>
      </Properties>
{services_xml}
    </Item>
{main_server_xml}
  </Item>
  <Item class="StarterGui" referent="{next_ref()}">
    <Properties>
      <string name="Name">StarterGui</string>
    </Properties>
  </Item>
  <Item class="StarterPlayer" referent="{next_ref()}">
    <Properties>
      <string name="Name">StarterPlayer</string>
      <bool name="EnableMouseLockOption">false</bool>
    </Properties>
    <Item class="StarterPlayerScripts" referent="{next_ref()}">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
      <Item class="Folder" referent="{next_ref()}">
        <Properties>
          <string name="Name">Controllers</string>
        </Properties>
{controllers_xml}
      </Item>
{main_client_xml}
    </Item>
  </Item>
  <Item class="SoundService" referent="{next_ref()}">
    <Properties>
      <string name="Name">SoundService</string>
    </Properties>
  </Item>{preserved_shared_strings_xml}
</roblox>
'''

    # Validasi XML sebelum ditulis
    try:
        ET.fromstring(rbxlx)
    except ET.ParseError as exc:
        print(f"Error: XML .rbxlx tidak valid: {exc}", file=sys.stderr)
        return 1

    OUTPUT_FILE.write_text(rbxlx, encoding="utf-8")
    print(f"Berhasil membangun {OUTPUT_FILE.name} ({len(luau_files)} file Luau, XML tervalidasi)!")
    return 0


if __name__ == "__main__":
    raise SystemExit(build())
