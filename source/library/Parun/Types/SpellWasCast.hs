{-# LANGUAGE Safe #-}

module Parun.Types.SpellWasCast where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Zone as Zone

-- | CR 601.2i: a spell became cast.

-- `characteristics` are as of the cast: the stack object is gone when a later
-- count reads them (CR 608.2i).
data SpellWasCast = MkSpellWasCast
  { player :: PlayerId.PlayerId,
    spell :: ObjectId.ObjectId,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 601.2b: its colors as announced, before later costs or mana abilities could change them.
    announcedColors :: Set.Set Color.Color,
    -- | CR 601.2a: the zone it was cast from; Nothing for none (CR 400.11) or a card not found.
    zone :: Maybe Zone.Zone,
    -- | CR 400.1: whose hand, library or graveyard `zone` was.
    pileOf :: Maybe PlayerId.PlayerId,
    -- | CR 601.2b: the keyword whose cost it was cast for.
    castUsing :: Maybe Keyword.Keyword,
    -- | CR 601.2b: the additional costs announced for it.
    paidCosts :: Map.Map Keyword.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural),
    -- | CR 611.3a: the failed "as long as" clauses of abilities `characteristics` carries unasked.
    lapsedGrants :: Set.Set Condition.Condition,
    -- | CR 607.2a: the card's link to the object that exiled it.
    exiledWith :: Maybe ExileLink.ExileLink,
    -- | CR 601.2c: its object targets as they stood when announced.
    targets :: [ObjectSnapshot.ObjectSnapshot],
    -- | CR 601.3: the object whose CastFromZone permission it was cast under (CR 607.2h).
    permission :: Maybe ObjectId.ObjectId,
    -- | CR 601.2h: the mana spent to cast it.
    manaSpent :: Mana.Mana,
    -- | CR 708.4: it was cast face down, a status `characteristics` doesn't hold (CR 110.5a).
    faceDown :: Bool,
    -- | CR 601.2h: the permanents sacrificed to pay for it, by battlefield id.
    sacrificed :: Set.Set ObjectId.ObjectId,
    -- | CR 118.8 / 903.8: an additional cost was paid for it, mandatory or optional; no increase is one.
    additionalCost :: Bool
  }
  deriving (Eq, Ord, Show)
