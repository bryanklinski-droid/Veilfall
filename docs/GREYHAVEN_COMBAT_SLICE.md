# Greyhaven prologue and combat regression checks

Greyhaven Outskirts is the enemy-free prologue. Start on the old north road, read the sign for all four road directions, meet Elara just east of the crossroads, and follow the eastern lanterns to survey the ruined chapel. The wayside well and travellers’ shelter are optional places to examine. The two exploration chests still work.

Older saves keep their inventory, earned rewards and completed-event history. An unfinished road goblin, forest wolf or ruin bandit encounter is cleared when the old save returns to Greyhaven; the old notice-board bounty is no longer offered.

## Verify

- Run `sh tests/manual/run_greyhaven_flow.sh` with Godot 4.7. It isolates saves, tests New Game and Continue, all four movement keys, chest one-time rewards, menu gating, recruiting Elara, nearby prompts, all four prologue points of interest, and the persisted chapel survey. It also loads a simulated legacy save and checks that no enemies enter the prologue.
- This runner adds one goblin **only in the test** to cover defeat, retry, victory and battle rewards in the real battle scene. The shipping world does not instantiate a battle marker.
- Run `godot --headless --path . --scene res://tests/manual/greyhaven_battle_smoke_test.tscn` for the isolated battle mechanics smoke test.
