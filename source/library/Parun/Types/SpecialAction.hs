{-# LANGUAGE Safe #-}

module Parun.Types.SpecialAction where

import qualified Data.Sequence as Seq
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword

-- | CR 116.2: a special action a face's printed text grants, something a player
-- may do with priority that does not use the stack. Named for the operation and
-- never for the card, so the engine cases on no identity.
--
-- The carrier for the rows of CR 116.2 a card grants in prose. CR 116.2a's land
-- play is every player's; CR 116.2f, 116.2g, 116.2h and 116.2k are granted by
-- keywords; and CR 116.2c's permission is created by a resolution, so it rides
-- the stored effect it ends (Parun.Types.Expiry's WhenPaid) or its own stored
-- row (Parun.Types.LaterPayment); see #875.
--
-- Parametric in the effect for Parun.Types.LaterPayment's reason.
data SpecialAction effect
  = -- | CR 116.2e: "You may discard this card any time you could cast an
    -- instant." Circling Vultures is the card the rule names.
    --
    -- The timing is NOT carried, because CR 116.2e's own last sentence overrides
    -- the printed wording: "a player can take such an action any time they have
    -- priority". So the permission is unconditional and nothing reads casting
    -- timing to offer it.
    DiscardThisAnyTime
  | -- | CR 116.2d: ignore the effect from a static ability until end of turn
    -- (Leonin Arbiter's "any player may pay {2} for that player to ignore this
    -- effect until end of turn"), at this cost.
    --
    -- WHICH effect is named by an AbilityName, matched against
    -- PlayerStaticAbility.name, AffectedUnless.name or
    -- ActivationProhibition.name on the same face, and may reach SEVERAL rows:
    -- Damping Engine's one sentence declares two abilities carrying its name,
    -- so one payment covers both. Parun.AbilitySlotLintSpec joins the two
    -- sides.
    --
    -- The DURATION is not carried, every printing saying "until end of turn".
    -- Nor is WHO may take it: the players the ability is AFFECTING, or the
    -- controller of what it restricts (Volrath's Curse), which
    -- Parun.Engine.Ignore.canIgnore derives.
    --
    -- The COST never goes through CR 601.2f: a special action is neither a cast
    -- nor an activation.
    IgnoreThisUntilEndOfTurn AbilityName.AbilityName (Cost.Cost Keyword.Keyword)
  | -- | CR 307.5: "any time you could cast a sorcery, you may" do these
    -- effects, without the stack -- a special action by Talon Gates' ruling,
    -- though CR 116.2 lists no such row. "You" is the granting object's
    -- controller (Parun.Engine.Action.sorcerySpeedGrants).
    PerformAsASorcery (Seq.Seq effect)
  deriving (Eq, Ord, Show)
