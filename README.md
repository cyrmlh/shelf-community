# Shelf Community

A private, local library of projects and agent skills for macOS. Built with SwiftUI. The same window works in English and Turkish.

<img src="Resources/Shelf.svg" width="88" alt="Shelf icon">

## Get started

You need macOS 14 or newer and Apple Command Line Tools with Swift 6 or newer. The Codex desktop app is optional for browsing. For the preview, download the source using **Code → Download ZIP**, extract it and open Terminal in the extracted directory. Review the two scripts first. A first build can take several minutes.

```sh
bash scripts/test.sh
bash scripts/build.sh
open ".build/Shelf Community.app"
```

Move the built app to your user Applications folder to keep it. No Node.js, package manager, API keys, account setup or background service are required by Shelf. If you need the compiler, install Apple's tools with `xcode-select --install`. The build is locally signed for development. No notarized public binary is provided. Leave Gatekeeper enabled.

## Connect your own Codex

1. Choose **Add projects** and select a trusted local repository, or its parent. For collections, use a dedicated directory like `~/Developer`. Add projects there from Codex or another Git client. Shelf refreshes every 20 seconds while active and with ⌘R.
2. Choose **Connect skills**, press ⇧⌘G and enter `~/.agents/skills` or the project's own `.agents/skills`. Select the skills folder itself. Repeat for other existing skill collections. The folder must exist first. Avoid selecting any home directory.
3. Select **Open in Codex** and verify the full folder path. Shelf asks macOS to open the folder in the verified Codex desktop app using your existing account. Shelf sends no chat message. Grant trust in Codex only after reviewing the project. If verification fails, open the folder manually from Finder in your own trusted app.
4. For skills with simple names, use **… → Copy skill reference** and paste the reference into Codex. Codex controls which skills it loads. Listing a file in Shelf does not install it or establish that Codex has enabled it.

Search names, descriptions and personal notes with ⌘F. Pin items, switch layouts or reveal folders in Finder. **Sources** disconnects a folder and clears its local notes and pins. Documents are left in place. Folder permissions may need to be selected again following a local rebuild.

## Scope

Shelf recognizes Git folders and common project manifests at the selected root and up to two levels below. Skill discovery looks up to five levels down for SKILL.md with simple name and description fields. Scanning stops at a recognized item. Select nested projects separately. Sources are limited to 16 folders, 12,000 directory entries and 500 matches per root. Metadata reads are capped at 256 KiB per file. Icons are selected locally by keyword. A local entry means files were found, not that an app is installed or running.

This preview is a read-only catalog and folder handoff. It does not clone projects, install skills, run repository commands, start containers, read chats or edit Codex settings. No HTTP listener, analytics or automatic updater. Notes and pins are private to this app on this Mac. See [security and limits](SECURITY.md).

## Türkçe

macOS 14 ve üzeri, Swift 6 içeren Apple komut satırı araçları gerekir. Kaynak ZIP dosyasını açıp yukarıdaki komutları proje klasöründe çalıştır. **Proje ekle** ile yerel repo klasörünü seç. **Becerileri bağla** penceresinde ⇧⌘G ile `~/.agents/skills` klasörünü aç. **Codex’te aç** seçeneği onayından sonra klasörü kendi Codex uygulamana iletir. Shelf oturum bilgilerini veya API anahtarını istemez. Notlar ve sabitlemeler yereldir. Bir klasörün bağlantısını kaldırınca ilgili notlar ve sabitlemeler silinir, klasörün içeriği değişmez.

## Distribution

Run `bash scripts/build.sh universal` for an Intel and Apple Silicon development build. For external binary distribution, use your own unique bundle ID, Developer ID Application signing identity via SIGN_IDENTITY, and [Apple notarization](https://developer.apple.com/developer-id/). Review the signed bundle and its entitlements before distribution. Never commit signing material. See the [Codex skills documentation](https://developers.openai.com/codex/skills/) for supported locations.

Independent community project. Not affiliated with or endorsed by OpenAI or Apple.
