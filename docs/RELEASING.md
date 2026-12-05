# Releasing Phone Biography

Releases are built and signed by GitHub Actions from an annotated `v*` tag, and
that CI artifact is the only supported release path. A local release build is
possible for maintainers, but it is not what gets published.

## Signing secrets

The release workflow reads four repository secrets:

| Secret | Purpose |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded release keystore |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Key alias inside the keystore |
| `ANDROID_KEY_PASSWORD` | Key password |

The keystore and passwords must also exist outside the repository in a backup
the owner controls, such as a password manager. Losing the key means existing
installs cannot receive updates signed by the same identity; they would have to
be uninstalled and reinstalled.

Never put the keystore, `android/key.properties`, or any password in a commit,
issue, pull request, log, screenshot, or chat message. `android/key.properties`
and keystore files are ignored by git.

## Local release signing (maintainers only)

`android/app/build.gradle` signs a release build when `android/key.properties`
exists, and falls back to debug signing otherwise. The expected file shape is:

```properties
storePassword=<keystore password>
keyPassword=<key password>
keyAlias=<alias>
storeFile=release.keystore
```

Place the keystore at `android/app/release.keystore` while building, then remove
both files. The project does not commit them.

## Prepare a release

1. Update `version` in `pubspec.yaml` (for example `1.1.0+2`).
2. Add the matching entry to `CHANGELOG.md`.
3. Write `docs/releases/vX.Y.Z.md`. It is used verbatim as the GitHub release
   body, so keep its heading, install warning, and verification section.
4. Run `flutter analyze` and `flutter test`.
5. Open a pull request and wait for CI to pass.
6. Merge to `master`.

## Publish

```bash
git fetch origin
git switch master
git pull --ff-only
git tag -a vX.Y.Z -m "Phone Biography vX.Y.Z"
git push origin vX.Y.Z
```

The `Release` workflow then:

1. Checks every signing secret and the release-notes file.
2. Builds and tests the tagged commit.
3. Builds `app-release.apk` with the dedicated key.
4. Rejects the debug certificate if it appears.
5. Attaches `PhoneBiography-vX.Y.Z.apk` and its `.sha256` to the GitHub Release.

## Verify a release

```bash
gh release download vX.Y.Z --repo MidnightRaven9/phone-biography --dir /tmp/pb
cd /tmp/pb
sha256sum -c ./*.sha256
java -jar "$ANDROID_HOME/build-tools/36.0.0/lib/apksigner.jar" verify --print-certs ./*.apk
```

The certificate must be the release certificate, not `CN=Android Debug`. Confirm
the package is `com.phonebiography.phone_biography`, the version matches the tag,
and the APK contains the bundled fonts and launcher assets.

## If a release fails

If the run failed before the GitHub Release was published, fix the workflow on
`master`, merge it, and dispatch the fixed workflow against the existing tag:

```bash
gh workflow run release.yml \
  --repo MidnightRaven9/phone-biography \
  --ref master \
  -f tag=vX.Y.Z
```

The dispatch checks out the tag commit, builds and signs from that exact source,
and creates the release for the tag. The tag itself does not move.

Re-run the same tag if the failure was transient. If the signed artifact or
notes are wrong after a release is published, do not delete a public tag
silently. Fix the commit, ask the owner, and publish a new patch version with a
new tag.
