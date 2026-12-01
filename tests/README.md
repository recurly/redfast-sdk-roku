# Roku SDK unit tests

Run with `scripts/test.sh` (Node 22+). They execute `consts.brs`, `LocalStorage.brs` and
`PromotionManager.brs` in the [brs-node](https://github.com/sjbarag/brs) emulator, headlessly.
The script prints `RESULT: PASS` or `RESULT: FAIL` and exits non-zero on failure.

Limits: no SceneGraph rendering, no real HTTP, simulated registry, no coverage report.
The emulator rejects `continue` as a variable name (`parseKeyValuePair`), so the script renames
it in a temporary copy only. Confirm on a device that the shipped name is accepted by the firmware.

## Known bugs (`knownBug`)

A known bug keeps the suite green while the defect exists. When it is fixed the test fails with
"ROKU-Bxx is fixed": turn it into a regular `eq` check in the same PR.

| Id | Defect |
|---|---|
| ROKU-B01 | `getTriggerablePrompts` always raises: it passes `pzType` but `getPrompts` reads `pathType` |
| ROKU-B02 | `matchWildCharStrings(invalid, ...)` raises a type mismatch instead of returning false |
| ROKU-B03 | A 304 ping response replaces the cached prompts with `{ etag }` (no `paths`) |
| ROKU-B04 | `getPrompts` raises when `m.actions` has no `paths` (follows from B03) |
| ROKU-B05 | The trigger regex is not anchored: an empty trigger or a prefix matches any name |
| ROKU-B06 | Escape loop re-escapes its own backslashes: `a.b*` does not match `a.bc`, `a?b*` matches `ab` |
