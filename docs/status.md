# Status

Updated: 2026-12-15

Only the manager edits this file. One line per item. Longer detail goes in
its own doc, linked from the item.

## Now
- No code work running. App review done, waiting for a pick from the list in Next.
- Live site checked Dec 15: every file on trybendyfree.in, including the DMG, matches main. No deploy needed.
- Deleted the merged local branch `site-redesign-app-fixes` (was 94bb1a0).

## Next
Candidates, best first. None started.
1. Install steps are wrong on macOS 15+: site and README say right-click > Open, but Apple removed that. Should say System Settings > Privacy & Security > Open Anyway. Site and README text only.
2. Blur shows during normal use: it starts at 110°, so a lid at 90° gets about 21% blur, and Escape is taken from other apps until pressed once. Add a start angle setting, or lower the default.
3. Test Fold leaves the real sensor off until Resume Hardware Sensor is clicked, so the app looks broken. Go back to the sensor automatically.
4. "Resume Hardware Sensor" is never greyed out in the real menu (AppKit re-enables it). The current tests miss this. Small fix.
5. Launch at Login fails silently if macOS needs approval, and its tick goes stale if changed in System Settings.

## Blocked
- Notarized build: blocked on a paid Apple Developer account (see Need you).

## Need you
- Pick which items in Next to build.
- OK a new project CLAUDE.md with two rules: run `swift test --package-path BendyFreeApp` before calling work done, and run `./make-dmg.sh` before a deploy if the app changed.
- Decide whether to buy the Apple Developer account ($99/yr) so the app can be notarized and opens without the security warning steps.
- Test the app on a Mac other than the M3 Air. Report any lid-angle or blur issues.
- Archive session local_7684d2a1 ("New session", Dec 10)? Its work is merged and pushed.

## Sessions
- local_89fd3cf6-c27f-45a7-b80d-21b8db1ccd69: manager (this note), waiting on you
- local_7684d2a1-88cb-4253-8081-e4291677ea83: "New session", idle since Dec 10, done
