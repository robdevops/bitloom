# Decisions log

Design choices made without asking, so each can be reviewed and reversed. Newest stage last.

## Stage 2: level generators

- **The generators are the source for gates, power and memory levels.** They now live in `tools/levelgen/` and `tools/levelgen/check.sh` (run by `tools/stress.sh`) fails if a level file differs from what its generator writes. To change a level, edit the generator and re-run it. Reverse: delete `tools/levelgen/` and the check line in `tools/stress.sh`; the JSON files stand on their own.
- **The level files were re-written in one format** (stars on several lines). Their content is unchanged.
- Coding levels (`levels/data`, `levels/logic`) are still hand-written JSON.
