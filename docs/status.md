# Status

Updated: 2026-12-17

Only the manager edits this file. One line per item. Longer detail goes in
its own doc, linked from the item.

## Now
- Version 1.2.0 (build 3) is live on trybendyfree.in and pushed to GitHub (2d8e7b8, Dec 17). Every live file, including the DMG, matches `main`.
- 1.2.0 has the new install steps, the 80° start with a Start Angle menu, and the Test Fold and Resume Hardware Sensor fixes. 61 tests pass, and the hand test on the M3 Air was fine.

## Next
- Not picked: two small site text errors from before. The angle check is 5 to 20 times a second, not "a few", and the live angle is inside the menu, not in the menu bar.
- Not picked: Launch at Login fails silently if macOS needs approval, and its tick can go stale.

## Blocked
- Notarized build: blocked on a paid Apple Developer account (see Need you).

## Need you
- OK a new project CLAUDE.md with two rules: run `swift test --package-path BendyFreeApp` before calling work done, and run `./make-dmg.sh` before a deploy if the app changed.
- Decide whether to buy the Apple Developer account ($99/yr) so the app can be notarized and opens without the security warning steps.
- Test the app on a Mac other than the M3 Air. Report any lid-angle or blur issues.
- Archive session local_7684d2a1 ("New session", Dec 10)? Its work is merged and pushed.

## Sessions
- local_89fd3cf6-c27f-45a7-b80d-21b8db1ccd69: manager (this note)
- local_8eb76412-4e04-4617-aed9-5d40c4a17fb5: worker, fix 2 merged, text update merged, can be archived
- local_c8d85c76-47cf-4736-9526-781765d93219: worker, fix 1 install steps, merged, can be archived
- local_e22bbedd-2649-4124-b24d-dec272580a06: worker, fixes 3 and 4, merged, can be archived
- local_7684d2a1-88cb-4253-8081-e4291677ea83: "New session", idle since Dec 10, done
