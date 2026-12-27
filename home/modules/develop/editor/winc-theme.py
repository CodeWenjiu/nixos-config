import json
import re
import sys
from pathlib import Path
from tempfile import TemporaryDirectory


def convert(s):
    player = s["players"][0]
    syntax = {key: token["color"] for key, token in s["syntax"].items()}
    ansi = {}
    for color in ("black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"):
        ansi[color] = s[f"terminal.ansi.{color}"]
        ansi["bright" + color.title()] = s[f"terminal.ansi.bright_{color}"]

    colors = {
        "frame": s["status_bar.background"],
        "card": s["editor.background"],
        "popup": s["elevated_surface.background"],
        "text": s["text"],
        "textMuted": s["text.muted"],
        "textDim": s["text.placeholder"],
        "accent": s["text.accent"],
        # Winc uses white labels on solid accent buttons.
        "accentFill": s["info.background"][:7],
        "selection": player["selection"],
        "error": s["error"],
        "warning": s["warning"],
        "gutter": {"normal": s["editor.line_number"], "current": s["editor.active_line_number"]},
        "editor": {
            "caret": player["cursor"],
            "currentLine": s["editor.active_line.background"],
            "selectionInactive": s["ghost_element.selected"],
            "occurrence": s["editor.document_highlight.read_background"],
            "matchBrace": s["editor.document_highlight.write_background"],
            "indentGuide": s["editor.indent_guide"],
            "indentGuideActive": s["editor.indent_guide_active"],
        },
        "find": {
            "match": s["search.match_background"],
            "current": s["search.match_background"][:7],
            "ruler": s["created"],
        },
        "git": {
            "modified": s["modified"], "added": s["created"],
            "deleted": s["deleted"], "conflict": s["conflict"],
        },
        "diff": {"deleted": s["deleted"]},
        "syntax": {
            **{key: syntax[key] for key in (
                "keyword", "type", "string", "number", "comment", "function", "property",
                "variable", "constant", "operator", "tag",
            )},
            "text": s["editor.foreground"],
            "decorator": syntax["punctuation.special"],
            "interpolation": syntax["string.special"],
            "parameter": syntax["variable"],
            "namespace": syntax["type"],
            "builtin": syntax["variable.special"],
            "attribute": syntax["property"],
            "escape": syntax["string.escape"],
            "macro": syntax["function"],
        },
        "terminal": {
            "background": s["terminal.background"],
            "foreground": s["terminal.foreground"],
            "cursor": player["cursor"],
            "selection": player["selection"],
        },
        "ansi": ansi,
    }
    for group in colors.values():
        for value in group.values() if isinstance(group, dict) else (group,):
            if not re.fullmatch(r"#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?", value):
                raise ValueError(f"Invalid Noctalia color: {value!r}")
    return {"name": "Noctalia Dark", "dark": True, "colors": colors}


def main(source, target):
    themes = json.loads(source.read_text(encoding="utf-8"))["themes"]
    style = next(t["style"] for t in themes if t["name"] == "Noctalia Dark")
    data = json.dumps(convert(style), indent=2) + "\n"
    target.parent.mkdir(parents=True, exist_ok=True)
    # Winc watches the directory; publish only the complete theme.
    with TemporaryDirectory(dir=target.parent) as directory:
        tmp = Path(directory) / target.name
        tmp.write_text(data, encoding="utf-8")
        tmp.replace(target)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
