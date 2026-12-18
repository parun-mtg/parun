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
    -- effects run as part of the same replacement, after it (CR 614.1a; Debt of
    -- Loyalty's "you gain control of that creature if it regenerates this way").
    Regenerate (Seq.Seq effect)
  | -- | CR 122.1c: "if this permanent would be destroyed as the result of an
    -- effect, instead remove a shield counter from it". Engine-minted from the
    -- counters (Parun.Engine.Projection.shieldOf), never authored -- the card that
    -- puts the counter on says nothing about the effect it creates, rule 122.1c
    -- does.
    --
    -- A different arm from Regenerate rather than a Regenerate with a rider, for
    -- the reason Parun.Types.Regenerability's comment already gives: CR 701.19c
    -- names regeneration shields specifically, so a destruction replacement that
    -- is NOT a regeneration must still apply to a destruction that can't be
    -- regenerated. It also does none of regeneration's own work -- no tap, no
    -- damage wipe, no removal from combat (CR 701.19a).
    --
    -- The rule's "as the result of an effect" is not in this constructor but in
    -- Parun.Engine.Replacement.admits, which reads the DESTRUCTION's own
    -- Parun.Types.DestructionCause: the restriction is on which events the effect
    -- applies to, exactly as CR 701.19c's is.
    RemoveShieldCounter
  | -- | CR 702.89a: "if enchanted permanent would be destroyed, instead remove
    -- all damage marked on it and destroy this Aura". Engine-minted from
    -- Parun.Types.Keyword's UmbraArmor onto the AURA (Parun.Engine.Keyword's
    -- mintedReplacementsFor), never authored.
    --
    -- The first arm that is not self-scoped: the two above replace their own
    -- source's destruction, where this one replaces the destruction of whatever
    -- its source is attached to. Parun.Engine.Replacement.scopes is where that
    -- difference lives, so the Aura stays the row's source and CR 616.1's choice
    -- between two umbra armors is a choice between two candidates.
    --
    -- Does none of regeneration's other work (CR 701.19a): rule 702.89a removes
    -- the damage and stops, so the permanent keeps its tap state and its place
    -- in combat. It states no restriction on which destructions it reaches
    -- either, so Parun.Engine.Replacement.admits refuses it neither cause nor an
    -- unregeneratable destruction.
    UmbraArmor
  | -- | CR 614.1a / 701.69a: "remove all damage marked on it instead" (Pyramids),
    -- first removing every counter of the kind given (Dr. McCoy, Surly Surgeon).
    -- Not a regeneration, so CR 701.19c does not bar it.
    Heal (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 614.1a: "instead [do something]" (Crackling Emergence).
    RunEffects (Seq.Seq effect)
  deriving (Eq, Ord, Show)
