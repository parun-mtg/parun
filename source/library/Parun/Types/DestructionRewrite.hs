{-# LANGUAGE Safe #-}

module Parun.Types.DestructionRewrite where

import qualified Data.Sequence as Seq
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.8 / 701.19: how a replacement rewrites a would-be-destroyed event.
-- Under every arm the destruction itself does not happen, so nothing downstream
-- of it (a put-into-graveyard, and therefore Rest in Peace) ever runs.
--
-- Parametric in the EFFECT for RunEffects, Parun.Types.DamageRewrite's reason.
data DestructionRewrite effect
  = -- | CR 701.19a / 701.19b: regeneration, both forms -- the two spell out the
    -- same three instructions, and what parts them is whether the row is a
    -- resolution's Uses.Once shield or a permanent's static ability. The
    -- effects run as part of the modified event, after it (CR 614.6; Debt of
    -- Loyalty's "you gain control of that creature if it regenerates this way").
    Regenerate (Seq.Seq effect)
  | -- | CR 122.1c: "if this permanent would be destroyed as the result of an
    -- effect, instead remove a shield counter from it". Engine-minted from the
    -- counters (Parun.Engine.Projection.shieldOf), never authored.
    --
    -- Not Regenerate: it must still apply to a destruction that can't be
    -- regenerated (CR 701.19c), and it does none of regeneration's own work (CR
    -- 701.19a). "As the result of an effect" is
    -- Parun.Engine.Replacement.admits', off Parun.Types.DestructionCause.
    RemoveShieldCounter
  | -- | CR 702.89a. Engine-minted from Parun.Types.Keyword's UmbraArmor onto
    -- the AURA (Parun.Engine.Keyword's mintedReplacementsFor), never authored.
    --
    -- Replaces the destruction of whatever its source is attached to
    -- (Parun.Engine.Replacement.scopes), so the Aura stays the row's source and
    -- CR 616.1's choice between two umbra armors is between two candidates.
    --
    -- Unlike regeneration (CR 701.19a), the permanent keeps its tap state and
    -- its place in combat, and an unregeneratable destruction is replaced too.
    UmbraArmor
  | -- | CR 614.1a / 701.69a: "remove all damage marked on it instead" (Pyramids),
    -- first removing every counter of the kind given (Dr. McCoy, Surly Surgeon).
    -- Not a regeneration, so CR 701.19c does not bar it.
    Heal (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 614.1a: "instead [do something]" (Crackling Emergence).
    RunEffects (Seq.Seq effect)
  deriving (Eq, Ord, Show)
