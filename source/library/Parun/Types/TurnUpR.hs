{-# LANGUAGE Safe #-}

module Parun.Types.TurnUpR where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite

-- | The payload of Parun.Types.ReplacementEffect's TurnUpR arm: which
-- permanents being turned face up are intercepted (CR 614.1e), and how the
-- turning-over is rewritten.
data TurnUpR ability effect = MkTurnUpR
  { matching :: Filter.Filter Keyword.Keyword,
    -- | CR 708.7: WHICH procedure the row is conditional on, or Nothing for
    -- every road up. A RULE's condition and never a card's: CR 702.37b's
    -- megamorph counter needs the megamorph cost PAID, so
    -- Parun.Engine.Keyword.mintedReplacementsFor mints Just Morph here,
    -- refusing CR 701.40c's mana cost and an Effect.TurnFaceUp.
    --
    -- ON THE ROW rather than on the rewrite, because a card's own "as this
    -- creature is turned face up" clause carries no such condition: Bubble
    -- Smuggler's counters land off CR 702.168d's disguise procedure (see #987).
    --
    -- ENGINE-BAKED: the codec accepts it so a minted row round-trips, and
    -- Parun.CardSpec holds that no printing authors one.
    requiring :: Maybe TurnUpProcedure.TurnUpProcedure,
    -- | WHICH cost that procedure must have paid, or Nothing for any: CR
    -- 702.37b's "its MEGAMORPH cost", where CR 702.37e's procedure may pay a
    -- plain morph cost instead. Engine-baked, `requiring`'s posture.
    paying :: Maybe (Cost.Cost Keyword.Keyword),
    rewrite :: TurnUpRewrite.TurnUpRewrite ability effect
  }
  deriving (Eq, Ord, Show)
