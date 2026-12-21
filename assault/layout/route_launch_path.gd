@tool
class_name RouteLaunchPath
extends LayoutPath
## A route a launcher action sends its launched ships on (carrier hangar drones, tender drones), drawn as a child of the
## launcher's `LayoutSpawn` (Phase 15 t7, plan §2.8). Compiled to an `EnemyRoute` whose points are **relative to the launch
## point** (point 0 moved to (0, 0)) and stored in the entry's `launch_routes` under this node's name; a cue names it by that
## name in its params (e.g. `{ "hangar": "port", "route": "PortDrones" }`), and the action reads it with
## `RouteActions.launch_route()`. Its own `RouteStopMarker` / `RouteCueMarker` children are its stops and cues.
