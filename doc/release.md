# Release

This page is the runbook of a release of the package `duix`. It lists the
steps in the order they are done, so a release can be put together without
reading the sources of the toolkit. Every step names the command that does
the work and the check that proves the step is done.

The package is published on pub.dev. The version of the package lives in
`pubspec.yaml`, and the version of the native library lives in the ABI number
of the boundary between the Dart part and the native part.

## The steps in short

1. Cut the version: `pubspec.yaml` and `CHANGELOG.md`.
2. Make sure that the native part and the Dart part speak the same ABI.
3. Build the native library of every platform that the package ships.
4. Put the library of every platform into the staging folder `build/dist/`.
5. Assemble the distribution folder `../duix-publish`.
6. Check the distribution and publish it.

The long pole is step 3: the library of Linux x64 and of macOS arm64 can only
be built by the native job of the continuous integration, and its artifact is
put into the staging folder by hand.

## Where every part of a release lives

| What | Where |
|---|---|
| The version of the package | `pubspec.yaml` |
| The notes of the release | `CHANGELOG.md`, the first section |
| The ABI | `native/src/dui_native.cpp` and `lib/src/native/native_bindings.dart` |
| The built libraries | `build/dist/<platform>-<architecture>/` |
| The distribution that gets published | `../duix-publish` |
| The journal of the work | `plan.md`, the section 9 |

## 0. The preflight

```bash
python tools/release_check.py
```

The script reads the sources and the staging folder and prints a checklist of
the conditions of a release. It changes nothing and it fails with the exit
code 1 when a condition is not met.

| Flag | What it adds |
|---|---|
| `--online` | Asks pub.dev whether the version of the package is free. |
| `--gate` | Runs the analyzer and the check of the formatting. |

The checks of the script are the conditions of the steps below, so it can be
run again at any moment of the release.

## 1. Cut the version

Two files carry the version of a release.

`pubspec.yaml`:

```yaml
version: 0.2.0
```

`CHANGELOG.md`: the first heading of the file is the section of the work that
is not released yet. It is renamed to the version of the release, and the
older sections stay below it:

```markdown
## 0.3.0
```

The flag `--version` of the packaging script writes the version into
`dist-manifest.json` only. The version of the published package is the
version of `pubspec.yaml`, because the script copies that file into the
distribution and removes only the line `publish_to` from it.

The repository keeps `publish_to: none`, so the publication never goes
through the root of the repository — it goes through the distribution folder.

## 2. The ABI

The Dart part refuses a library that speaks another ABI. The number is
written down in one place:

- `NativeBindings.expectedAbiVersion` in
  `lib/src/native/native_bindings.dart` — the ABI the Dart part expects.
- `dui_abi_version()` in `native/src/dui_native.cpp` — the ABI the native
  part promises.

Every change of the boundary between the two parts raises the ABI, and a
raised ABI means a new library of every platform. Two places name the number
and have to follow it:

- `tool/verify_published.dart` has to read `NativeBindings.expectedAbiVersion`
  and not a number of its own.
- `doc/deployment.md` names the ABI in the limits of the deployment.

The script of the preflight reads all four places and reports a mismatch.

## 3. Build the library

### Windows x64 — on the machine of the maintainer

```bash
python tools/bootstrap_native.py --repair
```

The script needs LLVM and CMake. A faster way, when the build tree is
already there:

```bash
cd native/build
ninja dui_native
```

### Linux x64 and macOS arm64 — the native job of the CI

The library of these two platforms is built by the native job of the
workflow `.github/workflows/ci.yml`. It compiles SDL3 and Skia from source, so
the whole run takes about a quarter of an hour: the macOS runner needs about
ten minutes, the others a few. The job runs on demand and once a week, never
on every push.

Start it on the branch of the release:

```bash
gh workflow run CI --ref main
```

The run shows up under the actions of the repository. Its artifacts are:

| Artifact | What it holds |
|---|---|
| `native-ubuntu-24.04` | `linux-x64/libdui_native.so` |
| `native-macos-15` | `macos-arm64/libdui_native.dylib` |
| `native-windows-latest` | `windows-x64/dui_native.dll` and `icudtl.dat` |

The artifact of Windows is not needed: that platform is built locally.

## 4. Put the artifact into the staging folder

This step is done by hand: the artifact of the job is downloaded and put into
`build/dist/<platform>-<architecture>/`, where the packaging script looks for
the libraries of the other platforms.

```bash
gh run download <run-id> -n native-ubuntu-24.04 -D build/dist
gh run download <run-id> -n native-macos-15 -D build/dist
```

The artifact holds the contents of the folder `build/dist/` of the runner, so
the extraction puts the library into `build/dist/linux-x64/` and
`build/dist/macos-arm64/` on their own. The same can be done from the page of
the run: the artifact is a zip file.

The artifacts of a run are kept for thirty days.

After the extraction the library has to be newer than the commit that raised
the ABI last — an older library carries an older ABI and the package fails to
load it. The preflight says when a library is too old:

```bash
python tools/release_check.py
```

The check looks at the date of the file, so a library that was merely copied
after that commit passes it without being built again. The size of the file
is worth a look: the artifact of the run and the file of the staging folder
have to be the same file. The sha256 of every library of the distribution
lands in `dist-manifest.json` when the distribution is assembled.

## 5. Assemble the distribution

```bash
python tools/package.py --dist --version 0.3.0
```

The script:

- installs the library with the CMake install rules and reports the runtime
  dependencies of it — a private dependency is an error, because it has to be
  shipped next to the library;
- writes a reproducible archive into `build/release/` with its sha256;
- compiles a small program and starts it from another working directory, so
  the library is only found through the directory of the executable — the
  check of the bundle;
- puts the library of this platform into `build/dist/<platform>-<arch>/`;
- assembles `../duix-publish` with the sources of `lib/`, `bin/setup_native.dart`,
  the guides of `doc/`, the examples and the libraries of every platform of
  the staging folder.

The folder of the platform the script runs on is deleted and filled again
with the library that the script has built itself, so an artifact of that
platform that was put there by hand is replaced silently. The folders of the
other platforms stay as they are.

The folder of the publication lives outside the repository on purpose: pub
hides everything that the ignore rules of the repository exclude, and
`build/` is excluded.

## 6. Check the distribution

```bash
dart pub publish --dry-run --directory ../duix-publish
dart run tool/verify_published.dart ../duix-publish/native/bin/windows-x64/dui_native.dll
```

The dry run has to end with `Package has 0 warnings`, and the size of the
archive has to stay under the limit of pub.dev.

The second command loads the library out of the distribution and shapes a
text with it. It proves that the package carries a working library and not
only a file of the right name.

Before the release the tree of the toolkit has to be green:

```bash
dart analyze
dart format --output=none --set-exit-if-changed lib example test tool
dart test --exclude-tags clipboard,native
dart test --tags native --exclude-tags clipboard
dart test --tags clipboard
dart run example/native_scroll_viewer.dart --smoke
dart run example/native_toast.dart --smoke
```

## 7. Publish

```bash
dart pub publish --directory ../duix-publish
```

The publication asks for the account of pub.dev, so it is done by hand from
the machine of the maintainer.

## 8. After the publication

- `CHANGELOG.md` — the heading of the release is already there.
- `plan.md` — the journal (the section 9) gets an entry: what was done, what
  was checked, what is next. The new entries go on top, and the heading looks
  like `### 2026-12-09 — этап N: …`. The section 7 «Ближайшие задачи» gets
  the next step. The file is CRLF: it is edited with a Python script that
  opens the file with `newline=''`, never with an editor and never with
  `Set-Content`.
- `doc/roadmap.md` — what is done and what is next.
- One commit per step, the message in English and of the kind `feat:`,
  `fix:`, `docs:`, `test:`, `perf:` or `style:`. Every commit is pushed.

## The traps

1. **A library of an older ABI.** The package loads on Windows and fails on
   Linux and macOS with `Unsupported dui_native ABI version: N`. The library
   has to be built from a commit that is not older than the commit that raised
   the ABI.
2. **The version of the flag is not the version of the package.**
   `tools/package.py --version` writes into `dist-manifest.json`; the version
   of the published package is the one of `pubspec.yaml`.
3. **`publish_to: none` in the repository.** The publication goes through
   `../duix-publish`, not through the root of the repository.
4. **The guides of `doc/` travel with the package.** A guide that is written
   after the last release reaches pub.dev only with the next one, and the
   links of the README point into that folder.
5. **The native job of the CI runs on demand and once a week.** The run of
   the previous week carries an older ABI, so it does not serve a release.
6. **The macOS runner has no window server.** The window based checks are
   skipped there: a green run proves that the library builds and loads, not
   that the tests pass on macOS.
7. **The clipboard tests are excluded in the CI.** A runner has no user
   session that owns the system clipboard. On Windows the test of the
   clipboard fails from time to time, because another process holds it — an
   external cause, not a fault of the package.
8. **The check of the formatting of the CI does not know the folder
   `tool/`.** A file of `tool/` has to be formatted by hand.
9. **The language version and the formatter.** The package asks for the SDK
   `^3.10.0`. With an older constraint the formatter switches to the old
   style and rewrites a part of the tree, so the constraint is not lowered
   without reformatting everything.
