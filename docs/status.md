# Status

Updated: 2026-12-19

Only the manager edits this file. One line per item. Longer detail goes in
its own doc, linked from the item.

## Now
- Version 1.2.1 (build 4) is live on trybendyfree.in and pushed to GitHub (516f6d7, Dec 19). Every live file, including the DMG, matches `main`. 69 tests pass.
- 1.2.1 adds the Launch at Login approval and error messages and the corrected site text. 1.2.0 (Dec 17) had the 80° start, the Start Angle menu, and the Test Fold, Resume Hardware Sensor and install step fixes.
- Hand test: you said both versions work, but `/Applications` on this Mac still has 1.0.0 and no saved settings, so which build was tested is not confirmed.

## Next
- Nothing queued.

## Blocked
- Notarized build: blocked on a paid Apple Developer account (see Need you).

## Need you
- Confirm which build you tested. If it was the installed 1.0.0, install 1.2.1 and check the 80° start, Start Angle, Test Fold, Launch at Login, and sleep and wake.
- OK a new project CLAUDE.md with two rules: run `swift test --package-path BendyFreeApp` before calling work done, and run `./make-dmg.sh` before a deploy if the app changed.
- Decide whether to buy the Apple Developer account ($99/yr) so the app can be notarized and opens without the security warning steps.
- Test the app on a Mac other than the M3 Air. Report any lid-angle or blur issues.
- Archive session local_7684d2a1 ("New session", Dec 10)? Its work is merged and pushed.

## Sessions
- local_89fd3cf6-c27f-45a7-b80d-21b8db1ccd69: manager (this note)
- local_8eb76412-4e04-4617-aed9-5d40c4a17fb5: worker, fix 2 and text update merged, idle, kept open
- local_c8d85c76-47cf-4736-9526-781765d93219: worker, fix 1 merged, site text claims merged, idle, kept open
- local_e22bbedd-2649-4124-b24d-dec272580a06: worker, fixes 3 and 4 merged, Launch at Login merged, idle, kept open
- local_7684d2a1-88cb-4253-8081-e4291677ea83: "New session", idle since Dec 10, done
