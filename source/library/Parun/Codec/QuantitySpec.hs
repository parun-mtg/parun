{-# LANGUAGE Safe #-}

module Parun.Codec.QuantitySpec where

import qualified Data.Either as Either
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AtMost as AtMost
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.BlockCompany as BlockCompany
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatPart as CombatPart
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CompletedDungeon as CompletedDungeon
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageExtent as DamageExtent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Exponentiation as Exponentiation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LetterCount as LetterCount
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.NameStickerTest as NameStickerTest
import qualified Parun.Types.NoteFold as NoteFold
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod
import qualified Parun.Types.NoteReading as NoteReading
import qualified Parun.Types.NoteTally as NoteTally
import qualified Parun.Types.ObjectDamage as ObjectDamage
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.SquareRoot as SquareRoot
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnTrait as TurnTrait
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.VotesReceived as VotesReceived
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Quantity" $ do
  Spec.it s "LifeGainsThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied TurnTally.LifeGains (PlayerRef.Relative PlayerRelation.AnyPlayer))
      " {\"type\":\"LifeGainsThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}} "
  Spec.it s "PlanarDieRollsThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied TurnTally.PlanarDieRolls (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PlanarDieRollsThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "DiceRolledThisTurn of any result" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.DiceRolled Nothing) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"DiceRolledThisTurn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "DiceRolledThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.DiceRolled (Just (Comparison.AtLeast, 6))) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"DiceRolledThisTurn\",\"value\":{\"comparison\":\"AtLeast\",\"result\":6,\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "AttractionsVisitedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied TurnTally.AttractionsVisited (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"AttractionsVisitedThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "ComponentsNamed (S.N.O.T.)" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ComponentsNamed (CardName.MkCardName (Text.pack "S.N.O.T.")))
      " {\"type\":\"ComponentsNamed\",\"value\":\"S.N.O.T.\"} "
  Spec.it s "LettersInName counts one letter" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LettersInName (Just (Text.pack "T")))
      " {\"type\":\"LettersInName\",\"value\":\"T\"} "
  Spec.it s "LettersInName counts the chosen letter" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LettersInName Nothing)
      " {\"type\":\"LettersInName\"} "
  Spec.it s "Literal" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Literal 5)
      " {\"type\":\"Literal\",\"value\":5} "
  -- CR 202.3 / 208.1: the measure on the wire as Parun.Types.Filter's Measures
  -- writes it.
  Spec.it s "Measure" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Measure Measure.ManaValue)
      " {\"type\":\"Measure\",\"value\":\"ManaValue\"} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Measure Measure.Power)
      " {\"type\":\"Measure\",\"value\":\"Power\"} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Measure Measure.Toughness)
      " {\"type\":\"Measure\",\"value\":\"Toughness\"} "
  -- Alchemy's intensity, a nullary leaf.
  Spec.it s "Intensity" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.Intensity
      " {\"type\":\"Intensity\"} "
  Spec.it s "ManaSymbolCount" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ManaSymbolCount (ManaSymbolKind.ColoredSymbol (Just Color.Blue)))
      " {\"type\":\"ManaSymbolCount\",\"value\":{\"type\":\"ColoredSymbol\",\"value\":\"Blue\"}} "
  Spec.it s "GenericMana" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.GenericMana
      " {\"type\":\"GenericMana\"} "
  -- A number an earlier effect of the same resolution bound into a slot. Unlike
  -- X it carries the slot name on the wire, nested under Plus here since
  -- composition is where a recursive decoder loses a payload.
  Spec.it s "InSlot, bare and nested" $ do
    let slot = SlotName.MkSlotName (Text.pack "destroyed")
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.InSlot slot)
      " {\"type\":\"InSlot\",\"value\":\"destroyed\"} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) (Quantity.InSlot slot))))
      " {\"type\":\"Plus\",\"value\":{\"left\":{\"type\":\"Literal\",\"value\":1},\"right\":{\"type\":\"InSlot\",\"value\":\"destroyed\"}}} "
  -- CR 601.2d's part of a divided slot, InSlot's wire shape under its own tag.
  Spec.it s "Share" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Share (SlotName.MkSlotName (Text.pack "creatures")))
      " {\"type\":\"Share\",\"value\":\"creatures\"} "
  -- CR 701.4b's yes-or-no over the same slot name, whose wire shape is InSlot's
  -- and whose reading is not: this one asks whether the slot is bound at all.
  Spec.it s "WasBound" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasBound (SlotName.MkSlotName (Text.pack "thatBeheldObject")))
      " {\"type\":\"WasBound\",\"value\":\"thatBeheldObject\"} "
  Spec.it s "BoundCount" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.BoundCount (SlotName.MkSlotName (Text.pack "thoseAttackingCreatures")))
      " {\"type\":\"BoundCount\",\"value\":\"thoseAttackingCreatures\"} "
  Spec.it s "UniqueVowelsOnSticker" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.UniqueVowelsOnSticker (SlotName.MkSlotName (Text.pack "placed")))
      " {\"type\":\"UniqueVowelsOnSticker\",\"value\":\"placed\"} "
  Spec.it s "VotesReceived" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.VotesReceived (VotesReceived.MkVotesReceived (SlotName.MkSlotName (Text.pack "votes")) PlayerRef.Candidate))
      " {\"type\":\"VotesReceived\",\"value\":{\"slot\":\"votes\",\"player\":{\"type\":\"Candidate\"}}} "
  Spec.it s "LettersOnNameStickers" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LettersOnNameStickers (Text.pack "o"))
      " {\"type\":\"LettersOnNameStickers\",\"value\":\"o\"} "
  Spec.it s "NameStickers, every sticker" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.NameStickers NameStickerTest.AnyNameSticker)
      " {\"type\":\"NameStickers\",\"value\":{\"type\":\"AnyNameSticker\"}} "
  -- CR 123.6d (Fight the _____ Fight).
  Spec.it s "NameStickers, by letter count" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.NameStickers (NameStickerTest.WithLetterCount (LetterCount.MkLetterCount Comparison.AtLeast 8)))
      " {\"type\":\"NameStickers\",\"value\":{\"type\":\"WithLetterCount\",\"value\":{\"comparison\":\"AtLeast\",\"letters\":8}}} "
  -- CR 123.6d (_____ _____ Rocketship).
  Spec.it s "NameStickers, beginning with the chosen letter" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.NameStickers NameStickerTest.BeginningWithChosenLetter)
      " {\"type\":\"NameStickers\",\"value\":{\"type\":\"BeginningWithChosenLetter\"}} "
  -- CR 123.8a (Ambassador Blorpityblorpboop).
  Spec.it s "PowerOfStickers, a bare tag" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.PowerOfStickers
      " {\"type\":\"PowerOfStickers\"} "
  Spec.it s "ToughnessOfStickers, a bare tag" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.ToughnessOfStickers
      " {\"type\":\"ToughnessOfStickers\"} "
  Spec.it s "Star" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.Star
      " {\"type\":\"Star\"} "
  Spec.it s "Plus" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) Quantity.Star)))
      " {\"type\":\"Plus\",\"value\":{\"left\":{\"type\":\"Literal\",\"value\":1},\"right\":{\"type\":\"Star\"}}} "
  -- Toxic Deluge's -X on the wire: one whole Quantity under the tag, not a pair.
  -- The second case nests a NEGATIVE Literal under it -- the other way this type
  -- says a negative number -- so a decoder that folded the two into one could not
  -- round-trip it.
  Spec.it s "Negate, over a slot read and over a literal" $ do
    let slot = SlotName.MkSlotName (Text.pack "X")
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Negate (Quantity.InSlot slot)))
      " {\"type\":\"Negate\",\"value\":{\"type\":\"InSlot\",\"value\":\"X\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Negate (Quantity.Literal (-2))))
      " {\"type\":\"Negate\",\"value\":{\"type\":\"Literal\",\"value\":-2}} "
  -- Mathemagics' 2 to the X on the wire, tagged by Quantity.
  Spec.it s "Exponentiation" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Exponentiation (Exponentiation.MkExponentiation (Quantity.Literal 2) (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X"))))))
      " {\"type\":\"Exponentiation\",\"value\":{\"base\":{\"type\":\"Literal\",\"value\":2},\"exponent\":{\"type\":\"InSlot\",\"value\":\"X\"}}} "
  -- Xerex Squire's hypotenuse on the wire, tagged by Quantity.
  Spec.it s "SquareRoot" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.SquareRoot (SquareRoot.MkSquareRoot Rounding.Up (Quantity.Literal 2))))
      " {\"type\":\"SquareRoot\",\"value\":{\"rounding\":\"Up\",\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- Rush of Blood's floored X on the wire.
  Spec.it s "NonNegative, over a measure" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Measure Measure.Power)))
      " {\"type\":\"NonNegative\",\"value\":{\"type\":\"Measure\",\"value\":\"Power\"}} "
  -- Quantity.Count's arm is tagged here and nowhere else: Parun.Codec.Count
  -- writes a bare object, so a Count payload can never be double-tagged.
  Spec.it s "Count is tagged by Quantity, and the payload is Count's bare object" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      ( Quantity.Count
          ( Count.MkCount
              (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.AnyPlayer)))
              (Filter.And [])
              (Aggregation.Distinct DistinctOf.CardTypes)
          )
      )
      " {\"type\":\"Count\",\"value\":{\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}},\"filter\":{\"type\":\"And\",\"value\":[]},\"aggregation\":{\"type\":\"Distinct\",\"value\":\"CardTypes\"}}} "
  -- Greatest's payload is a whole Quantity rather than a nullary tag, so a
  -- per-member quantity that is itself a Count has to round-trip.
  Spec.it s "Greatest round-trips a nested Count payload" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      ( Quantity.Count
          ( Count.MkCount
              (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
              (Filter.And [])
              ( Aggregation.Greatest
                  ( Quantity.Count
                      ( Count.MkCount
                          (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.AnyPlayer)))
                          (Filter.And [])
                          (Aggregation.Distinct DistinctOf.CardTypes)
                      )
                  )
              )
          )
      )
      " {\"type\":\"Count\",\"value\":{\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Battlefield\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}},\"filter\":{\"type\":\"And\",\"value\":[]},\"aggregation\":{\"type\":\"Greatest\",\"value\":{\"type\":\"Count\",\"value\":{\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}},\"filter\":{\"type\":\"And\",\"value\":[]},\"aggregation\":{\"type\":\"Distinct\",\"value\":\"CardTypes\"}}}}}} "
  -- CR 119.1, with the PlayerRef on the wire saying whose. Serra Avatar's "your"
  -- is the Relative arm; the InSlot arm below is the one a recursive decoder
  -- could lose a payload through, so both are round-tripped.
  Spec.it s "LifeTotal, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"LifeTotal\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LifeTotal (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"LifeTotal\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 103.4, LifeTotal's wire shape: Resolute Archangel's "your".
  Spec.it s "StartingLifeTotal" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal (PlayerRef.Relative PlayerRelation.You) LifeStart.AsGameBegan))
      " {\"type\":\"StartingLifeTotal\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 500.1: Sengir, the Dark Baron's "that player's life total as the turn began".
  Spec.it s "StartingLifeTotal as the turn began" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) LifeStart.AsTurnBegan))
      " {\"type\":\"StartingLifeTotal\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"start\":\"AsTurnBegan\"}} "
  -- CR 103.2a, StartingLifeTotal's wire shape: Whtz, the Bibliophile's "you".
  Spec.it s "StartingDeckSize" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.StartingDeckSize (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"StartingDeckSize\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "MinimumDeckSize" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.MinimumDeckSize (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"MinimumDeckSize\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 726.1, with a PlayerRef and nothing else on the wire: the arm answers a
  -- 0/1 rather than carrying a number. Dawnglade Regent's "you're the monarch"
  -- is the Relative arm; the InSlot arm beside it is the one a recursive decoder
  -- could lose a payload through, so both are round-tripped, as LifeTotal's are.
  Spec.it s "IsMonarch, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) (PlayerRef.Relative PlayerRelation.You) CrownMoment.Now))
      " {\"type\":\"IsMonarch\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.HeadChef) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) CrownMoment.Now))
      " {\"type\":\"IsMonarch\",\"value\":{\"crown\":\"HeadChef\",\"player\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 500.1: Knights of the Black Rose's "you were the monarch as the turn began".
  Spec.it s "IsMonarch as the turn began" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) (PlayerRef.Relative PlayerRelation.You) CrownMoment.AsTurnBegan))
      " {\"type\":\"IsMonarch\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"moment\":\"AsTurnBegan\"}} "
  -- CR 702.131c / 702.195b, IsMonarch's 0/1 answer with the mark beside the
  -- reference. Both marks are round-tripped, since the tag that separates them
  -- rides the payload rather than the arm.
  Spec.it s "HasPlayerDesignation, both marks" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.HasPlayerDesignation (PlayerDesignationTally.MkPlayerDesignationTally (PlayerRef.Relative PlayerRelation.You) PlayerDesignation.CitysBlessing))
      " {\"type\":\"HasPlayerDesignation\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"designation\":\"CitysBlessing\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.HasPlayerDesignation (PlayerDesignationTally.MkPlayerDesignationTally (PlayerRef.Relative PlayerRelation.You) PlayerDesignation.EnduringStory))
      " {\"type\":\"HasPlayerDesignation\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"designation\":\"EnduringStory\"}} "
  Spec.it s "HasDaytime" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.HasDaytime Daytime.Night)
      " {\"type\":\"HasDaytime\",\"value\":\"Night\"} "
  -- CR 103.1, IsMonarch's shape and round-tripped the same two ways: Gemstone
  -- Caverns' gate is the Relative arm, and the InSlot arm beside it is the one a
  -- recursive decoder could lose a payload through.
  Spec.it s "PlayedWholePool" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayedWholePool (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PlayedWholePool\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "NamedOutsideTheGame" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.NamedOutsideTheGame (CardName.MkCardName (Text.pack "Cardboard Carapace")) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"NamedOutsideTheGame\",\"value\":{\"name\":\"Cardboard Carapace\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "IsStartingPlayer, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsStartingPlayer (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"IsStartingPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsStartingPlayer (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"IsStartingPlayer\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 102.1, the two arms above's shape and round-tripped the same two ways:
  -- Paladin Class' "during your turn" is the Relative arm, and the InSlot arm
  -- beside it is the one a recursive decoder could lose a payload through.
  Spec.it s "IsActivePlayer, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"IsActivePlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.IsActivePlayer (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"IsActivePlayer\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- Starting Town's "your first, second, or third turn of the game".
  Spec.it s "TurnsBegun" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"TurnsBegun\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- Lupine Harbingers' "turns you've begun since it was foretold".
  Spec.it s "TurnsBegunSinceForetold" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.BecameForetold (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"TurnsBegunSinceForetold\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- H.M.S. Bounty's "haven't begun an extra turn this game".
  Spec.it s "ExtraTurnsBegun" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"ExtraTurnsBegun\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "IsFirstTurnOfGame is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TurnIs TurnTrait.FirstOfGame)
      " {\"type\":\"IsFirstTurnOfGame\"} "
  Spec.it s "IsExtraTurn is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TurnIs TurnTrait.Extra)
      " {\"type\":\"IsExtraTurn\"} "
  -- CR 702.112b, CR 701.37b and CR 701.60b: WHICH designation is on the wire and
  -- nothing else, the object it is asked of riding the evaluation rather than a
  -- reference -- so this is Power's shape rather than IsMonarch's.
  Spec.it s "HasDesignation Renowned" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.HasDesignation Designation.Renowned)
      " {\"type\":\"HasDesignation\",\"value\":\"Renowned\"} "
  Spec.it s "HasDesignation Monstrous" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.HasDesignation Designation.Monstrous)
      " {\"type\":\"HasDesignation\",\"value\":\"Monstrous\"} "
  Spec.it s "HasDesignation Suspected" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.HasDesignation Designation.Suspected)
      " {\"type\":\"HasDesignation\",\"value\":\"Suspected\"} "
  -- CR 701.37c: the same designation on the wire, asking the NUMBER rather than
  -- the membership.
  Spec.it s "DesignationValue Monstrous" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DesignationValue Designation.Monstrous)
      " {\"type\":\"DesignationValue\",\"value\":\"Monstrous\"} "
  Spec.it s "Tracked" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tracked (TrackerPlace.Worded (Text.pack "instant")))
      " {\"type\":\"Tracked\",\"value\":{\"type\":\"Worded\",\"value\":\"instant\"}} "
  Spec.it s "StoredResultsOfSameValue" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.StoredResultsOfSameValue
      " {\"type\":\"StoredResultsOfSameValue\"} "
  Spec.it s "ItsDieResult" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.ItsDieResult
      " {\"type\":\"ItsDieResult\"} "
  -- CR 717.2b: the object's LEVEL, also with nothing on the wire, and also not a
  -- member of Parun.Types.Designation -- rule 717.2b's designation is a number.
  Spec.it s "ClassLevel" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.ClassLevel
      " {\"type\":\"ClassLevel\"} "
  Spec.it s "WasForetold" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.WasForetold
      " {\"type\":\"WasForetold\"} "
  -- CR 702.104b, with nothing on the wire: the object is whichever one the
  -- quantity is evaluated against.
  Spec.it s "TributeWasPaid" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.TributeWasPaid
      " {\"type\":\"TributeWasPaid\"} "
  -- CR 702.33f, with the DESIGNATOR on the wire: which of the spell's additional
  -- costs is asked about is the whole of what the card names, the object being
  -- whichever one the quantity is evaluated against.
  Spec.it s "TimesPaid" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TimesPaid (KeywordDesignator.OfKeyword (Keyword.Kicker (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []))))
      " {\"type\":\"TimesPaid\",\"value\":{\"type\":\"OfKeyword\",\"value\":{\"type\":\"Kicker\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}}}} "
  -- CR 702.74a / 702.138b / 702.152b, with the keyword designator on the wire:
  -- two families, so a payload codec that ignored its argument cannot
  -- round-trip them, and one whole keyword.
  Spec.it s "CastUsing" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Evoke))
      " {\"type\":\"CastUsing\",\"value\":{\"type\":\"OfFamily\",\"value\":\"Evoke\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Escape))
      " {\"type\":\"CastUsing\",\"value\":{\"type\":\"OfFamily\",\"value\":\"Escape\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.CastUsing (KeywordDesignator.OfKeyword Keyword.Retrace))
      " {\"type\":\"CastUsing\",\"value\":{\"type\":\"OfKeyword\",\"value\":{\"type\":\"Retrace\"}}} "
  -- CR 107.4h's third sentence, with the tag on the wire and the object still
  -- implicit for WasForetold's reason. BOTH tags, since the wire shape is the whole
  -- of what this arm adds and a payload codec that ignored its argument would
  -- round-trip one of them alone.
  Spec.it s "TagWasSpent" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TagWasSpent (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)))
      " {\"type\":\"TagWasSpent\",\"value\":{\"Supertype\":\"Snow\"}} "
  Spec.it s "TagWasSpent Treasure" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TagWasSpent (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Treasure)))
      " {\"type\":\"TagWasSpent\",\"value\":{\"Subtype\":\"Treasure\"}} "
  -- CR 107.4h with CR 202.2, the arm above's tag on a different wire word.
  Spec.it s "ChosenNumber" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing)
      " {\"type\":\"ChosenNumber\"} "
  -- CR 608.2d: one player's number, the arm above's tag with a value.
  Spec.it s "ChosenNumber by a player" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate))
      " {\"type\":\"ChosenNumber\",\"value\":{\"player\":{\"type\":\"Candidate\"}}} "
  -- Lydari Elephant's "the second number chosen".
  Spec.it s "ChosenNumber at an ordinal" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ChosenNumber ChoiceOrdinal.Second Nothing)
      " {\"type\":\"ChosenNumber\",\"value\":{\"ordinal\":\"Second\"}} "
  Spec.it s "ChosenNumber rejects a player's number at an ordinal" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode Quantity.codec =<< Common.parse (Text.pack "{\"type\":\"ChosenNumber\",\"value\":{\"ordinal\":\"Second\",\"player\":{\"type\":\"Candidate\"}}}")))
      "expected a decode failure"
  Spec.it s "NotedNumber" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.NotedNumber NoteReading.Latest)
      " {\"type\":\"NotedNumber\",\"value\":{\"type\":\"Latest\"}} "
  Spec.it s "ChosenSubtypes" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.ChosenSubtypes
      " {\"type\":\"ChosenSubtypes\"} "
  Spec.it s "ChosenColorsItIs" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.ChosenColorsItIs
      " {\"type\":\"ChosenColorsItIs\"} "
  Spec.it s "TagWasSpentOfOwnColor" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TagWasSpentOfOwnColor (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)))
      " {\"type\":\"TagWasSpentOfOwnColor\",\"value\":{\"Supertype\":\"Snow\"}} "
  -- CR 107.1: Drain Life's gain under its limits, through Quantity's own arm.
  Spec.it s "AtMost" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AtMost (AtMost.MkAtMost (Quantity.InSlot (SlotName.MkSlotName (Text.pack "dealt"))) (Quantity.Literal 3 :| [])))
      " {\"type\":\"AtMost\",\"value\":{\"quantity\":{\"type\":\"InSlot\",\"value\":\"dealt\"},\"limits\":[{\"type\":\"Literal\",\"value\":3}]}} "
  -- CR 702.191a's amount.
  Spec.it s "ManaSpent" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ManaSpent ManaSpent.Total)
      " {\"type\":\"ManaSpent\",\"value\":{\"type\":\"Total\"}} "
  -- CR 111.6 and CR 509.1g, with nothing on the wire for WasForetold's reason: the
  -- object is whichever one the quantity is evaluated against.
  Spec.it s "WasToken" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.WasToken
      " {\"type\":\"WasToken\"} "
  Spec.it s "LaterPaymentsOffered" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.LaterPaymentsOffered
      " {\"type\":\"LaterPaymentsOffered\"} "
  Spec.it s "WasAttacking" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasAttacking Nothing)
      " {\"type\":\"WasAttacking\"} "
  Spec.it s "WasAttacking, alone" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasAttacking (Just AloneAmong.EveryAttacker))
      " {\"type\":\"WasAttacking\",\"value\":\"EveryAttacker\"} "
  Spec.it s "WasBlocking" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasBlocking BlockCompany.AnyCompany)
      " {\"type\":\"WasBlocking\"} "
  Spec.it s "WasBlocking, alone" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasBlocking BlockCompany.Alone)
      " {\"type\":\"WasBlocking\",\"value\":\"Alone\"} "
  -- CR 702.30a's echo window, which carries a PlayerRef where the three above
  -- carry nothing.
  Spec.it s "ControlGainedSinceLastUpkeep" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ControlGained ControlWindow.SinceLastUpkeep (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"ControlGainedSinceLastUpkeep\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- Erg Raiders' window, the same constructor under its other tag.
  Spec.it s "ControlGainedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ControlGained ControlWindow.ThisTurn (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"ControlGainedThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 305.1 / 601.2a's play, the same shape.
  Spec.it s "PlayedBy" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayedBy (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))))
      " {\"type\":\"PlayedBy\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}} "
  Spec.it s "MotivatedBy" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.MotivatedBy (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))))
      " {\"type\":\"MotivatedBy\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}} "
  -- CR 120.1's damage total, on the wire the same way and for the same reason.
  Spec.it s "DamageDealtThisTurn, to and by" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DamageDealtThisTurn (ObjectDamage.MkObjectDamage DamageDirection.DealtTo Nothing Nothing Nothing DamageExtent.Overall False))
      " {\"type\":\"DamageDealtThisTurn\",\"value\":{\"direction\":\"DealtTo\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DamageDealtThisTurn (ObjectDamage.MkObjectDamage DamageDirection.DealtBy Nothing Nothing Nothing DamageExtent.Overall False))
      " {\"type\":\"DamageDealtThisTurn\",\"value\":{\"direction\":\"DealtBy\"}} "
  -- CR 509.1h's status as a look-back, on the wire the same way again.
  Spec.it s "WasBlockedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.WasBlockedThisTurn
      " {\"type\":\"WasBlockedThisTurn\"} "
  Spec.it s "Convokers" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.Convokers
      " {\"type\":\"Convokers\"} "
  -- CR 122.1, with BOTH halves on the wire: a PlayerRef saying whose and a
  -- PlayerCounterKind saying which. Rule 729.1's reading is the Relative one.
  Spec.it s "PlayerCounters, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.Relative PlayerRelation.You) (Just PlayerCounterKind.Rad)))
      " {\"type\":\"PlayerCounters\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Rad\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Just PlayerCounterKind.Experience)))
      " {\"type\":\"PlayerCounters\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"kind\":\"Experience\"}} "
  -- CR 700.5, with both halves on the wire: a PlayerRef saying whose and the set
  -- of colours saying to what. Fanatic of Mogis is the one-colour reading; the
  -- two-colour one beside it is CR 700.5's second sentence, which no card in
  -- data/cards prints yet and which the set is the whole reason for.
  Spec.it s "Devotion, to one colour and to two" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Devotion (Devotion.MkDevotion (PlayerRef.Relative PlayerRelation.You) (DevotionColors.Listed (Set.singleton Color.Red))))
      " {\"type\":\"Devotion\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"colors\":{\"type\":\"Listed\",\"value\":[\"Red\"]}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Devotion (Devotion.MkDevotion (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (DevotionColors.Listed (Set.fromList [Color.Black, Color.Green]))))
      " {\"type\":\"Devotion\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"colors\":{\"type\":\"Listed\",\"value\":[\"Black\",\"Green\"]}}} "
  Spec.it s "PartySize, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PartySize (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PartySize\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PartySize (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"PartySize\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 122.1's OBJECT reading, with only a CounterKind on the wire: the object
  -- is whichever one the quantity is evaluated against, so there is no reference
  -- beside the kind. The payload-bearing CounterKind arm (CR 122.1b's keyword
  -- counter) is round-tripped too, since that is the one a recursive decoder
  -- could lose.
  Spec.it s "ObjectCounters, a plain kind and a payload-bearing one" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ObjectCounters CounterKind.PlusOnePlusOne)
      " {\"type\":\"ObjectCounters\",\"value\":{\"type\":\"PlusOnePlusOne\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ObjectCounters (CounterKind.Keyword Keyword.Flying))
      " {\"type\":\"ObjectCounters\",\"value\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Flying\"}}} "
  -- The same tally with no kind named at all (CR 122.1): a bare tag, since the sum
  -- is over every kind and the object is still whichever one the quantity is
  -- evaluated against. Round-tripped separately from the arm above because
  -- Parun.JsonCodec.Arm's tag function forces a constructor's TAG and not its arm,
  -- so a missing arm is a decode failure rather than a compile error.
  Spec.it s "ObjectCountersOfAnyKind, a bare tag" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.ObjectCountersOfAnyKind
      " {\"type\":\"ObjectCountersOfAnyKind\"} "
  Spec.it s "CountersMovedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.CountersMovedThisTurn (CounterMotion.Put PlayerRelation.You) (Just CounterKind.PlusOnePlusOne))
      " {\"type\":\"CountersMovedThisTurn\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"motion\":{\"type\":\"Put\",\"value\":\"You\"}}} "
  -- CR 508.3b, the window as the tag and a PlayerRef alone on the wire, as
  -- ControlGained's is. Rule 702.121a's melee is this combat's Relative arm; the
  -- InSlot arm beside it is the one a recursive decoder could lose a payload
  -- through, as LifeTotal's and IsMonarch's are.
  Spec.it s "OpponentsAttacked, relative and from a slot, each window" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.OpponentsAttacked AttackWindow.ThisCombat (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"OpponentsAttackedThisCombat\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.OpponentsAttacked AttackWindow.ThisCombat (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"OpponentsAttackedThisCombat\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.OpponentsAttacked AttackWindow.ThisTurn (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"OpponentsAttackedThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 508.1a, on OpponentsAttacked's terms: a PlayerRef and nothing else, with
  -- the same recursive-decoder pair. Mardu Skullhunter's is the Relative arm.
  Spec.it s "AttackersDeclaredThisTurn, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AttackersDeclaredThisTurn (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"AttackersDeclaredThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AttackersDeclaredThisTurn (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"AttackersDeclaredThisTurn\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- Giant Turtle's and Shape of the Wiitigo's windowed reads, and O-Kagachi,
  -- Vengeful Kami's last-turn read of one player.
  Spec.it s "DeclaredDuring and AttackersInTheirLastTurn" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DeclaredDuring AttackedDuring.TheirLastTurn (Set.singleton CombatPart.Attacker) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"DeclaredDuring\",\"value\":{\"during\":\"TheirLastTurn\",\"parts\":[\"Attacker\"],\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DeclaredDuring AttackedDuring.SinceTheirLastUpkeep (Set.fromList [CombatPart.Blocker, CombatPart.BlockedCreature]) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"DeclaredDuring\",\"value\":{\"during\":\"SinceTheirLastUpkeep\",\"parts\":[\"Blocker\",\"BlockedCreature\"],\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AttackersInTheirLastTurn (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"AttackersInTheirLastTurn\",\"value\":{\"attackers\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"attacked\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 701.9a: any discard this turn omits the way, the filter and the turn.
  -- Asmoranomardicadaistinaculdacar's is the Relative arm; the InSlot arm
  -- beside it is the one a recursive decoder could lose a payload through, as
  -- OpponentsAttacked's is.
  Spec.it s "CardsDiscarded this turn, relative and from a slot" $ do
    let anyDiscard = TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally DiscardWay.AnyDiscard (Filter.And []) WhichTurn.ThisTurn)
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied anyDiscard (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CardsDiscarded\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied anyDiscard (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"CardsDiscarded\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 702.29c: Yidaro, Wandering Monster's cycles of a named card this game.
  Spec.it s "CardsDiscarded cycled, named, this game" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally DiscardWay.Cycled (Filter.HasName (CardName.MkCardName (Text.pack "Yidaro, Wandering Monster"))) WhichTurn.ThisGame)) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CardsDiscarded\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"way\":\"Cycled\",\"filter\":{\"type\":\"HasName\",\"value\":\"Yidaro, Wandering Monster\"},\"turn\":\"ThisGame\"}} "
  -- CR 121.1: this turn's draws omit the turn.
  Spec.it s "CardsDrawn this turn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CardsDrawn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- Mine Is the Only Truth's "you drew a card last turn".
  Spec.it s "CardsDrawn last turn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.LastTurn) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CardsDrawn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"turn\":\"LastTurn\"}} "
  -- CR 603.1b / 608.2i: the acts, as a set, beside the player. Surveillance
  -- Phantasm's scry and surveil.
  Spec.it s "ActionsDoneThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.ActionsDone (Set.fromList [PlayerAction.Scry, PlayerAction.Surveil])) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"ActionsDoneThisTurn\",\"value\":{\"actions\":[\"Scry\",\"Surveil\"],\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 700.17, a PlayerRef and nothing else on the wire. The Caretaker's.
  Spec.it s "DilemmasFacedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied TurnTally.DilemmasFaced (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"DilemmasFacedThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 700.13, DilemmasFacedThisTurn's terms. Nimble Brigand's.
  Spec.it s "CrimesCommittedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied TurnTally.CrimesCommitted (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CrimesCommittedThisTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 305.2a, on DilemmasFacedThisTurn's terms. Fastbond's excludes no
  -- origin, Spider-Man 2099's your hand.
  Spec.it s "LandsPlayedThisTurn" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.LandsPlayed Set.empty) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"LandsPlayedThisTurn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.LandsPlayed (Set.singleton Zone.Hand)) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"LandsPlayedThisTurn\",\"value\":{\"excluding\":[\"Hand\"],\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 701.26a: any permanent, and Burning Cinder Fury's nonland ones.
  Spec.it s "PermanentsTappedThisTurn" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.PermanentsTapped Set.empty) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PermanentsTappedThisTurn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.PermanentsTapped (Set.singleton CardType.Land)) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PermanentsTappedThisTurn\",\"value\":{\"excluding\":[\"Land\"],\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 107.14 / 122.1, Izzet Generatorium's.
  Spec.it s "CountersLostThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Tallied (TurnTally.CountersLost PlayerCounterKind.Energy) (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CountersLostThisTurn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Energy\"}} "
  -- CR 119.3: the tally's record, whose own spec covers its fields. Fortifying
  -- Draught's is this turn's gain; First Response's last turn's loss.
  Spec.it s "LifeChanged" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LifeChanged LifeTally.MkLifeTally {LifeTally.player = PlayerRef.Relative PlayerRelation.You, LifeTally.direction = LifeDirection.Gained, LifeTally.turn = WhichTurn.ThisTurn})
      " {\"type\":\"LifeChanged\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"direction\":\"Gained\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.LifeChanged LifeTally.MkLifeTally {LifeTally.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")), LifeTally.direction = LifeDirection.Lost, LifeTally.turn = WhichTurn.LastTurn})
      " {\"type\":\"LifeChanged\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"direction\":\"Lost\",\"turn\":\"LastTurn\"}} "
  -- CR 120.1: a PlayerRef, an optional kind and a turn. Furious Spinesplitter's
  -- is the Relative arm over Opponent with no kind; Tymna the Weaver's narrows it
  -- to CR 510.2's combat damage; Command the Stage's reads last turn.
  Spec.it s "PlayersDealtDamage, any damage, combat damage and last turn" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayersDealtDamage DamageTally.MkDamageTally {DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Relative PlayerRelation.Opponent, DealtDamage.kind = Nothing, DealtDamage.by = Nothing}, DamageTally.turn = WhichTurn.ThisTurn})
      " {\"type\":\"PlayersDealtDamage\",\"value\":{\"recipient\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayersDealtDamage DamageTally.MkDamageTally {DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")), DealtDamage.kind = Just DamageKind.Combat, DealtDamage.by = Nothing}, DamageTally.turn = WhichTurn.ThisTurn})
      " {\"type\":\"PlayersDealtDamage\",\"value\":{\"recipient\":{\"type\":\"InSlot\",\"value\":\"target\"},\"kind\":\"Combat\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlayersDealtDamage DamageTally.MkDamageTally {DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Relative PlayerRelation.Opponent, DealtDamage.kind = Just DamageKind.Noncombat, DealtDamage.by = Nothing}, DamageTally.turn = WhichTurn.LastTurn})
      " {\"type\":\"PlayersDealtDamage\",\"value\":{\"recipient\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"kind\":\"Noncombat\",\"turn\":\"LastTurn\"}} "
  -- CR 120.1 again, the same log read as a TOTAL: Petrified Wood-Kin's rule
  -- 702.54b X is the Relative arm over Opponent, and it must not share a tag with
  -- the tally above, which answers a different number on the same board.
  Spec.it s "DamageDealtToPlayersThisTurn, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DamageDealtToPlayersThisTurn DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Relative PlayerRelation.Opponent, DealtDamage.kind = Just DamageKind.Noncombat, DealtDamage.by = Nothing})
      " {\"type\":\"DamageDealtToPlayersThisTurn\",\"value\":{\"kind\":\"Noncombat\",\"recipient\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.DamageDealtToPlayersThisTurn DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")), DealtDamage.kind = Nothing, DealtDamage.by = Nothing})
      " {\"type\":\"DamageDealtToPlayersThisTurn\",\"value\":{\"recipient\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 601.2i: the tally's record. Daybreak Ranger // Nightfall Predator writes
  -- the Candidate arm last turn, Ertai's Scorn this turn.
  Spec.it s "SpellsCast" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.SpellsCast SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Candidate, SpellTally.turn = WhichTurn.LastTurn})
      " {\"type\":\"SpellsCast\",\"value\":{\"player\":{\"type\":\"Candidate\"},\"turn\":\"LastTurn\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.SpellsCast SpellTally.MkSpellTally {SpellTally.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")), SpellTally.turn = WhichTurn.ThisTurn})
      " {\"type\":\"SpellsCast\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- Porcuparrot's "the number of times this creature has mutated".
  Spec.it s "TimesHappened" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.TimesHappened TimesHappened.MkTimesHappened {TimesHappened.happening = Happening.Mutated, TimesHappened.turn = WhichTurn.ThisGame})
      " {\"type\":\"TimesHappened\",\"value\":{\"happening\":{\"type\":\"Mutated\"},\"turn\":\"ThisGame\"}} "
  -- The Chain Veil's "you activate a loyalty ability of a planeswalker".
  Spec.it s "ActivationsThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      ( Quantity.ActivationsThisTurn
          ActivationsThisTurn.MkActivationsThisTurn
            { ActivationsThisTurn.activator = PlayerRef.Relative PlayerRelation.You,
              ActivationsThisTurn.source = Filter.HasCardType CardType.Planeswalker,
              ActivationsThisTurn.criteria = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
            }
      )
      " {\"type\":\"ActivationsThisTurn\",\"value\":{\"activator\":{\"type\":\"Relative\",\"value\":\"You\"},\"source\":{\"type\":\"HasCardType\",\"value\":\"Planeswalker\"},\"criteria\":{\"whichLoyalty\":\"LoyaltyAbility\"}}} "
  -- Free-Range Chicken's "any other total you have rolled this turn".
  Spec.it s "RollTotalsThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.RollTotalsThisTurn RollTotalsThisTurn.MkRollTotalsThisTurn {RollTotalsThisTurn.roller = PlayerRef.Relative PlayerRelation.You, RollTotalsThisTurn.total = Quantity.Literal 7})
      " {\"type\":\"RollTotalsThisTurn\",\"value\":{\"roller\":{\"type\":\"Relative\",\"value\":\"You\"},\"total\":{\"type\":\"Literal\",\"value\":7}}} "
  -- CR 702.69a with nothing on the wire: the count reads the whole of the
  -- event log's extent and names no object at all.
  Spec.it s "MostSourcesOnStack is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.MostSourcesOnStack
      " {\"type\":\"MostSourcesOnStack\"} "
  Spec.it s "WasWayBehind" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasWayBehind (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"WasWayBehind\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "PermanentsDiedThisTurn is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.PermanentsDiedThisTurn
      " {\"type\":\"PermanentsDiedThisTurn\"} "
  -- CR 615.5: read off the source's own tally, so it names nothing either.
  Spec.it s "DamagePreventedThisWay is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.DamagePreventedThisWay
      " {\"type\":\"DamagePreventedThisWay\"} "
  Spec.it s "CardsExiledWithSource is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.CardsExiledWithSource
      " {\"type\":\"CardsExiledWithSource\"} "
  -- CR 508.1a: the combat's record, naming no player.
  Spec.it s "AttackersDeclaredThisCombat is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.AttackersDeclaredThisCombat
      " {\"type\":\"AttackersDeclaredThisCombat\"} "
  -- CR 702.185c: the family is the payload, as CastUsing's is.
  Spec.it s "InstructedThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.InstructedThisTurn (Set.fromList [InstructedAct.Guess, InstructedAct.GroupIntoPile]))
      " {\"type\":\"InstructedThisTurn\",\"value\":[\"Guess\",\"GroupIntoPile\"]} "
  Spec.it s "SpellsCastUsingThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.SpellsCastUsingThisTurn KeywordFamily.Warp)
      " {\"type\":\"SpellsCastUsingThisTurn\",\"value\":\"Warp\"} "
  -- CR 500.1: the step or phase counted is the payload.
  Spec.it s "PhasesBegunThisTurn" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PhasesBegunThisTurn PhaseSelector.CombatPhase)
      " {\"type\":\"PhasesBegunThisTurn\",\"value\":{\"type\":\"CombatPhase\"}} "
  -- CR 100.6a with nothing on the wire: the tally is the match's, so it names
  -- neither a player nor an object.
  Spec.it s "SubgamesThisMatch is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.SubgamesThisMatch
      " {\"type\":\"SubgamesThisMatch\"} "
  -- CR 309.7, on DilemmasFacedThisTurn's terms: a PlayerRef and nothing
  -- else. Gloom Stalker writes the Relative You arm, which is the only spelling
  -- any printing uses -- "as long as YOU'VE completed a dungeon"; the InSlot arm
  -- beside it is the recursive-decoder pair the cases above make.
  Spec.it s "DungeonsCompleted, relative and from a slot" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.DungeonsCompleted (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"DungeonsCompleted\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.DungeonsCompleted (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"DungeonsCompleted\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 903.8's tally, a PlayerRef and nothing else (Henzie "Toolbox" Torre).
  Spec.it s "CommanderCasts" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.CommanderCasts (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CommanderCasts\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 903.8's tax, likewise (Tax Bolt).
  Spec.it s "Commanders" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.Commanders (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"Commanders\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 701.54c's tally, a PlayerRef and nothing else (Frodo, Sauron's Bane).
  Spec.it s "CommanderTax" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.CommanderTax (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CommanderTax\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "SecretCommanders" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.SecretCommanders (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"SecretCommanders\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 701.54c's tally, a PlayerRef and nothing else (Frodo, Sauron's Bane).
  Spec.it s "Coolness" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.Coolness (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"Coolness\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "RingTemptations" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.RingTemptations (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"RingTemptations\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- The Keeper of Kaldra's "the first time this ability has resolved this game".
  Spec.it s "CompanionsAdded" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Recorded PlayerRecord.CompanionsAdded (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"CompanionsAdded\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "CommanderColors" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.CommanderColors (CommanderColors.MkCommanderColors (PlayerRef.Relative PlayerRelation.You) (Set.singleton Color.Red)))
      " {\"type\":\"CommanderColors\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"colors\":[\"Red\"]}} "
  -- CR 309.7 asked of one dungeon by name, the tally's named sibling.
  Spec.it s "CompletedDungeon, a player and a printed name" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.CompletedDungeon (CompletedDungeon.MkCompletedDungeon (PlayerRef.Relative PlayerRelation.You) (CardName.MkCardName (Text.pack "Tomb of Annihilation"))))
      " {\"type\":\"CompletedDungeon\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"dungeon\":\"Tomb of Annihilation\"}} "
  Spec.it s "NoteTally, a player, a list and a fold" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.NoteTally (NoteTally.MkNoteTally (PlayerRef.Relative PlayerRelation.You) (NoteList.MkNoteList (CardName.MkCardName (Text.pack "Cogwork Grinder")) NotePeriod.Draft) NoteFold.Total))
      " {\"type\":\"NoteTally\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"list\":{\"card\":\"Cogwork Grinder\"},\"fold\":\"Total\"}} "
  -- CR 400.7 with NOTHING on the wire either: the object is the one the quantity
  -- is evaluated against, and "this turn" is the event log's own extent.
  Spec.it s "EnteredThisTurn is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.EnteredThisTurn
      " {\"type\":\"EnteredThisTurn\"} "
  -- CR 901.11b: the plane is the object evaluated against, so only the player
  -- is on the wire.
  Spec.it s "PlaneswalkedTo carries a PlayerRef" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.PlaneswalkedTo (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"PlaneswalkedTo\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 400.7's origin zone carries an InZone -- the payload a Count's scope
  -- carries, so the decoder that rejects a shared zone scoped to one player
  -- covers this arm without a second predicate.
  Spec.it s "EnteredFrom carries an InZone" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.EnteredFrom (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"EnteredFrom\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"zone\":\"Graveyard\"}} "
  -- CR 601.2a's cast wraps that same InZone beside a caster of its own; the
  -- payload's own arms are Parun.Codec.CastFromSpec's, and what this proves is
  -- the TAG that reaches them.
  Spec.it s "WasCastFrom carries a CastFrom, caster elided at You" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.WasCastFrom (CastFrom.MkCastFrom (PlayerRef.Relative PlayerRelation.You) (Just $ InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)) Nothing))
      " {\"type\":\"WasCastFrom\",\"value\":{\"from\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"zone\":\"Graveyard\"}}} "
  -- CR 509.1g with only the skip on the wire: the object is the one the
  -- quantity is evaluated against.
  Spec.it s "BlockersBeyond carries how many blockers it skips" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.BlockersBeyond 1)
      " {\"type\":\"BlockersBeyond\",\"value\":1} "
  -- CR 702.184c, Power's wire shape: nothing beside the tag, the object being
  -- the one the quantity is evaluated against.
  Spec.it s "StationMeasure is nullary" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      Quantity.StationMeasure
      " {\"type\":\"StationMeasure\"} "
  -- CR 702.179d: the grant alone, CR 109.5's "you" being the context's.
  Spec.it s "ControllerGranted carries the grant" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.ControllerGranted ControllerGrant.SpeedBeyondFour)
      " {\"type\":\"ControllerGranted\",\"value\":\"SpeedBeyondFour\"} "
  -- CR 601.2i: the wrapped quantity whole, recursing on the codec itself.
  Spec.it s "AsCast wraps a quantity" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AsCast (Quantity.Literal 3))
      " {\"type\":\"AsCast\",\"value\":{\"type\":\"Literal\",\"value\":3}} "
  -- CR 400.7: the zone, and the quantity read of the card there.
  Spec.it s "AsLastIn wraps a quantity beside a zone" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AsLastIn Zone.Exile Quantity.ObjectCountersOfAnyKind)
      " {\"type\":\"AsLastIn\",\"value\":{\"zone\":\"Exile\",\"quantity\":{\"type\":\"ObjectCountersOfAnyKind\"}}} "
  -- A slot and a payload on the wire. Nested once, since a recursive decoder is
  -- where a payload gets lost -- and the inner arm is one whose OWN answer the
  -- slot moves, which is the whole point of the constructor.
  Spec.it s "AgainstSlot, bare and nested" $ do
    let slot = SlotName.MkSlotName (Text.pack "creature")
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure Measure.Power)))
      " {\"type\":\"AgainstSlot\",\"value\":{\"slot\":\"creature\",\"quantity\":{\"type\":\"Measure\",\"value\":\"Power\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ObjectCounters CounterKind.PlusOnePlusOne))))))
      " {\"type\":\"Plus\",\"value\":{\"left\":{\"type\":\"Literal\",\"value\":1},\"right\":{\"type\":\"AgainstSlot\",\"value\":{\"slot\":\"creature\",\"quantity\":{\"type\":\"ObjectCounters\",\"value\":{\"type\":\"PlusOnePlusOne\"}}}}}} "
  -- A pile, then what to read off each card in it. Nested once for
  -- AgainstSlot's reason -- a recursive decoder is where a payload gets lost --
  -- and over another pile and the toughness half of CR 607.2a's read, so the
  -- two assertions cannot agree by accident.
  Spec.it s "AgainstExiledPile, bare and nested" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AgainstExiledPile (AgainstExiledPile.MkAgainstExiledPile ExiledPile.OwnAbilities (Filter.And []) (Quantity.Measure Measure.Power)))
      " {\"type\":\"AgainstExiledPile\",\"value\":{\"pile\":{\"type\":\"OwnAbilities\"},\"quantity\":{\"type\":\"Measure\",\"value\":\"Power\"}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) (Quantity.AgainstExiledPile (AgainstExiledPile.MkAgainstExiledPile ExiledPile.CraftMaterials (Filter.And []) (Quantity.Measure Measure.Toughness))))))
      " {\"type\":\"Plus\",\"value\":{\"left\":{\"type\":\"Literal\",\"value\":1},\"right\":{\"type\":\"AgainstExiledPile\",\"value\":{\"pile\":{\"type\":\"CraftMaterials\"},\"quantity\":{\"type\":\"Measure\",\"value\":\"Toughness\"}}}}} "
  -- CR 607.2a / 613.7d (Duplicant): the filter picking the card, then what to
  -- read off it.
  Spec.it s "AgainstLastCardExiledWith" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.AgainstLastCardExiledWith (AgainstLastCardExiledWith.MkAgainstLastCardExiledWith (Filter.HasCardType CardType.Creature) (Quantity.Measure Measure.Toughness)))
      " {\"type\":\"AgainstLastCardExiledWith\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"quantity\":{\"type\":\"Measure\",\"value\":\"Toughness\"}}} "
  -- CR 107.1a's direction and the value it applies to, in that order. Nested
  -- once for AgainstSlot's reason -- a recursive decoder is where a payload gets
  -- lost -- and over a Count, which is the shape both producers print.
  Spec.it s "Quotient, both directions" $ do
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down (Quantity.Literal 5) (Quantity.Literal 2))))
      " {\"type\":\"Quotient\",\"value\":{\"rounding\":\"Down\",\"quantity\":{\"type\":\"Literal\",\"value\":5},\"divisor\":{\"type\":\"Literal\",\"value\":2}}} "
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Up (Quantity.LifeTotal PlayerRef.Candidate) (Quantity.Literal 2))))
      " {\"type\":\"Quotient\",\"value\":{\"rounding\":\"Up\",\"quantity\":{\"type\":\"LifeTotal\",\"value\":{\"type\":\"Candidate\"}},\"divisor\":{\"type\":\"Literal\",\"value\":2}}} "
  -- CR 107.1's factor and the value it multiplies, over the Count that Blessed
  -- Reversal prints -- Quotient's reason for nesting, one arm over.
  Spec.it s "Times, over a count" $
    CommonSpec.assertCodec
      s
      Quantity.codec
      (Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal 3) (Quantity.LifeTotal PlayerRef.Candidate))))
      " {\"type\":\"Times\",\"value\":{\"factor\":{\"type\":\"Literal\",\"value\":3},\"quantity\":{\"type\":\"LifeTotal\",\"value\":{\"type\":\"Candidate\"}}}} "
