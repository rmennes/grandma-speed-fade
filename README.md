# grandMA3 SpeedFade

A grandMA3 Lua plugin that fades a speed master from one BPM to another over a set time. grandMA3 has no built-in way to do this: `Master 3.1 At BPM 120 Fade 5` sets the value immediately and ignores `Fade`.

Developed for grandMA3 2.5.1.1. **Not yet verified on a real console**; please report what you see.

## Install

1. Copy `SpeedFade.xml` and `SpeedFade.lua` into the console's `gma3_library/datapools/plugins/` folder.
2. In the command line run `Import Plugin 1 "SpeedFade.xml"`, or import it through the Plugin pool.

## Usage

Call it from a macro or the command line:

```
Plugin "SpeedFade" "<master>,<toBpm>,<seconds>[,<curve>[,<fromBpm>]]"
Plugin "SpeedFade" "stop[,<master>]"
```

| Example | Result |
|---|---|
| `Plugin "SpeedFade" "1,120,10"` | Master 3.1 fades from its current value to 120 BPM in 10 s |
| `Plugin "SpeedFade" "1,120,10,s"` | Same, with an S curve |
| `Plugin "SpeedFade" "1,120,10,log,60"` | Fades from 60 BPM with a log curve |
| `Plugin "SpeedFade" "1,0,10"` | Fades to a full stop |
| `Plugin "SpeedFade" "1,120,10,lin,0"` | Fades up from a full stop |
| `Plugin "SpeedFade" "stop"` | Stops every running fade |
| `Plugin "SpeedFade" "stop,1"` | Stops the fade on Master 3.1 |

Fades on different speed masters run side by side. Starting a new fade on a master replaces the one already running there. A stopped fade leaves the master at the last value it reached.

### Curves

| Name | Feel |
|---|---|
| `lin` (default) | Constant rate |
| `square` | Slow start, speeds up |
| `log` | Fast start, slows down |
| `s` | Slow start and end, fast middle |

Every curve starts exactly at the start value and ends exactly at the target.

## How it works

The plugin steps through the fade in a loop and sets the speed master with a normal `Master 3.x At BPM` command on each step. Progress is measured against the clock rather than counted in steps, so the fade keeps its length even when the console is busy. If the console rejects a command, the fade aborts with an error in the System Monitor.

## Known limitations

- Only speed masters (`Master 3.x`) are supported.
- When no start BPM is given, the current value is derived from the speed master's fader position with an empirical fit, which is only accurate to about 1–2 BPM. The plugin prints the value it read. Pass an explicit start BPM when you need an exact one.
- How often the console can take commands has not been measured. If fades look stepped or the console lags, raise the step interval at the top of `SpeedFade.lua`.

## Credits

The fader-to-BPM fit comes from [Skoetting/MAResolumeSpeedBPMSync](https://github.com/Skoetting/MAResolumeSpeedBPMSync).

## License

[MIT](LICENSE)
