# Releases

## Creating a Release

Releases are automated via GitHub Actions and triggered by git tags.

1. Run `make check` and `make test` on a Mac, since CI only tests on Linux
2. Update `CHANGELOG.md`: move `[Unreleased]` entries to new version section with date
3. Commit the changelog update
4. Create and push a version tag:

```bash
git tag v1.0.0
git push origin v1.0.0
```

The workflow automatically:
- Runs the tests and builds binaries for Linux and macOS (amd64, arm64) with `scripts/package`, all on Linux. Pull requests do the same, and their runs keep the packages for download
- Runs a job with each Linux binary. If anything fails up to here, nothing is published
- Creates a GitHub release with the binaries and their checksums
- Updates the formula in juanibiapina/homebrew-taps with `scripts/homebrew-formula`, except for pre-releases

Nothing runs the macOS binaries, so try them by hand, from a pull request or a pre-release.

After pushing the tag, the coding agent should:
1. Wait for the GitHub Actions workflow to complete successfully
2. Use `gh release view` to verify the release was created
3. Use `gh release edit` to add release notes describing the changes

## Version Format

Follow [semantic versioning](https://semver.org/):

- **Production**: `v1.2.3`
- **Pre-release**: `v1.0.0-beta.1`, `v1.0.0-rc.1`, `v1.0.0-alpha.1`

Pre-release tags (containing `-`) are automatically marked as pre-releases on GitHub.
