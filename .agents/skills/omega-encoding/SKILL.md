---
name: omega-encoding
description: Diagnose omc errors, ambiguous prefix expressions, conversion and aliasing mistakes, runtime traps and layout issues in Omega .om source.
license: MIT
---
<!-- SPDX-License-Identifier: MIT -->
# Diagnose Omega source

First, [refresh the Omega harness and verify the compiler](../omega-language/SKILL.md#start-every-omega-task-here) against the [live manifest](https://omegese.com/CURRENT.tsv). Read the refreshed copy of this guide before proceeding.

Reproduce with the project's compiler and target in a fresh directory. Keep the compiler's stderr and status separate from the executable's stdout, stderr and status. Only run a newly produced file after successful compilation.

## Read the first compiler error

For `omc: line N: error K`, count lines in the exact compiler input, including target, mode and concatenated sources. If the current line looks correct, check the arity of the preceding expression and whether a block is still open.

| Case | What to inspect |
| --- | --- |
| [Error 5](examples/mistake_infix.om) | The value ends at `x` in `y = x + 1`. Use `y = add x 1` in the default dialect. |
| [Error 7](examples/err07_type_mismatch.om) | `add int 1 u` mixes signed and unsigned operands. For the example's small `uint` value, `add int 1 int u` works. Check range before narrowing or changing signedness. |
| [Error 15](examples/err15_missing_end.om) | The source ends with an open block. Match each function, conditional and loop to its closing `end`. |

For unknown names, check declaration order, scope, reserved words and the active dialect. For a register or parameter limit, shorten live ranges or extract a helper. An unsized view carries both address and length. Check the compiler's slot accounting for the chosen mode. For aliasing errors, isolate overlapping writes and check whether a read-only view suffices.

## Recognize a runtime trap

Both examples below compile and write `before` followed by a newline. Check the process status even when stdout looks correct.

- [Bounds failure](examples/trap3_bounds.om) exits 103. Four elements have indices 0 through 3. The example reads index 4. Test the index before the load. In a slice, validate the offset before comparing count with the remaining length.
- [Loop exhaustion](examples/trap4_loop.om) exits 104. The loop needs more passes than its declared bound permits. Check the induction step and the input contract.

For division or remainder, check a zero divisor before evaluating the operation. For a binary layout, verify field offsets, widths and byte order against known input bytes. See [om2_tour.om](../omega-handbook/examples/om2_tour.om) for little- and big-endian fields in one buffer.

After a repair, run both the formerly failing case and a nearby success case. Keep intentional rejection fixtures unchanged.
