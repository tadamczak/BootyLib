<p align="center"><img src="Assets/readme-header.png" width="100%" alt="Sons of Mukla"></p>

# BootyLib

Shared library for **Booty addons** on **WoW 1.12**.

- Provides shared windows, controls, artwork, settings and profiles.
- Shared item hovers position the tooltip above and beside the pointer, with room for equipment comparison while holding Shift.
- Shift-click an item to fill a supported item field in focus.
- Resize standard resizable windows from their bottom-right corner.
- Required by BootyRaider and other Booty addons; one copy serves them all.
- ClassicAPI and SuperWoW are optional.
- Runs in the background, with no separate window or minimap button.

## Installation

- Put the `BootyLib` folder in `Interface/AddOns` and enable it in the addon list.
- Install the Booty addons you want to use alongside it.
- Use BootyRaider 2.0.1 or later with BootyLib 1.x. BootyRaider 2.0.0 can use BootyLib 0.2.0.
- BootyGuild 0.1.0-dev.18 requires BootyLib 1.0.1-dev.9 or later; update both folders together.
- BootySuite 1.0.0-dev.31 requires BootyLib 1.0.1-dev.10 or later; update both folders together.
- Restart WoW after updating.

Configure each addon through its **Settings** gear.

BootyRaider, BootySuite, BootyFrame and BootyFocus Settings use a left-hand page menu. Click a page name
to edit its options; use the indicator on the right to expand its children.
Search filters option names and section paths. Clearing it restores the prior
page. Profile remains available in the menu. The main Reset action keeps its
existing addon or Suite scope; section Reset actions affect only their section.

In BootySuite, the shared interface skin is under **Settings → General → Addon UI → General**.

Settings that require an unavailable client feature are greyed out.
