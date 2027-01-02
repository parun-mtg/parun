{-# LANGUAGE Safe #-}

module Parun.Codec.TextWord where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord

-- | The word alone, tagged as Parun.Codec.Color, Parun.Codec.Subtype or
-- Parun.Codec.CardType would tag it: CR 105.1's colour words, CR 205.3's subtypes
-- and CR 205.2a's card types share no spelling, so the tag says which family
-- without a wrapper, and a land type written before colour words were swappable
-- decodes unchanged. Two subtypes in no such list are spelled apart from the
-- word they share for that reason: UnlistedSubtype.DungeonType (Dungeon Master)
-- and LocusCreature (Swarm of Locus). The colour words are CR 105.1's five: gold
-- is no such word (CR 612.2), and would share Gold's spelling.
codec :: Codec.Codec TextWord.TextWord
codec =
  Arm.taggedWith
    (Common.nullary . tagOf)
    ( fmap (\c -> Arm.nullary (show c) (TextWord.ColorWord c)) Color.five
        <> fmap (\s -> Arm.nullary (Subtype.name s) (TextWord.SubtypeWord s)) Subtype.every
        <> fmap (\t -> Arm.nullary (show t) (TextWord.CardTypeWord t)) [minBound :: CardType.CardType ..]
    )

tagOf :: TextWord.TextWord -> String
tagOf word = case word of
  TextWord.ColorWord c -> show c
  TextWord.SubtypeWord s -> Subtype.name s
  TextWord.CardTypeWord t -> show t
