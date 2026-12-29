{-# LANGUAGE Safe #-}

module Parun.Types.SpecialAction where

import qualified Data.Sequence as Seq
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword

-- | CR 116.2: a special action a face's printed text grants -- something a
-- player may do with priority that does not use the stack. WHICH player is the
-- constructor's own question: CR 116.2e's is the card's holder; an ignore's is
-- whoever its printed sentence names, CR 116.2d saying only "a player".
--
-- Named for the OPERATION and never for the card. CR 116.2e is one card by name,
-- but the engine must not learn that name: Parun.Engine.Action reads this
-- permission off the card data and Parun.Types.Action carries the rulebook's own
-- vocabulary, so neither half cases on an identity.
--
-- The carrier for the rows of CR 116.2 a card grants IN PROSE. The rules grant
-- CR 116.2a's land play to every player, so it needs no printed permission; CR
-- 116.2f, CR 116.2g, CR 116.2h and CR 116.2k are granted by KEYWORDS (suspend,
-- companion, foretell, plot), so they belong to Parun.Types.Keyword rather than
-- here; and CR 116.2c's permission is created by a
-- RESOLUTION rather than printed, so it rides the stored effect it ends (Parun.Types.Expiry's WhenPaid)
-- or its own stored row (Parun.Types.LaterPayment) rather than a face's text; see #875.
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
