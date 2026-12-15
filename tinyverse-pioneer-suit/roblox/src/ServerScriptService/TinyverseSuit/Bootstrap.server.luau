--!strict
-- Starts the Explorer Suit server systems.
require(script.Parent.AppearanceService).start()

-- Opt-in: builds a Suit Station at every Model/BasePart tagged "TV_SuitStationSpot".
-- Untagged places are unaffected, so this is safe to leave on.
require(script.Parent.SuitStation).autoPlace()
