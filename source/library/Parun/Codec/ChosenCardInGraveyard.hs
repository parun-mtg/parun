{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenCardInGraveyard where

import qualified Data.Set as Set
import qualified Parun.Codec.Chooser as Chooser
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.HowMany as HowMany
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TotalCap as TotalCap
import qualified Parun.Codec.ZoneScope as ZoneScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.HowMany as HowMany

-- | A bare object keyed by the record's field names, replacing the three-element
-- array this payload used to be (#1464).
--
-- @count@ is defaulted rather than required, so the printed singular writes no
-- key, and @differentIn@ is elided rather than written empty.
codec :: Codec.Codec ChosenCardInGraveyard.ChosenCardInGraveyard
codec = Fields.object $ do
  chooser <- Fields.required "chooser" Chooser.codec ChosenCardInGraveyard.chooser
  players <- Fields.required "players" ZoneScope.codec ChosenCardInGraveyard.players
  filter_ <- Fields.required "filter" (Filter.codec Keyword.codec) ChosenCardInGraveyard.filter
  count <- Fields.defaulted "count" HowMany.one HowMany.codec ChosenCardInGraveyard.count
  total <- Fields.defaulted "total" Nothing (Common.maybe TotalCap.codec) ChosenCardInGraveyard.total
  differentIn <- Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) ChosenCardInGraveyard.differentIn
  pure
    ChosenCardInGraveyard.MkChosenCardInGraveyard
      { ChosenCardInGraveyard.chooser = chooser,
        ChosenCardInGraveyard.players = players,
        ChosenCardInGraveyard.filter = filter_,
        ChosenCardInGraveyard.count = count,
        ChosenCardInGraveyard.total = total,
        ChosenCardInGraveyard.differentIn = differentIn
      }
