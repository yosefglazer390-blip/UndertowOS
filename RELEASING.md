# Releasing an Undertow update

Undertow updates itself from this GitHub repository. Each release is a signed bundle
(`undertow-update-X.Y.Z.tar.xz` + `.sig` + `latest.json`) that GitHub Actions makes
when you run the release workflow (or push a version tag). Undertow checks once a day and shows it in
**Personalize › More › Updates**; `undertow-update install` does the same from a terminal.

## One-time setup

1. Create the repository on GitHub and push this folder to it.
2. Add the signing key as a secret: **Settings › Secrets and variables › Actions ›
   New repository secret**, name `UNDERTOW_SIGNING_KEY`, value: the whole text of
   `undertow-signing-key.asc` (from `-----BEGIN` to `END-----`).
   Keep that file private and backed up. Never commit it (`.gitignore` blocks `*.asc`).
   Undertow only accepts updates signed with it; the public half is
   `config/includes.chroot/usr/share/veil/undertow-update.gpg`.
3. Point Undertow at the repository: set `REPO=OWNER/NAME` in
   `config/includes.chroot/etc/veil/update.conf` (or on a running Undertow:
   `sudo undertow-update channel OWNER/NAME`).

## Every release

```
sh tools/set-version.sh 1.0.6          # version everywhere it's shown
# add a "## Undertow 1.0.6" section at the top of README.md's changelog (it becomes the release notes)
git commit -am "Undertow 1.0.6"
git push
```

Then on GitHub: **Actions › Release an Undertow update › Run workflow**. It releases the
version in `VERSION` and creates the `v1.0.6` tag itself. (Pushing a tag, `git tag v1.0.6 &&
git push --tags`, starts it too.) GitHub packages, signs and publishes it (Actions tab shows progress). Every
Undertow sees it within a day, or right away with **Check for updates**.

## The ISO

**Actions › Build the Undertow ISO › Run workflow** builds a fresh ISO on GitHub's
computers (about an hour); download it from the run's page. Or build locally with `./build.sh`.

## What an update does on each computer

1. Checks the signature with Undertow's key (anything else is refused) and that it's newer.
2. Backs up every file it will replace (`/var/lib/undertow/backups`; the last 3 are kept).
3. Copies in the new files and installs any newly needed packages from Debian.
4. Re-runs Undertow's setup steps (themes, services, version number…).
5. `undertow-update rollback` undoes the last update.
