# DF_Plugin

`DF_Plugin` is a companion addon for `DandersFrames` focused on extending the native `Pinned Frames` feature without modifying the original addon.

The goal is simple: keep custom pinned-frame behavior inside the plugin so the workflow stays resilient to upstream `DandersFrames` updates.

## Features

### 1. Pinned Layout Source Override

For each pinned set, the plugin can choose which layout profile to use:

- `Match Current Mode`
- `Use Party Layout`
- `Use Raid Layout`

This lets pinned frames use a different frame style than the main group frames.

### 2. Pinned Auto-Populate Extensions

The plugin extends the native pinned auto-populate workflow with:

- `Auto-add Self`
- post-populate role sorting

Supported sort presets include role-first orders such as:

- `Tank > Healer > DPS`
- `Healer > DPS > Tank`
- `Self > Tank > Healer > DPS`

### 3. Hide Pinned Units From Main Frames

For each pinned set, the plugin can hide units from the normal party or raid section when they are already displayed in that pinned set.

This is useful for setups like:

- tanks pinned separately
- healers pinned separately
- important targets isolated in a dedicated pinned block

The pinned copy stays visible, while the duplicate in the main frame area is removed.

## Where To Find The Options

Inside `DandersFrames` settings:

- open the native `Pinned Frames` page
- look for the plugin section named `Pinned Extensions`

The plugin adds these blocks:

- `Plugin Layout`
- `Plugin Auto-Populate`
- `Plugin Visibility`

## Design Principle

This plugin does not patch `DandersFrames` files directly.

All settings are stored in the plugin saved variables and all behavior is injected from the companion addon, which makes the setup safer across official addon updates.

## Requirements

- `DandersFrames`
- WoW Retail

## Installation

Place the addon folder in:

```text
World of Warcraft/_retail_/Interface/AddOns/DF_plugin
```

Make sure `DandersFrames` is installed and enabled as well.
