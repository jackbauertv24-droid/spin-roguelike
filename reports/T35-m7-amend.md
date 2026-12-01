# T35 — M7 design amendment

The owner's first run shifted attention from the hints to the timer and ended before they could tell whether their shots were working. The screenshot-only baseline also left player identity, bowl completion and the countdown's purpose unclear, with 3/5 confidence. [Fresh-eyes baseline](T31.md)

The amended design gives the opening goal a 36 px headline above the bowl and puts a steady 22 px boss countdown in the top row. A ring and `YOU` label follow the player's top for six seconds. A kill sends the credited RPM gain from impact to the life bar, which flashes on gain and warns at 1,500 RPM. The design specifies a first-run Bowl 1 horde with 75 RPM/s base drain, 350 RPM base pot rewards and scheduled Saw-Tops gated on three kills. Retries before the first Draft pick receive the same assist. [Amended M7 design](../docs/design-m7.md)

T33 remains the single implementation task. Its acceptance criteria include a four-question fresh-eyes review using only the opening, held-aim and impact screenshots from the first five seconds. Gameplay implementation and screenshot validation are pending T33. [T33 engineering task](../tasks/T33.md)
