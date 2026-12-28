---
name: writing-omega
description: Write and refactor Omegese programs with prefix expressions, typed functions, loops, arrays, byte I/O and explicit conversions. Use for concrete .om implementation tasks.
license: MIT
---
<!-- SPDX-License-Identifier: MIT -->
# Writing Omega

First, [refresh the Omega harness and verify the compiler](../omega-language/SKILL.md#start-every-omega-task-here) against the [live manifest](https://omegese.com/CURRENT.tsv). Read the refreshed copy of this guide before proceeding.

Work from a small program with a known output. Preserve the existing dialect, target and order of source units.

## Write the body

From [for_bound.om](examples/for_bound.om), which returns the sum as its exit status.

```text
fn main to int
n = ulong 5
s = ulong 0
for i ulong n bound 10
s = add s i
end
ret int s
end
```

The loop visits indices 0 through 4. Its bound limits the number of passes. The program exits 10 and writes no bytes. To print a number instead, use the decimal output helper in [loops.om](examples/loops.om). Passing a number to `write` as though it were text will not format it.

- Declare functions with `fn name parameter type to result`. Use `void` for procedures. Pass values after a function's name in declaration order. See [functions.om](examples/functions.om).
- First assignment fixes a local's type. Keep the equals sign explicit. Return with `ret`; an identifier spelled `return` can be parsed as a local.
- Give a literal an explicit type when the context cannot determine one. Keep operands at the same width and signedness. Convert before an operation that needs the wider range. [checked_conv.om](examples/checked_conv.om) illustrates conversions.
- Use `if` then an optional `else`, closed by a single `end`. Use nested checks when the first condition protects an array read or a division.
- Use `while condition bound N` when termination depends on the data. Derive N from the input contract and test the boundary. Never silence a trap by raising the bound without checking progress.

## Work with storage

[Arrays](examples/arrays.om) show allocation, indexing and mutation. In `a = new uint 4 0`, the four elements start at zero. Keep local allocations in the outer function block. Use `len a` for the count, `get a i` to read and `put a i value` to write. A read-only `view` expresses a different contract from a writable `edit` parameter. In OM-2, `view uint *` carries the extent with the data. Pass a subrange with `part a offset count` at a compatible call site.

For byte I/O, check the signed result before converting it to an offset. Handle partial reads and writes. The output helper in [loops.om](examples/loops.om) advances by the returned count and stops on a failed write.

## Check a change

Compile the actual entry point and any units in the project's declared order. Check an ordinary input, the smallest permitted input, and one invalid input. Compare exact bytes and exit status. Preserve a reduced failing example for regressions. See the [diagnostics guide](../omega-encoding/SKILL.md) if a check fails.
