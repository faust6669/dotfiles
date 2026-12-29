from pathlib import Path
import re

lua = Path.home() / "dotfiles" / "wezterm" / ".config" / "wezterm" / "wezterm.lua"
if not lua.is_file():
    raise SystemExit(f"Missing {lua}")

text = lua.read_text()
if "WSL:cachyos" in text:
    print("WSL:cachyos guard already present")
    raise SystemExit(0)

snippet = (
    "if wezterm.target_triple:find(\"windows\") then\n"
    "  config.default_domain = \"WSL:cachyos\"\n"
    "  config.window_decorations = \"RESIZE\"\n"
    "end\n\n"
)

updated, count = re.subn(r"(?m)^([ \t]*return\s+config\b)", snippet + r"\1", text, count=1)
if count == 0:
    raise SystemExit("Could not find a return config line; no changes made")

lua.write_text(updated)
print(f"Added WSL:cachyos guard to {lua}")
