# Security and privacy

This preview is intended for one Mac user browsing trusted local development folders. Do not store passwords or tokens in Shelf. No independent audit or Apple notarization is claimed.

## What crosses a boundary

- The operating system supplies user-selected folders. App Sandbox, hardened runtime, read-only selected files and app-scoped bookmarks are enabled by the build script. No network entitlements or login item are part of this build.
- The index is rebuilt in memory. The app reads project markers, package descriptions, README excerpts and skill headers as plain text. It never executes them. Directory traversal skips links and hidden descendants. File reads use directory-relative descriptors and reject nonregular and multiply linked files. The UI may still display inaccurate or misleading metadata.
- User preferences contain paths, bookmarks, notes and pins in the local app container. They are not separately encrypted. Backups or other software with access to this account may be able to read them. Disconnecting removes the saved source and its current pins and notes. Quit to release any temporary open-panel permissions. This is not secure deletion.
- Copying a skill name writes to the system clipboard. Opening in Codex hands the selected folder to a separate application after confirmation. Shelf checks its current bundle identifier and signing team. An official app change may require an update. Once opened, Codex has its own permissions, account, networking and trust rules. Inspect paths and projects, including instructions, hooks and dependencies, before granting trust.
- A changing filesystem can invalidate a scan. Shelf cannot guarantee a folder stays unchanged between a check and another app opening it. A malicious local account, compromised host or untrusted build toolchain is outside this design.

## Reporting

Do not post secrets, local paths, private source or reproduction details in public issues. Use GitHub private vulnerability reporting if enabled. Otherwise open a minimal issue asking the maintainer for a private channel.
