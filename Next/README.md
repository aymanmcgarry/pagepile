# Stack styles waiting for their update

Nothing here is in the app. Subscribers get one new style a month, and each arrives in a real app update.

| Order | File |
| --- | --- |
| 1 | `PageEdges.swift` |
| 2 | `CoverWall.swift` |
| 3 | `BigType.swift` |
| 4 | `Midnight.swift` |

To add one:

1. Add its case to the end of `StackStyle` in `Core/`. The app then lists it, names it as the newest and sells it by itself.
2. Move the file to `Bookstrata/Look/`. The comment at the top gives the name and ground color for `StyledStack.swift` and the line that draws it.
3. Add it to `styles` in `Tools/uat.sh` and to `testEveryStackStyle`, and take its name out of the leftover-word check in `Tools/uat.sh`.
4. Say so in the update's "What's New" text.

The `random` test set compiles these files with the newest app code, so they keep working while they wait.
