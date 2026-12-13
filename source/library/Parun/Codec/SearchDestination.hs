{-# LANGUAGE Safe #-}

module Parun.Codec.SearchDestination where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.SearchDestination as SearchDestination

-- | Externally tagged ('Arm.keyed'), so every arm but one stays its bare tag.
-- 'SearchDestination.Top' writes two tags, as
-- Parun.Codec.LibraryPlacement's 'EndChosenBy' does: @Top@ for the top, the
-- spelling every card wrote before a depth could be named, and @Beneath@
-- carrying the depth.
codec :: Codec.Codec SearchDestination.SearchDestination
codec =
  Arm.keyed
    tagOf
    [ Arm.nullary "Battlefield" SearchDestination.Battlefield,
      Arm.nullary "BattlefieldTapped" SearchDestination.BattlefieldTapped,
      Arm.nullary "RevealThenHand" SearchDestination.RevealThenHand,
      Arm.nullary "Exile" SearchDestination.Exile,
      Arm.nullary "BattlefieldAttachedOrHand" SearchDestination.BattlefieldAttachedOrHand,
      Arm.nullary "BattlefieldAttached" SearchDestination.BattlefieldAttached,
      Arm.nullary "Reveal" SearchDestination.Reveal,
      Arm.nullary "Stay" SearchDestination.Stay,
      Arm.nullary "RevealThenTop" SearchDestination.RevealThenTop,
      Arm.nullary "Top" (SearchDestination.Top 0),
      Arm.payload "Beneath" Common.natural SearchDestination.Top (\x -> case x of SearchDestination.Top y -> Just y; _ -> Nothing),
      Arm.nullary "Hand" SearchDestination.Hand
    ]

tagOf :: SearchDestination.SearchDestination -> String
tagOf x = case x of
  SearchDestination.Battlefield -> "Battlefield"
  SearchDestination.BattlefieldTapped -> "BattlefieldTapped"
  SearchDestination.RevealThenHand -> "RevealThenHand"
  SearchDestination.Exile -> "Exile"
  SearchDestination.BattlefieldAttachedOrHand -> "BattlefieldAttachedOrHand"
  SearchDestination.BattlefieldAttached -> "BattlefieldAttached"
  SearchDestination.Reveal -> "Reveal"
  SearchDestination.Stay -> "Stay"
  SearchDestination.RevealThenTop -> "RevealThenTop"
  SearchDestination.Top 0 -> "Top"
  SearchDestination.Top _ -> "Beneath"
  SearchDestination.Hand -> "Hand"
