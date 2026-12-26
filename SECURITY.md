# Reporting a security issue

Keep sensitive details private. Leave identifying information, logs and attachments out of public issues and pull requests.

Open the affected repository’s **Security** tab and choose [**Report a vulnerability**](https://github.com/Real-Fruit-Snacks/carify/security/advisories/new) if it’s available. Otherwise, [request a private contact](https://github.com/Real-Fruit-Snacks/.github/issues/new?template=contact.yml). That request is public, so leave out the details.

Once you have a private channel, include your operating system, shell, Carify version, FFmpeg version and the smallest reproducible example. Use synthetic media and remove personal paths. Run `carify --version` in Bash or `carify.ps1 -Version` in PowerShell to check your installed version.

Expect an acknowledgement within seven days. Once the issue is confirmed, the maintainer will explain the planned fix or mitigation.

Carify processes videos locally. Keep FFmpeg up to date. Check the release archive against `SHA256SUMS.txt` before installing or updating.
