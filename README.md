<div align="center">

<img src="windows-linux/assets/icon.png" width="110" alt="OCR Screenshot icon">

# OCR Screenshot

**Take a screenshot. Get the text with one click.**

[Windows](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Windows.exe) · [Mac](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Mac.zip) · [Linux (.deb)](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Linux.deb) · [Linux (AppImage)](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Linux.AppImage)

<img src="docs/message.png" width="300" alt="A message that says Picture copied, shows the text found in it, and has a Use Text button">

</div>

## How it works

1. Take a screenshot to the clipboard.
2. Paste the picture as usual, or click **Use Text** and paste the text.

| | Screenshot keys |
| --- | --- |
| **Windows** | Windows + Shift + S |
| **Mac** | Control + Shift + Command + 4 |
| **Linux** | Your desktop's screenshot key |

It reads English, works offline, and never records your screen. Your text goes online only if you choose **Translate** in the menu.

## Install

Download only the one for your computer.

### Windows

Open the [installer](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Windows.exe). If Windows shows a warning, click **More info → Run anyway**.

### Mac

1. Open the [zip](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Mac.zip) and move the app to **Applications**.
2. Open the app. macOS will block it the first time.
3. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

Needs macOS 14 or later.

### Linux

Ubuntu and Debian, with the [.deb](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Linux.deb):

```bash
sudo apt install ./OCR-Screenshot-Linux.deb
```

Other systems, with the [AppImage](https://github.com/aliomidi3002/OCR_Screenshot/releases/latest/download/OCR-Screenshot-Linux.AppImage):

```bash
chmod +x OCR-Screenshot-Linux.AppImage
./OCR-Screenshot-Linux.AppImage
```

<details>
<summary>Hyprland and other Wayland desktops</summary>

<br>

The app needs XWayland. To take a screenshot to the clipboard in Hyprland, install `grim`, `slurp` and `wl-clipboard`, then add this to your config:

```text
bind = SUPER, C, exec, grim -g "$(slurp)" - | wl-copy --type image/png
```

</details>

Prefer the terminal, or need another language? Use the [Linux commands](docs/linux-commands.md).

## Build it yourself

<details>
<summary>Mac (needs Xcode)</summary>

```bash
cd mac
swift test
scripts/build.sh --install
```

</details>

<details>
<summary>Windows and Linux (needs Node.js 22 or later)</summary>

```bash
cd windows-linux
npm ci
npm test
npm start
npm run build
```

</details>

## License

[MIT](LICENSE)
