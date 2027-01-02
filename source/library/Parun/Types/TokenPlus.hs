{-# LANGUAGE Safe #-}

module Parun.Types.TokenPlus where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TokenKinds as TokenKinds

-- | CR 614.1a: what Parun.Types.TokenR's `plus` puts into the same creation
-- event, beside the matched tokens or in their place.
data TokenPlus card effect
  = -- | One more token for the whole event (Queen Allenal of Ruadach).
    One card
  | -- | One more per matched token (Chatterfang, Squirrel General).
    ThatMany card
  | -- | The matched tokens' lots become these cards' (Draconic Visitor).
    Instead (TokenKinds.TokenKinds card)
  | -- | CR 707.2: Instead, over a copy of the permanent this names in place of a written card.
    InsteadCopies (Filter.Filter Keyword.Keyword)
  | -- | CR 614.1a: run these for each matched token past that many its creator has created this turn.
    RunEffects Natural.Natural (Seq.Seq effect)
  deriving (Eq, Ord, Show)
