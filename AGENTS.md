# AGENTS.md

Bryanlabs' maintained fork of `pennydreadful/bookshelf`, itself a fork of
Readarr. The point of the fork is a supported base with patched dependencies.
Features and database migrations stay as upstream has them. `CLAUDE.md` is a
symlink to this file.

## What the fork changes

- `docker/Dockerfile` builds the whole image from source and defaults to the
  Hardcover variant. Base, SDK and Node images are pinned by digest: Alpine
  3.24, .NET SDK 10.0.405, Node 24.
- Everything targets .NET 10 (LTS until November 2028), with the package
  updates that needs. SQLite is now System.Data.SQLite 2 with the
  SourceGear.sqlite3 native library.
- `LangVersion` stays at 10.0. Under C# 14 `array.Contains()` binds to a span
  overload that the SQL `WhereBuilder` cannot translate.
- SixLabors.ImageSharp stays on 3.1.x because 3.2 and later need a Six Labors
  license key to build. Its open high advisories are in TIFF and
  `HistogramEqualization`, so `ImageResizer` only enables JPEG, PNG, GIF, WebP
  and BMP. Keep it that way while 3.1.x is in use.
- `Microsoft.Data.SqlClient` and `System.Drawing.Common` are referenced only to
  lift the old versions that FluentMigrator pulls in.
- `SelfContained` is set explicitly for runtime-specific builds, since .NET 8 no
  longer implies it and the image has no .NET runtime of its own.
- `Startup.cs` turns off implicit `[FromServices]` parameters. DryIoc resolves
  any concrete type, so with them on every API request body is silently replaced
  by an empty resource. No unit test covers this.
- NuGet advisories are warnings, not build errors.

## Build and test

```sh
pod-build ghcr.io/bryanlabs/bookshelf:0.4.21.<n>-<short sha> . \
  --file docker/Dockerfile \
  --build-arg READARRVERSION=0.4.21.<n> \
  --build-arg COMMIT_HASH=$(git rev-parse HEAD) \
  --build-arg BUILD_DATE=$(date +%F)
pod-build bookshelf-test . --file docker/test.Dockerfile --no-push
trivy image --severity CRITICAL,HIGH --ignore-unfixed <image>
```

The fork's own version numbers start at 0.4.21.1000. The original variant needs
`--build-arg HARDCOVER=false --build-arg METADATA_URL=https://api.bookinfo.pro`.

The test build prints a summary per assembly. The baseline is 25 or 26 failures,
the same before and after the .NET move: the live metadata searches in
`BookInfoProxy*Fixture` and `GoodreadsProxySearchFixture`, and two setgid tests
in `DiskProviderFixture` that do not work in a build container. Any other
failure is new.

After changing a package version, regenerate every `packages.lock.json` with
`dotnet restore src/Readarr.sln --force-evaluate -p:Configuration=Release -p:Platform=Posix`
inside the SDK image.

Before a deploy, start the image on a copy of each instance's `/config` with
its indexers, download clients, import lists and notifications disabled and no
egress, and compare author and book counts with the live instance. Test
writes as well as reads: save a tag, an author and a settings page.
A NetworkPolicy does not isolate a pod in `media-suite`, because the
namespace's `internet-egress` policy still allows it out. Use a
CiliumNetworkPolicy with `egressDeny` to `all`, and check it before copying any
config in.

## Merge upstream

```sh
git fetch upstream
git merge upstream/develop
```

Expect conflicts in `docker/Dockerfile`, `src/Directory.Packages.props`, the
`.csproj` files and the lock files. Keep the fork's side, add any package
upstream introduced, regenerate the lock files, then build, test and scan. If
upstream added a file under `src/NzbDrone.Core/Datastore/Migration/`, the next
deploy migrates the database: back up `/config` first, because an older image
cannot open a newer database.
