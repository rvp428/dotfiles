"""Exercise the patched Glow CLI, including compatibility with stock Glow."""

import itertools
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


patched, stock, light, dark = sys.argv[1:]
markdown = "| Name | Description |\n| --- | --- |\n| Alpha | First |\n| Bravo | Second |\n| Charlie | Third |\n"
flags = ("top", "bottom", "left", "right", "header", "column", "row")
ansi = re.compile(r"\x1b\[[0-9;]*m")

with tempfile.TemporaryDirectory() as directory:
    style_path = Path(directory) / "style.json"
    env = os.environ | {"HOME": directory, "XDG_CONFIG_HOME": directory}

    def render(style, executable=patched, source=markdown, width=48):
        style_path.write_text(json.dumps(style))
        result = subprocess.run(
            [executable, "--config", "/dev/null", "--pager=false", "--width", str(width), "--style", str(style_path)],
            input=source, text=True, capture_output=True, env=env, check=True,
        )
        lines = ansi.sub("", result.stdout).splitlines()
        while lines and not lines[0].strip():
            lines.pop(0)
        while lines and not lines[-1].strip():
            lines.pop()
        return "\n".join(lines)

    def table_style(**options):
        return {"document": {"margin": 0}, "table": options}

    # This assertion must fail on stock Glow: only its header rule is rendered.
    output = render(table_style(border_row=True))
    assert output.count("┼") == 3, f"expected header and two row rules:\n{output}"

    # New fields omitted: preserve default and existing custom-separator output.
    for style in (
        table_style(),
        table_style(row_separator="=", column_separator="!", center_separator="+"),
    ):
        assert render(style) == render(style, stock), "omitted flags changed existing rendering"

    # Exercise every combination, including explicit false for each switch.
    for values in itertools.product((False, True), repeat=len(flags)):
        options = dict(zip((f"border_{flag}" for flag in flags), values))
        top, bottom, left, right, header, column, row = values
        output = render(table_style(**options))
        lines = output.splitlines()
        assert len(lines) == 4 + top + bottom + header + 2 * row, (options, output)
        assert ("┌" in output) == (top and left), (options, output)
        assert ("┐" in output) == (top and right), (options, output)
        assert ("└" in output) == (bottom and left), (options, output)
        assert ("┘" in output) == (bottom and right), (options, output)
        assert output.count("┼") == column * (header + 2 * row), (options, output)
        alpha = next(line for line in lines if "Alpha" in line)
        assert alpha.count("│") == left + right + column, (options, output)

    # Each separator can be configured alone, including no center separator.
    for options, glyph in (
        ({"row_separator": "="}, "="),
        ({"column_separator": "!"}, "!"),
        ({"center_separator": "+"}, "+"),
        ({"row_separator": "=", "column_separator": "!"}, "┼"),
    ):
        output = render(table_style(border_row=True, **options))
        assert glyph in output, (options, output)

    # Wrapped cells retain all text; rules occur only between complete rows.
    wrapped = markdown.replace("First", "wrapped " * 12 + "WRAP-END")
    for path in (light, dark):
        style = json.loads(Path(path).read_text())
        assert style["table"] == {
            "border_row": True, "row_separator": "─",
            "column_separator": "│", "center_separator": "┼",
        }
        output = render(style, source=wrapped)
        lines = output.splitlines()
        rules = [index for index, line in enumerate(lines) if "┼" in line]
        assert len(rules) == 3, output
        end = next(index for index, line in enumerate(lines) if "WRAP-END" in line)
        bravo = next(index for index, line in enumerate(lines) if "Bravo" in line)
        charlie = next(index for index, line in enumerate(lines) if "Charlie" in line)
        assert rules[0] < end < rules[1] < bravo < rules[2] < charlie, output
        columns = {line.index("│") for line in lines if "│" in line}
        assert len(columns) == 1 and all(line.index("┼") in columns for line in (lines[i] for i in rules)), output
        print(f"Wrapped table ({Path(path).name}):\n{output}\n")

print("Glow table borders: default compatibility, 128 combinations, custom separators, and both themes passed")
