# Metrolist Omarchy builds

Unofficial Linux x64 AppImage builds of [Metrolist](https://github.com/MetrolistGroup/Metrolist) with the upstream Omarchy startup block removed.
Not affiliated with or endorsed by MetrolistGroup.
Licensed under GPL-3.0, same as upstream.

## Download

Take the newest `metrolist-desktop-linux-x64-<version>.AppImage` from [Releases](../../releases/latest):

```sh
chmod +x metrolist-desktop-linux-x64-*.AppImage
./metrolist-desktop-linux-x64-*.AppImage
```

Verify it against the `SHA256SUMS` asset from the same release.

## Why this exists

Metrolist hard-codes a Linux distribution gate: in v14.0.0 it was `isDesktopPlatformSupported()` returning `!isOmarchy()`, and since v14.0.1 it sits in `runDesktopApp()` in `Main.kt` (`if (OsUtil.isLinux && isOmarchy()) exitOnOmarchy()`).
`isOmarchy()` matches `ID=omarchy` in `/etc/os-release`, an `omarchy-version` tool in a standard install path or under `OMARCHY_PATH`.
Upstream documents the rejection in `docs/install/linux.md` and closed the question in [issue #4552](https://github.com/MetrolistGroup/Metrolist/issues/4552).
The reason given there is political, not technical.
This repository keeps the app buildable for Omarchy users without touching any other behaviour.

## Neutrality

This repository is not affiliated with DHH, Omarchy, or MetrolistGroup, and it does not endorse anyone's politics.

I use Omarchy myself. That is not an endorsement of DHH or his politics, and this repository is not a statement for or against MetrolistGroup's decision either.

Open source software should be usable on its technical merits, not gated by the politics of a distribution's creator or a maintainer's boycott. The license already grants everyone the freedom to use, study, modify, and redistribute the code; a hard-coded OS check removes that freedom without a technical reason.

The only goal here is to keep the same Metrolist build available to Omarchy users. No support for, or opposition to, any person or group is implied. If you want the official upstream build and policy, use upstream.

## How it works

`.github/workflows/sync-and-build.yml` runs hourly and on manual dispatch:

1. Resolve the latest stable release in `MetrolistGroup/Metrolist`.
2. Skip if this repository already published that tag.
3. Check out the upstream tag and its submodules.
4. Apply `patches/omarchy.patch`.
5. Repoint update and issue links from upstream to this repository.
6. Build the minimal desktop FFmpeg natives upstream's CI expects with `scripts/build-ffmpeg.sh` (the same pinned ubuntu:22.04 build as upstream's `.github/actions/desktop-ffmpeg` action) and export `METROLIST_FFMPEG_JAR` for Gradle.
7. Build the AppImage with the upstream `scripts/build_appimage.sh` (JDK 25, Gradle 9.9.4, appimagetool 1.9.1).
8. Assert with a JVM reflection check that `isDesktopPlatformSupported` accepts Linux and that `MainKt` no longer references `isOmarchy`.
9. Smoke test the AppImage under Xvfb.
10. Publish a draft release, upload the AppImage, source tarball, and checksums, then publish it as latest.

The patch is deliberately tiny: it disables the platform gate and removes the corresponding docs sentence.
Everything else, including the app identity and package name, stays upstream.

## Scope and limits

- Linux x64 only. Omarchy is x86_64; ARM64 and other platforms are out of scope.
- No Android, iOS, Windows, or macOS builds. Those need signing material and release channels this repository does not have.
- Builds are unsigned and self-built from the upstream tag. Compare the source tarball if you care about provenance.
- Last.fm scrobbling and the Lyprio lyrics provider are disabled unless repository secrets `LASTFM_API_KEY`, `LASTFM_SECRET`, `LYPRIO_BASE_URL`, and `LYPRIO_HMAC_KEY` are set. Last.fm keys are free; Lyprio credentials are not publicly available.
- Linux has no in-app updater. Replace the AppImage manually from Releases.
- Upstream may refactor or change the build. When the patch or build breaks, the workflow fails loudly instead of publishing.

## Repository setup

1. Create a public repository and push this tree to `main`.
2. If GitHub prompts, enable Actions for the repository.
3. Optional: add `LASTFM_API_KEY` and `LASTFM_SECRET` repository secrets to enable scrobbling.
4. Run Actions -> Metrolist Omarchy -> Run workflow once to produce the first release.

Scheduled workflows run from the default branch. GitHub can delay or disable schedules on inactive repositories; the manual dispatch and `repository_dispatch` triggers are there for that reason.

## Manual trigger

Actions -> Metrolist Omarchy -> Run workflow.
The workflow uses only the automatic `GITHUB_TOKEN` with `contents: write`; no personal access token is stored in this repository.

## License

The application and this build pipeline are GPL-3.0. See `LICENSE`.
Upstream source for every release is the corresponding upstream tag plus `patches/omarchy.patch`; each release also attaches a full patched source tarball.
