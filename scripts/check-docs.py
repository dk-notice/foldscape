#!/usr/bin/env python3
"""Mechanical checks on the docs: things a script can settle exactly, so readers needn't.

    scripts/check-docs.py

1. Every relative Markdown link points at a file that exists, and its #section at a heading there
   (GitHub's rule for heading anchors). Checked in every .md file of the repository.
2. Every file named in backticks (`Mixer.swift`, `Foldscape/Shaders/SharedTypes.h`,
   `scripts/test.sh`) exists. Checked in the current docs only: the README, docs/*.md and
   docs/features/. The plan and the ideas
   list name files not written yet; references.md names files of other projects. A path may leave
   out the leading Foldscape/ (`Model/Blend.swift`). Placeholders (`Model/X.swift`) are skipped.
3. Every test suite and test named in backticks (`SceneFileTests`,
   `SceneFileTests/roundTripKeepsEveryValue` or `SceneFileTests.roundTripKeepsEveryValue`) exists in FoldscapeTests/. Same docs as 2.
4. docs/ideas.md holds only ideas not yet built: no "**Planned: step N**" that names a step in
   docs/plan.md's table of finished steps, and no "**Done: step" or "**Built" marker (a built idea
   is deleted; its feature page says what was built).
5. The number of tests docs/testing.md gives ("394 tests", above its "Kinds of test" heading) is
   the number of @Test in FoldscapeTests/. Dated counts further down (a past validation run) are
   left alone.

Prints each problem as file:line and exits 1 if there were any. It cannot tell whether a sentence
is true: that is the fact-check agent's job (docs/howto.md, "Docs for a step").
"""
import re
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
tracked = subprocess.run(["git", "ls-files"], cwd=root, capture_output=True, text=True, check=True)
files = [root / line for line in tracked.stdout.splitlines()]
markdown = [f for f in files if f.suffix == ".md" and f.exists()]
names = {f.name for f in files}
not_current = {"plan.md", "ideas.md", "references.md"}
current = [f for f in markdown
           if f.parent == root / "docs" / "features"
           or (f.parent == root / "docs" and f.name not in not_current)
           or f == root / "README.md"]

problems = []


def report(file, line, text):
    problems.append(f"{file.relative_to(root)}:{line}: {text}")


def anchors(file):
    """The #anchors GitHub makes for a file's headings."""
    found, fenced = set(), False
    for line in file.read_text().splitlines():
        if line.startswith("```"):
            fenced = not fenced
        heading = re.match(r"#+\s+(.*)", line)
        if heading and not fenced:
            text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", heading.group(1)).strip().lower()
            slug = re.sub(r"[^\w\- ]", "", text).replace(" ", "-")
            n = 0
            while (slug if n == 0 else f"{slug}-{n}") in found:
                n += 1
            found.add(slug if n == 0 else f"{slug}-{n}")
    return found


def lines_outside_code_blocks(file):
    fenced = False
    for number, line in enumerate(file.read_text().splitlines(), 1):
        if line.startswith("```"):
            fenced = not fenced
        elif not fenced:
            yield number, line


# 1. Links.
for file in markdown:
    for number, line in lines_outside_code_blocks(file):
        for target in re.findall(r"\]\(([^)\s]+)\)", line):
            if re.match(r"<?[a-z]+:", target):   # http:, https:, mailto:, also as <https:…>
                continue
            path, _, anchor = target.partition("#")
            linked = (file.parent / path).resolve() if path else file
            if not linked.exists():
                report(file, number, f"link to a missing file: {target}")
            elif anchor and linked.suffix == ".md" and anchor not in anchors(linked):
                report(file, number, f"link to a missing section: {target}")

# 2 and 3. Names in backticks.
tests = "\n".join(f.read_text() for f in files
                  if f.suffix == ".swift" and "FoldscapeTests" in f.parts and f.exists())
for file in current:
    for number, line in lines_outside_code_blocks(file):
        for name in re.findall(r"`([^`\s]+)`", line):
            if re.fullmatch(r"[\w+./-]+\.(swift|metal|h|sh|py|md)", name):
                if re.search(r"(^|/|\+)(X|NN-)", name):   # a placeholder in a checklist
                    continue
                if "/" in name:
                    exists = any((base / name).exists() for base in (root, file.parent, root / "Foldscape"))
                else:
                    exists = name in names
                if not exists:
                    report(file, number, f"names a file that doesn't exist: {name}")
                continue
            suite = re.fullmatch(r"(\w+(?:Tests|Sheets))(?:[/.](\w+))?", name)
            if suite and suite.group(1) != "FoldscapeTests":   # the target, not a suite
                if not re.search(rf"\b(struct|class|enum|extension)\s+{suite.group(1)}\b", tests):
                    report(file, number, f"names a test suite that doesn't exist: {suite.group(1)}")
                elif suite.group(2) and not re.search(rf"\b(func|let|var)\s+{suite.group(2)}\b", tests):
                    report(file, number, f"names a test that doesn't exist: {name}")

# 4. Ideas already built.
finished = set()
for line in (root / "docs" / "plan.md").read_text().splitlines():
    row = re.match(r"\| (\d+)(?:([a-z])–([a-z]))? \|", line)   # "| 15 |" or "| 27a–c |"
    if row and row.group(2):
        finished |= {row.group(1) + chr(c) for c in range(ord(row.group(2)), ord(row.group(3)) + 1)}
    elif row:
        finished.add(row.group(1))
ideas = root / "docs" / "ideas.md"
for number, line in lines_outside_code_blocks(ideas):
    for step in re.findall(r"\*\*Planned: step (\d+[a-z]?)", line):
        if step in finished:
            report(ideas, number, f"planned for step {step}, which is finished: delete the idea if it was built")
    if re.search(r"\*\*(Done: step|Built[ :])", line):
        report(ideas, number, "a built idea: delete it (its feature page says what was built)")

# 5. The number of tests.
count = len(re.findall(r"^(?!\s*//).*@Test\b", tests, flags=re.MULTILINE))
testing = root / "docs" / "testing.md"
for number, line in enumerate(testing.read_text().splitlines(), 1):
    if line.startswith("## Kinds of test"):
        break
    for stated in re.findall(r"\b(\d+) tests\b", line):
        if int(stated) != count:
            report(testing, number, f"says {stated} tests; FoldscapeTests/ has {count} (@Test)")

print("\n".join(problems))
print(f"{len(problems)} problem(s) in {len(markdown)} Markdown files." if problems
      else f"Docs check passed: {len(markdown)} Markdown files.")
sys.exit(1 if problems else 0)
