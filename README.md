# yabloko-bar

Omarchy shell bar plugin for [Yabloko](https://github.com/Michael-Steshenko/yabloko) (Apple Music desktop wrapper).

- **Companion mode (when `omarchy.media` is enabled):** adds inline **★ Favorite** and **👎 Suggest less** buttons right beside `omarchy.media` while Yabloko is the active player, and hides itself when another player is active.
- **Standalone mode (when `omarchy.media` is disabled):** shows play/pause, scrolling `Title · Artist`, **★ Favorite**, and **👎 Suggest less**.
- **Popup card (right-click, or left-click title in standalone mode):** album artwork, click-to-show Yabloko, rating buttons, and transport controls (⏮ ⏯ ⏭).

## Install

Requires [Yabloko](https://github.com/Michael-Steshenko/yabloko) running locally on its default control server (`127.0.0.1:8787`).

```bash
omarchy plugin add https://github.com/Michael-Steshenko/yabloko-bar.git
omarchy plugin enable michael-steshenko.yabloko-bar --after omarchy.media
```
