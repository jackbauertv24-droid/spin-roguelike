# T29CF QA fixes

## Full-pull aim markers

All four markers grew during the pull, but the cyan source texture multiplied the gold tint into green. The aim markers now use a grayscale copy of the same chevron with its original alpha. The existing tint ramp supplies cyan at short pull and gold near full pull. The regression test holds a short pull, extends it to full power, and checks that all four visible markers grow and that each marker’s atlas pixels multiplied by its sprite tint contain bright gold.

## Tiered hit-stop

The countdown consumed a full physics tick for the fractional remainder of each duration. A heavy slam froze three ticks and a boss parry froze five. The two durations now use exact multiples of the 60 Hz physics step. The regression tests run the Saw-Top kill, exposed boss core slam, boss Spark-Parry, and standard Spark-Parry through their combat entry points. They check that the clock and RPM hold for exactly two, two, four, and three ticks respectively, then check that the clock advances on the next tick. The existing Clay Pot and Skull-Top checks cover zero hit-stop. T29C browser QA had already confirmed the shatter effects, steady HUD, and zero modal shake.

## Verification

Godot headless import and web export passed. The game test suite passed 661 checks with zero failures, and the JavaScript share test passed. Chromium verification remains open because Playwright was unavailable from the worktree.
