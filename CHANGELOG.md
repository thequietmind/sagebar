# Changelog

## 1.2.1

- SageBar no longer keeps a processor core busy by redrawing its menu bar item nonstop, which could happen with more than one display.

## 1.2.0

- Antigravity is a fourth provider, with its 5-hour and weekly limits for Gemini and for Claude and GPT models. It's off by default. Install its CLI, `agy`, sign in there, then turn Antigravity on in Settings.
- SageBar checks for updates once a day and shows an **Update available** row in the dropdown when it finds one. Nothing downloads or installs until you choose to, and you can turn the checks off in Settings. Earlier versions can't update themselves, so install this one manually.
- **Show in menu bar** in Settings picks which providers take menu bar space. The rest stay in the dropdown and keep refreshing.
- The dropdown is more compact, with each limit's name, reset time, and percentage on one line above its meter. When it doesn't fit your screen, the providers scroll while the header and footer stay in place.
- A limit you haven't used yet says so instead of saying its reset time is unavailable.
- Clicking outside the dropdown closes it, even if you haven't clicked inside it first.

## 1.1.0

- Usage-billed Claude accounts, such as usage-based Enterprise seats, show their monthly spend instead of an error about an unfamiliar response.

## 1.0.1

- SageBar has a new wizard app icon, and the dropdown's header shows a wand.

## 1.0.0

- The first release shows Claude, Codex, and Grok usage in the menu bar, as percentages or fill bars, with every limit and its reset time in a dropdown that can pop out into its own window.
