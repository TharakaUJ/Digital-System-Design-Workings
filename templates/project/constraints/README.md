Optional, per test (named after tests/<test>.f):

| File | Tool | What |
|---|---|---|
| `<test>.xdc` | Vivado | pins and clocks; without it synthesis is out of context and `bit` is refused |
| `<test>.sdc` | Quartus | clocks; without it a `CLK_PERIOD` ns clock is put on `CLK_PORT` |
| `<test>_pins.tcl` | Quartus | pins; without it every port is a virtual pin and `bit` is refused |

For the DE2-115 a pin file can just reuse the board's table, if the top uses
the board's port names (CLOCK_50, KEY, SW, LEDR, LEDG, HEX0..HEX7):

```tcl
source [file join $::env(Q_ROOT) boards de2_115 pins.tcl]
```

and `<test>.sdc` can be a copy of `boards/de2_115/board.sdc`.
