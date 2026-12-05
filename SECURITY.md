# Security Policy

## Supported versions

| Version | Supported |
| ------- | --------- |
| 1.x     | Yes       |
| < 1.0   | No        |

## Reporting a vulnerability

Please do not open a public issue for a security problem. Use GitHub's private
vulnerability reporting from the repository's **Security** tab, or open a draft
security advisory. If that is unavailable, contact the maintainer
[@MidnightRaven9](https://github.com/MidnightRaven9) through GitHub and ask for
a private channel.

Include:

- A description of the issue and its impact.
- Steps to reproduce, with the app version and Android version.
- Any relevant logs with secrets removed.

Never include an OpenRouter API key, a story archive, a keystore, or a
`key.properties` file. If you believe a key was exposed, revoke it at
[openrouter.ai/keys](https://openrouter.ai/keys) first.

## Scope

In scope:

- Disclosure of the stored OpenRouter API key.
- Sending app content, exact times, places, addresses, or routines off-device.
- Bypassing the fact sanitizer or prompt redaction.
- Injection through story content, filenames, or exported images.
- Release signing or update-chain problems.

Out of scope:

- The behavior or availability of OpenRouter or the selected free model.
- Stories that are simply inaccurate, unkind, or uninteresting.
- Attacks that require a rooted device or a modified operating system.

## What to expect

Reports are handled privately. The maintainer will acknowledge a report, ask
for clarification when needed, and coordinate a fix and disclosure. There is no
guaranteed response time; this is a small, single-maintainer project.
