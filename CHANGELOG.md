# Changelog

All notable changes to ratacharm are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed

- When the focused pane leaves the screen and no new Tab stop comes with the same draw, the focus goes back to the pane that had it before, if that pane stayed on the screen, instead of the first pane (ICH-371).

### Fixed

- A Toast dismissed with a click, with escape or by a timer while it had the focus no longer sends the focus to the first pane: when no new Tab stop comes with the same draw, the keys typed next reach the pane that had the focus before, if that pane stayed on the screen (ICH-371).
- Out-of-band escapes registered while a view draws now reach the terminal right after the frame: a Charming `Image` inside an `Embed` shows on Kitty and Ghostty, and a bell, title or notification registered in a draw goes out with every frame that registers it (ICH-372).
