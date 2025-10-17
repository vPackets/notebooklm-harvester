# 🎧 notebooklm-yt-scribe

**notebooklm-yt-scribe** is a lightweight Bash utility that converts YouTube videos or playlists into:
- High-quality **MP3 audio files**
- Clean **text transcripts (.txt)**

It is designed to make long-form YouTube content (lectures, podcasts, interviews, etc.) easily ingestible by **[NotebookLM](https://notebooklm.google.com)**, Google’s AI-powered research and summarization tool.

---

## ✨ Features

✅ Download from single videos or full playlists  
✅ Extract **best available audio** (MP3 format, highest quality)  
✅ Generate clean **text transcripts** (timestamps removed)  
✅ Fallback to **auto-generated captions** if no manual subs exist  
✅ Automatically organizes files by playlist or video  
✅ Option to keep or delete original `.srt` subtitle files  
✅ Compatible with **NotebookLM**, **Obsidian**, **Notion**, and **LLM pipelines**

---

## 📁 Example Output

```
~/Downloads/
├── Lex Fridman Podcast/
│   ├── 001 - Elon Musk on AI and SpaceX.mp3
│   ├── 001 - Elon Musk on AI and SpaceX.en.txt
│   ├── 002 - Sam Altman on AGI.mp3
│   └── 002 - Sam Altman on AGI.en.txt
└── Kurzgesagt - The Universe is Hostile to Life/
    ├── The Universe is Hostile to Life.mp3
    └── The Universe is Hostile to Life.en.txt
```

Each `.txt` transcript is cleaned of timestamps and ready for copy-paste or upload into **NotebookLM** for summarization and analysis.

---

## ⚙️ Requirements

- **yt-dlp** (>=2024.03)
- **ffmpeg**
- Bash shell (tested on Ubuntu, Debian, macOS)
- Internet connection 🙂

### Install dependencies
```bash
sudo apt update
sudo apt install -y yt-dlp ffmpeg
```

macOS (Homebrew):
```bash
brew install yt-dlp ffmpeg
```

---

## 🚀 Usage

### 1️⃣ Prepare a list of YouTube links

Create a `urls.txt` file containing one video or playlist per line:
```
# Example file: urls.txt
https://www.youtube.com/watch?v=Z_lAx2Thkqg
https://www.youtube.com/playlist?list=PLWb98o4V5z8A4RHYX5eG6b2JhtvUu_dWX
```

Lines starting with `#` are ignored.

---

### 2️⃣ Run the script

```bash
chmod +x yt-mp3-with-txt-subs.sh
./yt-mp3-with-txt-subs.sh urls.txt ~/Downloads "en.*"
```

#### Optional flags:
- `--keep-srt` → keeps `.srt` files alongside `.txt`
- `[SUB_LANGS]` → choose languages (default `en.*`, use `all` for all)

Example:
```bash
./yt-mp3-with-txt-subs.sh urls.txt ~/yt-data all --keep-srt
```

---

## 🧩 How It Works

1. **yt-dlp** detects each URL (playlist or video)
2. Downloads **best audio stream**, converts to MP3 (`ffmpeg`)
3. Fetches **manual subtitles**; if none, uses **auto captions**
4. Converts `.srt` → `.txt` by stripping timestamps and numbering
5. Organizes outputs by playlist/video title

---

## 🧠 Using with NotebookLM

After downloading:
1. Go to [NotebookLM](https://notebooklm.google.com)
2. Create a new notebook  
3. Upload the `.txt` transcript files (and optionally MP3s)
4. NotebookLM will automatically summarize and generate insights  
   → Great for lectures, podcasts, interviews, and technical talks!

---

## 🛠 Advanced Options

You can modify the script to:
- Embed thumbnails or metadata (`--embed-thumbnail`)
- Restrict filenames to ASCII (`--restrict-filenames`)
- Use browser cookies for private videos:
  ```bash
  --cookies-from-browser chrome
  ```
- Run downloads in parallel using `xargs -P` or GNU Parallel

---

## 🧾 Example `urls.txt`
```
# AI Podcasts
https://www.youtube.com/playlist?list=PLrAXtmErZgOdP9LQK2x5m5mD_XC9h-0Vl

# Educational Videos
https://www.youtube.com/watch?v=3MplvKTuwio
https://www.youtube.com/watch?v=Z_lAx2Thkqg
```

---

## 📚 License

MIT License © 2025  
Created by Nicolas Michel  

You’re free to use, modify, and share this script for personal or research use.  
If you use it in a public NotebookLM project, a mention or star ⭐ would be appreciated!

---

## 🧩 Related Tools

- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — main backend downloader  
- [ffmpeg](https://ffmpeg.org/) — used for audio extraction  
- [NotebookLM](https://notebooklm.google.com) — AI note generator from Google  
- [Obsidian](https://obsidian.md) / [Notion](https://notion.so) — alternative use for notes & transcripts  

---

## 🧠 Future Ideas

- [ ] Parallel downloads with progress bar  
- [ ] Automatic NotebookLM upload (when API available)  
- [ ] Integration with Google Drive or Synology NAS  
- [ ] Markdown transcript formatting with timestamps retained
