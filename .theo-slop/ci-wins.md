# CI execution time

## One measured opportunity

The bindings job in ci.yml invokes test-bindings, test-diff twice with different seeds, and test-consumers in separate Make processes. Each depends on phony bootstrap-bindings (Makefile lines 56-77). That repeats npm ci and uv sync four times on the same runner after generation. No manifest changes occur between calls.

Keep one bootstrap before test-bindings. Give the subsequent invocations an explicit way to reuse it in this job only, for example GNU make -o bootstrap-bindings test-diff (both seeds) and -o bootstrap-bindings test-consumers. Preserve standalone defaults, both seeds and fresh downstream package installs. Confirm the same test counts and consumer artifacts before adopting.

In this VM, copy only bindings/typescript/package{,-lock}.json into an empty directory, run npm ci once, then time five more npm ci invocations with Bash time. npm 11.19.1 warm real seconds were 0.364, 0.305, 0.331, 0.328, 0.314. Three avoided installs at the median save an estimated **0.984 execution seconds per bindings job**. This is a local component estimate, excluding queue time, uv, shell startup and any assumptions about hosted runners or parallel critical paths.

## Other checks

CI, deploy and release all specify concurrency and every job has a timeout. No single-job build flag was found. The workflows install Nix without a persistent workflow store cache. Cache restoration cost and hit rate are unknown, so no savings counted. The isolated nix build also tests packaging. Different diff seeds, clean publishing jobs and the deploy permission split serve separate purposes. No workflow, trigger or actions.lock change is needed for this report.
