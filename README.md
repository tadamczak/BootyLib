<p align="center"><img src="Assets/readme-header.png" width="100%" alt="Sons of Mukla"></p>

# BootyLib

Shared library for **Booty addons** on **WoW 1.12**.

- Provides shared windows, controls, artwork, settings and profiles.
- Includes the Battlefield and Dark rough backgrounds used by BootyRaider.
- Provides the matching stone background in the Settings and Raid Stats menus.
- Provides opaque scrollbar tracks and shows each measured scrollbar when its content needs scrolling.
- Hover linked item names to see their tooltips. Shared item hovers position the tooltip above and beside the pointer, with room for equipment comparison while holding Shift.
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
Supported addons can also show their full configuration pages inside BootySuite Settings, even while their main menu entry is hidden.

Booty Settings use a left-hand page menu. Click a branch to expand or collapse
its pages, then click a page to edit its options. The page title, Reset and
search share a row. Search filters option names and section paths; full addon configuration pages are found by their page names. Clearing it
restores the prior page. In the combined Settings, Profile comes first and the addon pages follow alphabetically.
In **Profile**, use **Export** to copy a saved profile and **Import** to paste
it as unsaved changes in the current profile. Click **Save** or **Add** to keep
the result. **Reset All Settings** resets the selected Profile context.
A loaded profile enables **Save** and shows an asterisk when it has unsaved edits.
Addons can supply a protected profile to restore their shipped settings.
A section's own **Reset** resets only that section.
Settings pages use a stone wall under the page menu and graphite behind the controls. Both keep their edge shading when resized.

In BootySuite, the shared interface skin is under **Settings → BootySuite → General**.

Settings that require an unavailable client feature are greyed out.
