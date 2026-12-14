# Developer preview

You can compile examples for macOS ARM64 and Solo5, explore task schedules
and compare runs against the language model. Start with [one program](start.md)
or see the [four applications](applications.md). Independent installation
testing and the [first complete compiler proof](verification.md) remain open.

## What the measurements cover

The [installed rehearsal](https://github.com/pyrex41/fenrir/blob/master/verification/extensions/refresh/README.md#installed-cli-and-applications) ran all four applications on both targets with the JavaScript emitters removed.

On 12 December 2026, **both installed kernel scorecards passed** at `369c9f7`. The [Solo5 ARM64 SPT build](https://github.com/pyrex41/fenrir/blob/master/verification/solo5-speed/kernels/369c9f7/solo5-arm64-spt/score.json) took 1.154× optimized C time across the four kernels, down from [4.032×](https://github.com/pyrex41/fenrir/blob/master/verification/extensions/kernels/README.md). [macOS ARM64](https://github.com/pyrex41/fenrir/blob/master/verification/solo5-speed/kernels/369c9f7/macos-arm64/score.json) took 0.825× the selected reference times. Search was the narrowest Solo5 pass, with a 95% upper bound of 1.976× against a 2.0× limit. [Measurements and earlier trials](https://github.com/pyrex41/fenrir/blob/master/verification/solo5-speed/README.md) · [Inspect compiler decisions](https://github.com/pyrex41/fenrir/blob/master/docs/NATIVE_GUIDE.md#inspect-a-checked-optimization)

Independent clean-machine installation, service capacity and p99 remain open. The arithmetic proof assumes faithful capture and translation. JIT correspondence and whole-program native preservation remain open. [Alpha plan](https://github.com/pyrex41/fenrir/blob/master/docs/WORK_FILE.md) · [Original roadmap evidence](https://github.com/pyrex41/fenrir/blob/master/verification/shen-roadmap/README.md) · [Backend migration](https://github.com/pyrex41/fenrir/blob/master/verification/backend-migration/README.md)
