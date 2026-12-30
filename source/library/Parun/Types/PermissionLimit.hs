{-# LANGUAGE Safe #-}

module Parun.Types.PermissionLimit where

-- | CR 601.3: how often a permission an effect grants may be used.
--
-- Also the budget on a CR 706.2 die-roll modifier (Parun.Types.ModifiedRoll)
-- and on a CR 118.9 grant (Parun.Types.FreeCast).
data PermissionLimit
  = -- | No printed budget: the permission applies whenever it otherwise would.
    Unlimited
  | -- | "Once each turn": one use per turn, reset at the turn handoff.
    --
    -- Keyed by the granting object and the acquisition that brought it, so the
    -- budget survives a change of control
    -- (docs/decisions/whether-a-once-each-turn-permission-is-fresh-for-a-new-controller.md).
    OnceEachTurn
  | -- | "Once during each of your turns": OnceEachTurn, and only on your own turns.
    OnceEachOfYourTurns
  | -- | CR 611.2a: one use for as long as the effect granting the permission lasts.
    --
    -- The memory is the stored row, dropped with its use, so two resolutions
    -- budget a play each
    -- (data/scenarios/raphael-most-attitude-attacking-twice-in-a-turn-plays-two-of-his-cards.json).
    -- A static ability's permission or a die-roll modifier has no row, so no
    -- use; Parun.EffectLintSpec's "no card writes OncePerEffect" keeps cards
    -- from writing one.
    OncePerEffect
  deriving (Bounded, Enum, Eq, Ord, Show)
