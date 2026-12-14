# ClassicBank

A lightweight, zero-dependency World of Warcraft: Forever (`Interface: 16001`) addon that replaces the default merged bank window with a Classic-style bank UI where each equipped bank bag opens in its own individual window.

## Features

- **Zero external dependencies**: Pure Blizzard Lua UI APIs (`CreateFrame`, `C_Container`, native `ItemButton`).
- **Classic main bank window**: Displays base bank storage slots, purchasable/equippable bank bag slots, and next slot cost & purchase button.
- **Individual bank bag windows**: Clicking any equipped bank bag—or pressing your **Open All Bags** keybind while at a banker—opens/toggles movable bag windows showing the bag icon, item count, and grid of slots.
- **Native interactions**: Supports right-click deposit/withdraw, left-click pickup/swap, drag-and-drop, stack splitting (`Shift+Click` or `Shift+Right-Click`), chat item linking, tooltips, and `Escape` to close.
- **Persistent state**: Remembers window positions and which bank bags were open per character (`ClassicBankDB`).

## Installation

1. Download or clone this repository and ensure the folder is named `ClassicBank`.
2. Place the `ClassicBank` folder inside your WoW: Forever `Interface/AddOns/` directory.
3. Restart the game client (or enable **ClassicBank** in the AddOns menu).

## Slash Commands

- `/cbank reset` — Reset all saved window positions
