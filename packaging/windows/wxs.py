#!/usr/bin/env python3
"""Génère la description WiX (lue par wixl) du .msi : wxs.py <dossier> <version>."""
import sys
from pathlib import Path
from xml.sax.saxutils import quoteattr

# Ne jamais changer : c'est ce qui permet à un .msi de remplacer le précédent.
UPGRADE_CODE = "6F1A3C2E-9B4D-4E57-A1C8-2D7F5B9E0A43"


def main(app: Path, version: str) -> None:
    components = []
    counter = [0]

    def next_id(prefix):
        counter[0] += 1
        return f"{prefix}{counter[0]}"

    def walk(folder, indent):
        out = []
        for path in sorted(folder.iterdir()):
            pad = " " * indent
            if path.is_dir():
                ident = "BINDIR" if path == app / "bin" else next_id("d")
                out.append(f"{pad}<Directory Id={quoteattr(ident)} Name={quoteattr(path.name)}>")
                out += walk(path, indent + 2)
                out.append(f"{pad}</Directory>")
                continue
            component = next_id("c")
            components.append(component)
            out.append(f'{pad}<Component Id="{component}" Guid="*">')
            out.append(f'{pad}  <File Id="{next_id("f")}" KeyPath="yes" '
                       f"Name={quoteattr(path.name)} Source={quoteattr(str(path))}/>")
            if path.name == "lucky-terminal.cmd":
                out.append(f'{pad}  <Environment Id="PathEntry" Name="PATH" Value="[BINDIR]" '
                           'Part="last" Action="set" System="no" Permanent="no"/>')
            out.append(f"{pad}</Component>")
        return out

    files = "\n".join(walk(app, 12))
    refs = "\n".join(f'      <ComponentRef Id="{c}"/>' for c in components + ["Shortcut"])
    print(f"""<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="*" Name="Lucky Terminal" Version="{version}" Manufacturer="mvnuel9"
           Language="1036" Codepage="1252" UpgradeCode="{UPGRADE_CODE}">
    <Package InstallerVersion="500" Compressed="yes" InstallScope="perUser"/>
    <MajorUpgrade AllowSameVersionUpgrades="yes"
                  DowngradeErrorMessage="Une version plus recente est deja installee."/>
    <Media Id="1" Cabinet="lucky.cab" EmbedCab="yes"/>

    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="LocalAppDataFolder">
        <Directory Id="ProgramsDir" Name="Programs">
          <Directory Id="INSTALLDIR" Name="LuckyTerminal">
{files}
          </Directory>
        </Directory>
      </Directory>
      <Directory Id="ProgramMenuFolder">
        <Component Id="Shortcut" Guid="B3D8E1F4-52A7-4C90-8E6B-1F04A9C7D512">
          <RegistryValue Root="HKCU" Key="Software\\LuckyTerminal" Name="shortcut"
                         Type="integer" Value="1" KeyPath="yes"/>
          <Shortcut Id="Configure" Name="Configurer Lucky Terminal"
                    Target="[System64Folder]cmd.exe"
                    Arguments='/k ""[BINDIR]lucky-terminal.cmd" install"'
                    WorkingDirectory="INSTALLDIR"/>
        </Component>
      </Directory>
    </Directory>

    <Feature Id="Main" Level="1">
{refs}
    </Feature>
  </Product>
</Wix>""")


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve(), sys.argv[2])
