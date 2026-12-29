{-# LANGUAGE Safe #-}

module Parun.Types.MeldSource where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 701.42a: what is behind a melded permanent: the printing the combined
-- back face was interned as, plus the cards representing it, each with its own
-- identity (CR 108.3).
--
-- The RESULT is the object's only characteristics (CR 713.5c), so every
-- characteristic read resolves through it and needs to know nothing about meld.
-- The melding ability carries that face inline and interns it; nothing here
-- enforces that it is a combined back face.
--
-- The COMPONENTS are for the rules that look past those characteristics: CR
-- 202.3c's mana value, CR 713.8's departure and CR 701.27h's exclusion from
-- being a transformed permanent. Parun.Engine.Game's componentsOf is the shared
-- reader, for CR 731.3's merged permanents too.
data MeldSource = MkMeldSource
  { result :: PrintingId.PrintingId,
    components :: NonEmpty.NonEmpty ComponentCard.ComponentCard
  }
  deriving (Eq, Ord, Show)
