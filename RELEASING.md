# Releasing BazGPS

This is the standalone addon source. Edit these files directly; BazUI is not
needed to develop, test, install, or publish BazGPS.

## One-time publishing setup

Add a repository Actions secret named `CF_API_KEY` containing a CurseForge
upload API token for the account that owns project **1856613**.
Never commit tokens or paste them into issues. The GitHub release uses the
automatic `GITHUB_TOKEN`; no personal GitHub token is needed.

The first **v011** ZIP was uploaded manually to CurseForge as a Release.
Its Git tag and GitHub release are a baseline; do not upload that version again.

## Publish the next version

1. Update `BazGPS.toc`'s Version, the version text in `MinimapButton.lua`, and
   the newest section of `CHANGELOG.md`. Keep the TOC interface numbers current.
2. Run `python -m pip install -r tests/requirements.txt` and
   `python tests/validate.py`. Check the change in game on the supported clients.
3. Commit and push to `main`.
4. Create an annotated version tag matching the TOC, for example:

   ```sh
   git tag -a v012 -m "BazGPS v012"
   git push origin v012
   ```

The **Package and Release** workflow validates the addon, creates its ZIP,
uploads to CurseForge, and creates a GitHub release. Stable `v012` tags become
Releases; use a `-beta` or `-alpha` suffix when publishing a test build.
CurseForge moderation may delay availability after a successful upload.

Start **Package and Release** manually to test packaging without publishing.
The resulting ZIP is attached to the workflow run. Manual runs never upload
to CurseForge or create a GitHub release.

If a tag run fails before upload because the secret is missing, add the secret
and rerun that failed job. If a run fails after uploading, inspect CurseForge
and GitHub before retrying so the same version is not uploaded twice.

Tests mock Retail and Forever APIs and cover navigation, pins, settings,
compass markers, corpse tracking, places, and world-map ownership/zoom.
They complement in-game testing; they cannot prove rendering or combat safety
in an actual client.
