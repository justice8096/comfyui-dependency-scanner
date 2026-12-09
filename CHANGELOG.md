# Changelog

## Directory standards (0.1.0)

Brought the repository in line with the Anthropic plugin directory rules. The library code is unchanged.

- Added a plugin manifest at `.claude-plugin/plugin.json`, and an icon.
- The skill moved to `skills/comfyui-dependency-scan/SKILL.md`. Its front matter description is one quoted line.
- New directory edition with its own skill text and README. It ships no program, so the skill tells Claude how to do the work itself and labels the result as not machine-checked.
- The copied helper skills in `skills/` are left out of the directory edition.
- Licence metadata now says CC0-1.0, to match the `LICENSE` file. It used to say MIT.
- New: a build and gate for the directory edition, a check on every pull request, and a publish workflow for a `directory` branch.
