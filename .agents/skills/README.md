<!-- SPDX-License-Identifier: MIT -->
# Omega coding skills

Give your coding assistant the syntax, compiler workflow and examples for Omegese (`.om`). You can also read the guides and run the programs yourself. No account, agent service or compiler plugin is required. To compile locally, use [omc for your platform](https://omegese.com/downloads/).

| Start here | What to try |
| --- | --- |
| [omega-language](omega-language/SKILL.md) | Read a program, check the grammar and compile hello world. |
| [writing-omega](writing-omega/SKILL.md) | Write functions, bounded loops and array operations. |
| [omega-encoding](omega-encoding/SKILL.md) | Follow the compiler's type rules and reproduce a diagnostic or trap. |
| [omega-handbook](omega-handbook/SKILL.md) | Find the relevant compiler source, specification and target details. |

## Use the skills

Agents start each task by [refreshing the harness and checking the compiler](omega-language/SKILL.md#start-every-omega-task-here). That check uses the live release metadata, so an older download can discover newer instructions.

**Working in omega-compiler?** Open the repository root in a new Codex session. Codex discovers the guides in `.agents/skills/`. Try this prompt.

> Use $omega-language to compile hello.om on this machine. Compare stdout and exit status with the fixtures. Explain how the program checks for a short write.

**Working in another project?** [Download the ZIP](https://omegese.com/downloads/latest/omega-skills.zip) and extract it. Copy the four folders containing `SKILL.md` into your project's `.agents/skills/` or into `~/.agents/skills/` for personal use across projects. Keep the examples beside each guide. Review any existing folders of the same name before replacing them. Start a new session.

**Using another assistant?** Give it [omega-language/SKILL.md](omega-language/SKILL.md) as context. If it accepts only one text input, paste that file. For a specific problem, include the corresponding example, compiler output and target. The [plain text compiler prompt](https://omegese.com/prompt.txt) describes the current release.

## Check an example

Each example has a matching `.expect` file. `compile` is the compiler exit status. A successful build has a program `exit` status and an optional `.stdout` file of exact output bytes. A rejected source has a `stderr` line instead. These diagnostics use the original source on Linux ARM64. Prepending a target line can shift the line number by one.

Try [hello.om](omega-language/examples/hello.om) first. Then compare [for_bound.om](writing-omega/examples/for_bound.om), which returns its sum as the exit status, with [trap4_loop.om](omega-encoding/examples/trap4_loop.om), which exhausts its loop bound. Both compile. Only the latter traps.
