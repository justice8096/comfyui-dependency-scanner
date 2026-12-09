# ComfyUI Dependency Scan

A Claude skill that reads ComfyUI workflow files and lists the custom nodes they need.

It is a set of instructions for Claude. It holds no program. Claude reads your files itself, so the report is marked as not machine-checked.

This is an independent project. It is not affiliated with or endorsed by ComfyUI.

## What it does

- Reads workflows in the editor format and the API format.
- Lists every node type they use.
- Sets aside editor-only and display-only nodes.
- With your ComfyUI folder: sorts the rest into core and custom, and says which custom packages are missing.

It installs nothing and calls no service. You add missing packages yourself with ComfyUI Manager.

## How to use it

Ask Claude, for example: "what custom nodes does workflow.json need? ComfyUI is in D:/ComfyUI".

## Data and privacy

- The skill collects nothing and sends nothing.
- Claude reads the workflow files and the ComfyUI folder you name. It reads folder names and Python file text there.
- Your Claude conversation is covered by Anthropic's privacy policy: https://www.anthropic.com/legal/privacy

## Licence

CC0-1.0. See `LICENSE`.
