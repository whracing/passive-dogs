# Making a new version

Every change gets checked against its SHA-256 hashes on GitHub. The
**Verify hashes** check fails when a file and its hash don't match.

1. Change the files. Keep Unix line ends (LF).
2. New version? Change the number in `manifest.ini`, in `main.lua`
   (`VERSION`), in the title of `README.md`, and add an entry at the
   top of `CHANGELOG.md`. A published version never changes: any fix
   to a mod file gets a new number.
3. Run the tests (see [README](README.md#tests)) and try the mod in
   the game. Update "What was tested" in the README.
4. Run `python verify.py --update`. It writes `SHA256SUMS.txt`, the
   list for this version in `hashes/`, and the table in the README.
5. Run `python verify.py`. It has to say `PASS`.
6. Commit and push. Wait for a green check on GitHub.

If the mod needs a newer ViceHook, change its version, links and
hashes in the README by hand. Compare the zip with the `.sha256` file
on ViceHook's release page.

Never write the name of the game, its maker or its places anywhere:
not in files, commit messages, the repository's description or a
release. Write "the game".

Never commit personal names, email addresses, folder paths from a PC,
logs or screenshots.
