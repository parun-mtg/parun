{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.TappedForMana where

import qualified Data.Data as Data
import qualified Data.Set as Set
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 106.12a's event: which permanent was tapped for mana, and which types of
-- mana that activation produced. The payload of Parun.Types.GameEvent's arm of
-- the same name.
--
-- The TYPES are here because CR 106.12a's second half asks for them -- "or is
-- tapped for mana of a specified type ... triggers whenever such a mana ability
-- resolves and produces ... the specified type of mana" -- and nothing on the
-- board can answer for them afterwards: the mana is a Parun.Types.ManaUnit in
-- some pool, carrying no reference to the source that made it, and it may
-- already have been spent.
--
-- A SET and not the yield's own list: the rule asks which types were produced,
-- so Sol Ring's "{T}: Add {C}{C}" is answered by the one type it made, and the
-- amount is nothing CR 106.12a's trigger reads. CR 106.12b's replacement is the
-- rule that reads an amount ("tapped for mana of a specific type and/or
-- amount"), and it is a different sentence about a different kind of effect.
--
-- The SNAPSHOT is the permanent as the activation began, for the types' reason:
-- "each player who tapped a land for mana this turn" (Desolation) asks whether
-- it was a land when it was tapped, and a cost such as Crystal Vein's sacrifice
-- may already have removed it (CR 608.2i's posture).
data TappedForMana = MkTappedForMana
  { permanent :: ObjectId.ObjectId,
    mana :: Set.Set ManaType.ManaType,
    -- | The player who tapped it: the mana ability's controller (CR 113.8), who
    -- differs from the permanent's where an effect lets another player tap it
    -- (Piracy).
    player :: PlayerId.PlayerId,
    snapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Data.Data, Eq, Ord, Show)
