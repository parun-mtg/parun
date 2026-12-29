{-# LANGUAGE Safe #-}

module Parun.Types.PermissionLimit where

-- | CR 601.3: how often a permission an effect grants may be used. Carried by
-- the permission itself (Parun.Types.CastFromZone.limit), because the rules
-- supply no default budget.
--
-- Also the budget on a CR 706.2 die-roll modifier (Parun.Types.ModifiedRoll's
-- `limit`) and on a CR 118.9 grant (Parun.Types.FreeCast's `limit`).
data PermissionLimit
  = -- | No printed budget: the permission applies whenever it otherwise would
    -- (Future Sight, Garruk's Horde, Yawgmoth's Will).
    Unlimited
  | -- | "Once each turn": one use per turn, reset at the turn handoff
    -- (Parun.Engine.Engine.beginTurnOf), which is the whole of "each turn". The
    -- memory is Parun.Types.TurnRegisters.castPermissionsUsedThisTurn, keyed by the
    -- object granting the permission and the acquisition that brought it, so the
    -- budget survives a change of control
    -- (docs/decisions/whether-a-once-each-turn-permission-is-fresh-for-a-new-controller.md).
    OnceEachTurn
  | -- | "Once during each of your turns" (Serra Paragon): OnceEachTurn, and only on your own turns.
    OnceEachOfYourTurns
  | -- | CR 611.2a: one use for as long as the effect granting the permission
    -- lasts (Raphael, Most Attitude).
    --
    -- The memory is the stored row, dropped with its use, so two resolutions
    -- budget a play each:
    -- data/scenarios/raphael-most-attitude-attacking-twice-in-a-turn-plays-two-of-his-cards.json
    -- proves it. A static ability's permission and a die-roll modifier are no
    -- stored row and so have no use under this budget; Parun.EffectLintSpec's
    -- "no card writes OncePerEffect where no stored row carries it" keeps a
    -- card from writing one.
    OncePerEffect
  deriving (Bounded, Enum, Eq, Ord, Show)
