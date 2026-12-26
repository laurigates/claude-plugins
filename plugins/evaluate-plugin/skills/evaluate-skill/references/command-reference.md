# evaluate-skill: command and flag reference

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Inspect skill eval setup | `bash plugins/evaluate-plugin/scripts/inspect_eval.sh --plugin <plugin> --skill <skill>` |
| Print evals JSON | `bash plugins/evaluate-plugin/scripts/inspect_eval.sh --plugin <plugin> --skill <skill> --print-evals` |
| Prepare a run directory | `bash plugins/evaluate-plugin/scripts/prepare_run.sh --skill-dir plugins/<plugin>/skills/<skill> --eval-id <id> --run <N>` |
| Aggregate results | `bash plugins/evaluate-plugin/scripts/aggregate_benchmark.sh <plugin>` |
| One headless rollout | `bash plugins/evaluate-plugin/scripts/rollout_headless.sh --run-dir <d> --workdir <tmp> --prompt-file <f> --plugin-dir <plugin> --max-budget-usd 0.25` |
| Trigger-eval plan + cost | `python3 plugins/evaluate-plugin/scripts/run_trigger_evals.py --skill-dir plugins/<plugin>/skills/<skill> --dry-run` |

## Quick Reference

| Flag | Description |
|------|-------------|
| `--create-evals` | Generate eval cases from SKILL.md analysis |
| `--runs N` | Number of runs per eval case (default: 1) |
| `--baseline` | Run without skill for comparison |
| `--harness subagent` | In-session subagent rollouts, for a machine where `claude -p` cannot run (default: `headless`, real `claude -p` children with the plugin loaded) |
| `--triggers` / `--triggers-only` | Also / only run the `triggers` block's routing evals |
