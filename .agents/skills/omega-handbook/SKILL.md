---
name: omega-handbook
description: Explain the Omega seed chain, language modes, compiler source, memory contracts and target support. Use for orientation, capability questions and compiler changes.
license: MIT
---
<!-- SPDX-License-Identifier: MIT -->
# Omega handbook

First, [refresh the Omega harness and verify the compiler](../omega-language/SKILL.md#start-every-omega-task-here) against the [live manifest](https://omegese.com/CURRENT.tsv). Read the refreshed copy of this guide before proceeding.

Start with the question to answer. Match examples and source to the compiler revision in use. A checkout contains `docs/one_layer/OMEGESE.md`, `docs/PROMPT-KIT.md` and `seed/omc/omc.om`. For the current public release, use the [specification](https://omegese.com/spec.md), [compiler source](https://omegese.com/downloads/latest/omc.om) and [release manifest](https://omegese.com/CURRENT.tsv).

## Where to look

| Question | Starting point |
| --- | --- |
| What does a word mean? | Check its spelling in the compiler keyword table, then the parser, type checks and a matching example. Start with [the language guide](../omega-language/SKILL.md). |
| How do functions, numbers and arrays work? | Specification sections 9.2 through 9.4. Compare [typed functions](../writing-omega/examples/functions.om) and [arrays](../writing-omega/examples/arrays.om). |
| How does a program interact with the host? | Sections 9.5 and 10. Check OS support, argument types, returned counts and failure behavior. |
| Which representation is being discussed? | Section 11 covers OSC IR output. Distinguish source acceptance, IR generation, target emission and execution. |
| Are contracts checked? | Section 12 covers executable native contracts. Record the mode, including any explicit release settings, and exercise a failing case. |

## Inspect a real OM-2 program

Read [om2_tour.om](examples/om2_tour.om). Its first directive selects OM-2. The layout describes the same buffer as two fields with different byte orders. The function `seed` initializes every element of a `fresh` array before reading the last one. The program also tests an abstract value by opening a sealed representation. Its [expected result](examples/om2_tour.expect) is a successful compile and exit 0.

## Trace a compiler change

The bootstrap grows from a small seed through hex, assembly and the intermediate compiler to `omc`. Consult the checkout's bootstrap instructions for the selected host. A self-rebuild that reproduces the compiler bytes checks reproducibility. Use independent expected outputs and deliberately failing inputs to check semantics.

For a new word or target, identify the required behavior and the first unsupported stage. Trace parsing, checks and lowering separately. Reproduce with a tiny program and a counterexample. If a backend can emit a file but no matching device is available, report code generation and leave native execution unverified.
