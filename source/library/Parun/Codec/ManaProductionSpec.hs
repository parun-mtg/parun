{-# LANGUAGE Safe #-}

module Parun.Codec.ManaProductionSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaProduction as ManaProduction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.CostSymbols as CostSymbols
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaProduction" $ do
  Spec.it s "OfType" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.OfType (ManaType.Colored Color.Green))
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Green\"}} "
  Spec.it s "OneOf" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.OneOf (ManaAmong.MkManaAmong (Set.fromList [ManaType.Colored Color.Red, ManaType.Colored Color.Green]) ColorSpread.OneColor))
      " {\"type\":\"OneOf\",\"value\":{\"types\":[{\"type\":\"Colored\",\"value\":\"Red\"},{\"type\":\"Colored\",\"value\":\"Green\"}]}} "
  Spec.it s "AnyColor" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.AnyColor ColorSpread.OneColor)
      " {\"type\":\"AnyColor\"} "
  Spec.it s "AnyColor in any combination" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.AnyColor ColorSpread.AnyCombination)
      " {\"type\":\"AnyColor\",\"value\":\"AnyCombination\"} "
  Spec.it s "Chosen" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      ManaProduction.Chosen
      " {\"type\":\"Chosen\"} "
  Spec.it s "SnowSymbol" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      ManaProduction.SnowSymbol
      " {\"type\":\"SnowSymbol\"} "
  Spec.it s "Noted whole" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.Noted Nothing)
      " {\"type\":\"Noted\"} "
  Spec.it s "Noted one of a type" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.Noted (Just ColorSpread.OneColor))
      " {\"type\":\"Noted\",\"value\":\"OneColor\"} "
  Spec.it s "CouldProduce" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.CouldProduce (CouldProduce.MkCouldProduce (Filter.HasCardType CardType.Land) ManaFilter.Any))
      " {\"type\":\"CouldProduce\",\"value\":{\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"types\":{\"type\":\"Any\"}}} "
  Spec.it s "Pooled" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.Pooled (ManaCount.MkManaCount (PlayerRef.Relative PlayerRelation.You) ManaFilter.Any))
      " {\"type\":\"Pooled\",\"value\":{\"filter\":{\"type\":\"Any\"},\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "ColorAmong" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.ColorAmong (ColorAmong.MkColorAmong (Filter.HasCardType CardType.Land) (Just ColorSpread.OneColor)))
      " {\"type\":\"ColorAmong\",\"value\":{\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"spread\":\"OneColor\"}} "
  Spec.it s "ManaCostOf" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.ManaCostOf (ManaCostOf.MkManaCostOf (Filter.HasCardType CardType.Land) CostSymbols.ColoredSymbols))
      " {\"type\":\"ManaCostOf\",\"value\":{\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"symbols\":\"ColoredSymbols\"}} "
  Spec.it s "ProducedByTapped" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      ManaProduction.ProducedByTapped
      " {\"type\":\"ProducedByTapped\"} "
  Spec.it s "InCommanderIdentity" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      ManaProduction.InCommanderIdentity
      " {\"type\":\"InCommanderIdentity\"} "
  Spec.it s "Circled" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      ManaProduction.Circled
      " {\"type\":\"Circled\"} "
  Spec.it s "NotedColors, one colour" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.NotedColors (NoteList.MkNoteList (CardName.MkCardName (Text.pack "Paliano, the High City")) NotePeriod.Draft) ColorSpread.OneColor)
      " {\"type\":\"NotedColors\",\"value\":{\"list\":{\"card\":\"Paliano, the High City\"}}} "
  Spec.it s "NotedColors, in any combination" $
    CommonSpec.assertCodec
      s
      ManaProduction.codec
      (ManaProduction.NotedColors (NoteList.MkNoteList (CardName.MkCardName (Text.pack "guild")) NotePeriod.Game) ColorSpread.AnyCombination)
      " {\"type\":\"NotedColors\",\"value\":{\"list\":{\"card\":\"guild\",\"during\":\"Game\"},\"spread\":\"AnyCombination\"}} "
