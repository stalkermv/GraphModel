# Releasing GraphModel

Releases are source-only Swift Package releases. Tags are plain semver without
a `v` prefix, for example `0.1.0`.

## Steps

1. Update `CHANGELOG.md`: move the entries from `[Unreleased]` into a new
   version section with the release date.
2. Update the version in the installation snippet in `README.md` if it changed.
3. Merge the changes into `main` through a pull request and wait for CI to pass.
4. Tag the merge commit and push the tag:

```bash
git checkout main
git pull
git tag 0.1.0
git push origin 0.1.0
```

5. Confirm that the `Release` workflow created a GitHub Release. Versions
   below 1.0.0 and tags with a `-` suffix are marked as pre-releases.
