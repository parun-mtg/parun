{-# LANGUAGE Safe #-}

module Parun.Codec.ModificationSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Modification as Modification
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FullText as FullText
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.LentCards as LentCards
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LethalDamage as LethalDamage
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.NameInsertion as NameInsertion
import qualified Parun.Types.NameSource as NameSource
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourceAbilities as SourceAbilities
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextBoxMove as TextBoxMove
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Zone as Zone

-- | The `ability` parameter is instantiated at @GrantedAbility Text@, which is
-- what every card position holds with `card` in turn instantiated at 'Text.Text'
-- -- the posture 'Parun.Codec.ActivatedAbilitySpec' takes for the same reason.
codec :: Codec.Codec (Modification.Modification (GrantedAbility.GrantedAbility Text.Text))
codec = Modification.codec (GrantedAbility.codec Common.text)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Modification" $ do
  -- layer 6 (Serpent's Gift).
  Spec.it s "GainKeyword" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainKeyword Keyword.Deathtouch)
      " {\"type\":\"GainKeyword\",\"value\":{\"type\":\"Deathtouch\"}} "
  -- layer 6, CR 202.1a: only the keyword is on the wire, since the cost this
  -- grant states is the RECEIVING card's mana cost and no card writes it.
  Spec.it s "GainKeywordAtManaCost" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainKeywordAtManaCost CostKeyword.Scavenge)
      " {\"type\":\"GainKeywordAtManaCost\",\"value\":\"Scavenge\"} "
  -- layer 6, CR 702.5a: the granted enchant ability. The payload is a
  -- whole TargetSlot, so this arm's wire form is the one Face.enchant's entries
  -- already take.
  Spec.it s "GainEnchant" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainEnchant (TargetSlot.required Pool.Creatures Nothing))
      " {\"type\":\"GainEnchant\",\"value\":{\"pool\":{\"type\":\"Creatures\"}}} "
  -- layer 6, CR 702.5a: the removal of one enchant instance (Animate Dead).
  Spec.it s "LoseEnchant" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseEnchant (TargetSlot.required Pool.Creatures Nothing))
      " {\"type\":\"LoseEnchant\",\"value\":{\"pool\":{\"type\":\"Creatures\"}}} "
  -- layer 6, CR 601.3: a granted casting permission.
  Spec.it s "GainCastingPermission" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainCastingPermission CastingPermission.CastFromLibraryWhileSearching)
      " {\"type\":\"GainCastingPermission\",\"value\":{\"type\":\"CastFromLibraryWhileSearching\"}} "
  -- layer 6 (Humility).
  Spec.it s "LoseAllAbilities" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseAllAbilities Nothing)
      " {\"type\":\"LoseAllAbilities\"} "
  -- layer 6, CR 605.1 (Blood Sun).
  Spec.it s "LoseAllAbilities naming the kind lost" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseAllAbilities (Just AbilityKind.NonManaAbility))
      " {\"type\":\"LoseAllAbilities\",\"value\":\"NonManaAbility\"} "
  -- layer 6, CR 123.7a (Pin Collection).
  Spec.it s "GainAbilitiesOfStickers carries the stickered objects" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainAbilitiesOfStickers Filter.IsSource)
      " {\"type\":\"GainAbilitiesOfStickers\",\"value\":{\"type\":\"IsSource\"}} "
  -- layer 6, CR 613.1f: the removal that names ONE ability (Gliding Licid).
  Spec.it s "LoseNamedAbility carries the name" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseNamedAbility (AbilityName.MkAbilityName (Text.pack "animate")))
      " {\"type\":\"LoseNamedAbility\",\"value\":\"animate\"} "
  -- layer 6, CR 613.1f: the removal that names ONE rule-702 keyword (Sky
  -- Tether). The payload is a whole Keyword, so a written instance round-trips
  -- with its payload -- Scarwood Hag's "loses forestwalk" is what needs that.
  Spec.it s "LoseKeyword carries the keyword" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseKeyword Keyword.Flying)
      " {\"type\":\"LoseKeyword\",\"value\":{\"type\":\"Flying\"}} "
  -- layer 6, CR 613.1f / 702.14a: the removal that names a FAMILY (Hammerheim).
  -- The payload is a nullary tag rather than the tagged pair above, since
  -- Parun.Types.KeywordFamily is payload-free -- "all landwalk abilities" names
  -- no land type.
  Spec.it s "CantHaveKeyword carries the keyword" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CantHaveKeyword (KeywordDesignator.OfKeyword Keyword.FirstStrike))
      " {\"type\":\"CantHaveKeyword\",\"value\":{\"type\":\"OfKeyword\",\"value\":{\"type\":\"FirstStrike\"}}} "
  Spec.it s "CantHaveAbilities" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CantHaveAbilities Nothing)
      " {\"type\":\"CantHaveAbilities\"} "
  -- layer 6, CR 605.1 (Blood Sun).
  Spec.it s "CantHaveAbilities naming the kind barred" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CantHaveAbilities (Just AbilityKind.NonManaAbility))
      " {\"type\":\"CantHaveAbilities\",\"value\":\"NonManaAbility\"} "
  -- layer 6, CR 123.7a (Pin Collection).
  Spec.it s "LoseKeywordFamily carries the family" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseKeywordFamily KeywordFamily.Landwalk)
      " {\"type\":\"LoseKeywordFamily\",\"value\":\"Landwalk\"} "
  -- layer 7b (Humility 1/1; Opalescence mana value).
  Spec.it s "SetBasePowerToughness" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Literal 1)) (Just (Quantity.Literal 1))))
      " {\"type\":\"SetBasePowerToughness\",\"value\":{\"power\":{\"type\":\"Literal\",\"value\":1},\"toughness\":{\"type\":\"Literal\",\"value\":1}}} "
  -- layer 7c (Giant Growth +3/+3).
  Spec.it s "ModifyPowerToughness" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 3) (Quantity.Literal 3)))
      " {\"type\":\"ModifyPowerToughness\",\"value\":{\"power\":{\"type\":\"Literal\",\"value\":3},\"toughness\":{\"type\":\"Literal\",\"value\":3}}} "
  -- layer 4, CR 305.7 set (Blood Moon -> Mountain).
  Spec.it s "LandSubtype Replace" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LandSubtype ChangeMode.Replace (Subtype.Listed ListedSubtype.Mountain))
      " {\"type\":\"LandSubtype\",\"value\":{\"mode\":\"Replace\",\"subtype\":\"Mountain\"}} "
  -- The mode and family only: the subtype is read from the effect's source at
  -- projection time, so it is not on the wire.
  Spec.it s "ChosenSubtype" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.ChosenSubtype ChoiceOrdinal.First ChangeMode.InAddition SubtypeFamily.CreatureType)
      " {\"type\":\"ChosenSubtype\",\"value\":{\"family\":\"CreatureType\",\"mode\":\"InAddition\"}} "
  Spec.it s "ChosenSubtype Second (Illusionary Terrain)" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.ChosenSubtype ChoiceOrdinal.Second ChangeMode.Replace SubtypeFamily.BasicLandType)
      " {\"type\":\"ChosenSubtype\",\"value\":{\"family\":\"BasicLandType\",\"mode\":\"Replace\",\"ordinal\":\"Second\"}} "
  -- layer 4, CR 305.7 add (Urborg -> Swamp).
  Spec.it s "LandSubtype InAddition" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LandSubtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Swamp))
      " {\"type\":\"LandSubtype\",\"value\":{\"mode\":\"InAddition\",\"subtype\":\"Swamp\"}} "
  -- layer 4, CR 205.1a set (Turn to Frog -> Frog).
  Spec.it s "CreatureSubtype Replace" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CreatureSubtype ChangeMode.Replace (Subtype.Listed ListedSubtype.Frog))
      " {\"type\":\"CreatureSubtype\",\"value\":{\"mode\":\"Replace\",\"subtype\":\"Frog\"}} "
  -- layer 4, CR 205.1b add (Life and Limb -> Saproling).
  Spec.it s "CreatureSubtype InAddition" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CreatureSubtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Saproling))
      " {\"type\":\"CreatureSubtype\",\"value\":{\"mode\":\"InAddition\",\"subtype\":\"Saproling\"}} "
  -- layer 4, CR 205.1b add over the whole of CR 205.3m (Wings of Velis Vel).
  Spec.it s "AddEverySubtype" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.AddEverySubtype SubtypeFamily.NonbasicLandType)
      " {\"type\":\"AddEverySubtype\",\"value\":\"NonbasicLandType\"} "
  -- layer 4, CR 205.1a removal over a card type's family (Alpine Moon).
  Spec.it s "LoseEverySubtype" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseEverySubtype CardType.Land)
      " {\"type\":\"LoseEverySubtype\",\"value\":\"Land\"} "
  -- layer 4, CR 205.1a set to a linked card's creature types (Duplicant).
  Spec.it s "SetCreatureSubtypesOfLastCardExiledWith carries its filter" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetCreatureSubtypesOfLastCardExiledWith (Filter.HasCardType CardType.Creature))
      " {\"type\":\"SetCreatureSubtypesOfLastCardExiledWith\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- layer 4, CR 205.1b add outside the land and creature families (Ygra, Eater
  -- of All). A different subtype from every arm above, so a codec that crossed
  -- this arm with one of them cannot pass both.
  Spec.it s "Subtype InAddition" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Subtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Food))
      " {\"type\":\"Subtype\",\"value\":{\"mode\":\"InAddition\",\"subtype\":\"Food\"}} "
  -- layer 4, CR 205.1a set outside the land and creature families.
  Spec.it s "Subtype Replace" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Subtype ChangeMode.Replace (Subtype.Listed ListedSubtype.Gideon))
      " {\"type\":\"Subtype\",\"value\":{\"mode\":\"Replace\",\"subtype\":\"Gideon\"}} "
  -- layer 4, CR 205.1a removal (Haunted Plate Mail). A different subtype from
  -- the add above, so a codec that crossed the two cannot pass both.
  Spec.it s "RemoveSubtype" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.RemoveSubtype (Subtype.Listed ListedSubtype.Equipment))
      " {\"type\":\"RemoveSubtype\",\"value\":\"Equipment\"} "
  -- layer 4, CR 205.1a set (Song of the Dryads -> land). A different card type
  -- from the add below, so a codec that crossed the two modes cannot pass both.
  Spec.it s "CardType Replace" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CardType ChangeMode.Replace CardType.Land)
      " {\"type\":\"CardType\",\"value\":{\"mode\":\"Replace\",\"cardType\":\"Land\"}} "
  -- layer 4, CR 205.1b add (Opalescence -> Creature).
  Spec.it s "CardType InAddition" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.CardType ChangeMode.InAddition CardType.Creature)
      " {\"type\":\"CardType\",\"value\":{\"mode\":\"InAddition\",\"cardType\":\"Creature\"}} "
  -- layer 4, CR 205.1a removal (CR 702.151b -> not a creature).
  Spec.it s "LoseCardType" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoseCardType CardType.Creature)
      " {\"type\":\"LoseCardType\",\"value\":\"Creature\"} "
  -- layer 4, CR 205.4b grant (Leyline of Singularity -> legendary).
  Spec.it s "AddSupertype" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.AddSupertype (Supertype.Listed ListedSupertype.Legendary))
      " {\"type\":\"AddSupertype\",\"value\":\"Legendary\"} "
  -- layer 4, CR 205.4b removal (Arcum's Weathervane -> no longer snow).
  Spec.it s "RemoveSupertype" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.RemoveSupertype (Supertype.Listed ListedSupertype.Snow))
      " {\"type\":\"RemoveSupertype\",\"value\":\"Snow\"} "
  -- layer 3, CR 612 (Magical Hack: from -> to).
  Spec.it s "ChangeWord" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.ChangeWord (ChangeWord.MkChangeWord (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Mountain)) (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Island))))
      " {\"type\":\"ChangeWord\",\"value\":{\"from\":{\"type\":\"Mountain\"},\"to\":{\"type\":\"Island\"}}} "
  -- layer 3, CR 612.1 (Swirl the Mists: every colour word -> the chosen one).
  Spec.it s "ChosenColorWord" $
    CommonSpec.assertCodec
      s
      codec
      Modification.ChosenColorWord
      " {\"type\":\"ChosenColorWord\"} "
  -- layer 2, CR 613.1b: the PlayerId is BAKED at effect creation, unlike
  -- SetControllerToSource below.
  Spec.it s "SetController carries its baked PlayerId" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetController (PlayerId.MkPlayerId 0))
      " {\"type\":\"SetController\",\"value\":0} "
  -- layer 2, CR 613.1b: the only shape a printed static ability can grant
  -- control with, since the controller is DERIVED at projection time rather
  -- than baked. Must not decode as SetController.
  Spec.it s "SetControllerToSource" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetControllerToSource Nothing)
      " {\"type\":\"SetControllerToSource\"} "
  Spec.it s "SetControllerToSource naming a designation" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetControllerToSource (Just (SoleDesignation.Crown Crown.Monarch)))
      " {\"type\":\"SetControllerToSource\",\"value\":\"Monarch\"} "
  -- layer 5, CR 613.1e / 105.3: a SET, not an add.
  Spec.it s "Colors Replace carries its colour set" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace (Set.singleton Color.Blue))
      " {\"type\":\"Colors\",\"value\":{\"mode\":\"Replace\",\"colors\":[\"Blue\"]}} "
  -- layer 5, CR 613.1e / 105.3: an ADD, not a set.
  Spec.it s "Colors InAddition" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Colors ColorScope.AsCharacteristic ChangeMode.InAddition (Set.singleton Color.Blue))
      " {\"type\":\"Colors\",\"value\":{\"mode\":\"InAddition\",\"colors\":[\"Blue\"]}} "
  -- Ghostly Flame: the scope rides beside the mode, and AsCharacteristic is
  -- the omitted default above.
  Spec.it s "Colors AsDamageSource" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Colors ColorScope.AsDamageSource ChangeMode.Replace Set.empty)
      " {\"type\":\"Colors\",\"value\":{\"scope\":\"AsDamageSource\",\"mode\":\"Replace\",\"colors\":[]}} "
  -- layer 5, CR 613.1e / 105.3: the colour is read at projection time off the
  -- effect's source, so the arm carries only whether it replaces or adds.
  Spec.it s "ChosenColor" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.ChosenColor ChangeMode.Replace)
      " {\"type\":\"ChosenColor\",\"value\":\"Replace\"} "
  -- layer 6, CR 702.165a.
  Spec.it s "GainAbilitiesOfSource" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainAbilitiesOfSource (SourceAbilities.Below (Set.singleton Keyword.Flash)))
      " {\"type\":\"GainAbilitiesOfSource\",\"value\":{\"type\":\"Below\",\"value\":[{\"type\":\"Flash\"}]}} "
  Spec.it s "GainThisAbility" $
    CommonSpec.assertCodec
      s
      codec
      Modification.GainThisAbility
      " {\"type\":\"GainThisAbility\"} "
  Spec.it s "GainChosenKeyword" $ CommonSpec.assertCodec s codec Modification.GainChosenKeyword " {\"type\":\"GainChosenKeyword\"} "
  Spec.it s "GainAbilitiesOfChosenCard" $ CommonSpec.assertCodec s codec Modification.GainAbilitiesOfChosenCard " {\"type\":\"GainAbilitiesOfChosenCard\"} "
  -- layer 6, CR 702.1c: which keywords to look for, and where.
  Spec.it s "GainKeywordsAmong" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainKeywordsAmong (KeywordDesignator.OfFamily KeywordFamily.Landwalk) (KeywordHolders.InZone Zone.Graveyard) (Filter.HasCardType CardType.Creature))
      " {\"type\":\"GainKeywordsAmong\",\"value\":{\"among\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"from\":{\"type\":\"InZone\",\"value\":\"Graveyard\"},\"keyword\":{\"type\":\"OfFamily\",\"value\":\"Landwalk\"}}} "
  -- layer 6, CR 607.2a: the abilities come off the linked cards, so the arm
  -- carries only which pile and the rider's restrictions.
  Spec.it s "GainCardAbilities" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainCardAbilities CardAbilities.MkCardAbilities {CardAbilities.from = LentCards.InExile, CardAbilities.cards = Filter.IsExiledWithSource ExiledPile.CraftMaterials, CardAbilities.triggered = False, CardAbilities.only = Nothing, CardAbilities.loyalty = Nothing, CardAbilities.restrictions = [ActivationRestriction.TimesEachTurn 1]})
      " {\"type\":\"GainCardAbilities\",\"value\":{\"cards\":{\"type\":\"IsExiledWithSource\",\"value\":{\"type\":\"CraftMaterials\"}},\"restrictions\":[{\"type\":\"TimesEachTurn\",\"value\":1}]}} "
  -- layer 6, CR 702.1d: the keyword a resolving lend recorded.
  Spec.it s "GainLentKeyword" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GainLentKeyword LentKeyword.MkLentKeyword {LentKeyword.keyword = Keyword.Flash, LentKeyword.instances = 1, LentKeyword.lender = AbilityName.MkAbilityName (Text.pack "acquiredFrom7"), LentKeyword.triggered = False, LentKeyword.restrictions = []})
      " {\"type\":\"GainLentKeyword\",\"value\":{\"keyword\":{\"type\":\"Flash\"},\"lender\":\"acquiredFrom7\"}} "
  -- layer 3, CR 612.5: which objects comes from the effect's affected set.
  Spec.it s "MoveTextBoxes" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.MoveTextBoxes TextBoxMove.Steal)
      " {\"type\":\"MoveTextBoxes\",\"value\":\"Steal\"} "

  Spec.it s "HasExiledTextBoxes" $
    CommonSpec.assertCodec
      s
      codec
      Modification.HasExiledTextBoxes
      " {\"type\":\"HasExiledTextBoxes\"} "
  -- layer 3, CR 612.7: Spy Kit's "all names of nonlegendary creature cards".
  Spec.it s "AddNamesMatching carries its filter" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.AddNamesMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary))]))
      " {\"type\":\"AddNamesMatching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"Not\",\"value\":{\"type\":\"HasSupertype\",\"value\":\"Legendary\"}}]}} "
  -- layer 3, CR 612.6: Volrath's Shapeshifter's "full text of that card",
  -- here with no text of its own beside it.
  Spec.it s "SetName carries the name" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetName ChangeMode.Replace (NameSource.Printed (CardName.MkCardName (Text.pack "Legitimate Businessperson"))))
      " {\"type\":\"SetName\",\"value\":{\"mode\":\"Replace\",\"name\":{\"type\":\"Printed\",\"value\":\"Legitimate Businessperson\"}}} "
  Spec.it s "InsertNameWords carries the word and its position" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.InsertNameWords (NameInsertion.MkNameInsertion (Text.pack "Hot Dog") 2))
      " {\"type\":\"InsertNameWords\",\"value\":{\"word\":\"Hot Dog\",\"after\":2}} "
  Spec.it s "DeleteNameInitial" $
    CommonSpec.assertCodec
      s
      codec
      Modification.DeleteNameInitial
      " {\"type\":\"DeleteNameInitial\"} "
  Spec.it s "HasFullText carries its graveyard and extra text" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.HasFullText (FullText.MkFullText (PlayerRef.Relative PlayerRelation.You) []))
      " {\"type\":\"HasFullText\",\"value\":{\"graveyard\":{\"type\":\"Relative\",\"value\":\"You\"},\"alsoHas\":[]}} "
  -- layer 7d, CR 613.4d: switches power and toughness. Payload-free.
  Spec.it s "SwitchPowerToughness" $
    CommonSpec.assertCodec
      s
      codec
      Modification.SwitchPowerToughness
      " {\"type\":\"SwitchPowerToughness\"} "
  Spec.it s "FixPowerToughness" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.FixPowerToughness 1 2)
      " {\"type\":\"FixPowerToughness\",\"value\":{\"power\":1,\"toughness\":2}} "
  Spec.it s "AssignCombatDamage" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.AssignCombatDamage (CombatDamageAmount.EqualTo Measure.Toughness))
      " {\"type\":\"AssignCombatDamage\",\"value\":{\"EqualTo\":\"Toughness\"}} "
  Spec.it s "AssignCombatDamageAs" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.AssignCombatDamageAs CombatDamageObligation.Optional CombatDamageOption.AsThoughUnblocked)
      " {\"type\":\"AssignCombatDamageAs\",\"value\":{\"option\":\"AsThoughUnblocked\"}} "
  Spec.it s "AssignCombatDamageAs, forced" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.AssignCombatDamageAs CombatDamageObligation.Mandatory CombatDamageOption.AsThoughUnblocked)
      " {\"type\":\"AssignCombatDamageAs\",\"value\":{\"obligation\":\"Mandatory\",\"option\":\"AsThoughUnblocked\"}} "
  -- layer 6, CR 702.184c: this object's controller's station abilities read
  -- toughness instead of power. Self-only.
  Spec.it s "GrantsController" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.GrantsController ControllerGrant.StationsUsingToughness)
      " {\"type\":\"GrantsController\",\"value\":\"StationsUsingToughness\"} "
  -- CR 702.122a / 702.171a: Deathless Pilot's "saddles Mounts and crews
  -- Vehicles as though its power were 2 greater".
  Spec.it s "TapsCounting" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.TapsCounting (Map.fromList [(TapKeyword.Crew, Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle)), (TapKeyword.Saddle, Filter.HasSubtype (Subtype.Listed ListedSubtype.Mount))]) (TapCount.GreaterBy 2))
      " {\"type\":\"TapsCounting\",\"value\":{\"keywords\":[{\"keyword\":\"Crew\",\"permanent\":{\"type\":\"HasSubtype\",\"value\":\"Vehicle\"}},{\"keyword\":\"Saddle\",\"permanent\":{\"type\":\"HasSubtype\",\"value\":\"Mount\"}}],\"count\":{\"type\":\"GreaterBy\",\"value\":2}}} "
  -- Interface Ace's "saddles Mounts and crews Vehicles using its toughness
  -- rather than its power".
  Spec.it s "TapsCounting using toughness" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.TapsCounting (Map.fromList [(TapKeyword.Crew, Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle)), (TapKeyword.Saddle, Filter.HasSubtype (Subtype.Listed ListedSubtype.Mount))]) TapCount.UsingToughness)
      " {\"type\":\"TapsCounting\",\"value\":{\"keywords\":[{\"keyword\":\"Crew\",\"permanent\":{\"type\":\"HasSubtype\",\"value\":\"Vehicle\"}},{\"keyword\":\"Saddle\",\"permanent\":{\"type\":\"HasSubtype\",\"value\":\"Mount\"}}],\"count\":{\"type\":\"UsingToughness\"}}} "
  -- CR 702.184a: Sulu, Heroic Helmsman's "stations Spacecraft and crews
  -- Vehicles as though his power were tripled".
  Spec.it s "TapsCounting for station" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.TapsCounting (Map.fromList [(TapKeyword.Crew, Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle)), (TapKeyword.Station, Filter.HasSubtype (Subtype.Listed ListedSubtype.Spacecraft))]) (TapCount.Multiplied 3))
      " {\"type\":\"TapsCounting\",\"value\":{\"keywords\":[{\"keyword\":\"Crew\",\"permanent\":{\"type\":\"HasSubtype\",\"value\":\"Vehicle\"}},{\"keyword\":\"Station\",\"permanent\":{\"type\":\"HasSubtype\",\"value\":\"Spacecraft\"}}],\"count\":{\"type\":\"Multiplied\",\"value\":3}}} "
  -- Alchemy's "intensifies by 1" (Static Discharge).
  Spec.it s "Intensify" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Intensify (Quantity.Literal 1))
      " {\"type\":\"Intensify\",\"value\":{\"type\":\"Literal\",\"value\":1}} "
  -- Mapping the Maze's "incorporates {U}".
  Spec.it s "IncreaseCost" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.IncreaseCost (ManaCost.MkManaCost [ManaSymbol.Generic 1]))
      " {\"type\":\"IncreaseCost\",\"value\":[{\"type\":\"Generic\",\"value\":1}]} "
  Spec.it s "SetManaCost" $
    CommonSpec.assertCodec
      s
      (Modification.codec Common.text)
      (Modification.SetManaCost (ManaCost.MkManaCost [ManaSymbol.Generic 5]))
      " {\"type\":\"SetManaCost\",\"value\":[{\"type\":\"Generic\",\"value\":5}]} "
  Spec.it s "SetManaValue" $
    CommonSpec.assertCodec
      s
      (Modification.codec Common.text)
      (Modification.SetManaValue 10)
      " {\"type\":\"SetManaValue\",\"value\":10} "
  Spec.it s "CantBeGoaded" $
    CommonSpec.assertCodec
      s
      (Modification.codec Common.text)
      Modification.CantBeGoaded
      " {\"type\":\"CantBeGoaded\"} "
  Spec.it s "SharesBonuses" $
    CommonSpec.assertCodec
      s
      (Modification.codec Common.text)
      (Modification.SharesBonuses (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)))
      " {\"type\":\"SharesBonuses\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Equipment\"}} "
  -- Planeswalkerificate's "its toughness becomes its loyalty".
  Spec.it s "NotesExiled" $
    CommonSpec.assertCodec
      s
      (Modification.codec Common.text)
      Modification.NotesExiled
      " {\"type\":\"NotesExiled\"} "
  Spec.it s "SetPrinted" $ do
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetPrinted PrintedQuality.Artist Nothing)
      " {\"type\":\"SetPrinted\",\"value\":{\"quality\":\"Artist\"}} "
    CommonSpec.assertCodec
      s
      codec
      (Modification.SetPrinted PrintedQuality.Set (Just (Text.pack "LEA")))
      " {\"type\":\"SetPrinted\",\"value\":{\"quality\":\"Set\",\"value\":\"LEA\"}} "
    Foldable.for_ ["Watermark", "Border", "Rarity"] $ \quality ->
      Spec.assertBool
        s
        (Either.isLeft (Common.parse (Text.pack (" {\"type\":\"SetPrinted\",\"value\":{\"quality\":\"" <> quality <> "\"}} ")) >>= Codec.decode codec))
        (quality <> " is refused")
  Spec.it s "LoyaltyIs" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LoyaltyIs LoyaltyMeasure.Toughness)
      " {\"type\":\"LoyaltyIs\",\"value\":{\"type\":\"Toughness\"}} "
  Spec.it s "ExchangeCounterBonuses" $
    CommonSpec.assertCodec
      s
      codec
      Modification.ExchangeCounterBonuses
      " {\"type\":\"ExchangeCounterBonuses\"} "
  -- CR 120.6: Zilortha, Strength Incarnate's lethal damage by power.
  Spec.it s "LethalDamage" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.LethalDamage LethalDamage.MeasuredByPower)
      " {\"type\":\"LethalDamage\",\"value\":\"MeasuredByPower\"} "
  -- CR 701.15b: Koloth, Tribble Hunter's "are goaded".
  Spec.it s "Goaded" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Goaded Nothing)
      " {\"type\":\"Goaded\"} "
  -- CR 608.2h: Balefang the Unslayable's goader, baked as its trigger resolves.
  Spec.it s "Goaded carries its baked goader" $
    CommonSpec.assertCodec
      s
      codec
      (Modification.Goaded (Just (PlayerId.MkPlayerId 0)))
      " {\"type\":\"Goaded\",\"value\":0} "
  -- layer 6, CR 613.1f: a whole quoted activated ability, Presence of Gond's
  -- "{T}: Create a 1/1 green Elf Warrior creature token" reduced to its cost.
  Spec.it s "GainAbility" $
    CommonSpec.assertCodec
      s
      codec
      ( Modification.GainAbility
          ( GrantedAbility.Activated
              ( ActivatedAbility.MkActivatedAbility
                  (Cost.MkCost Nothing [CostComponent.TapThis])
                  []
                  []
                  Nothing
                  (Modal.MkModal (Seq.singleton (Mode.MkMode Seq.empty Map.empty)) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty)
                  []
                  (Activator.Related PlayerRelation.You)
                  Nothing
                  Nothing
                  Nothing
                  Copyability.Copyable
                  Nothing
              )
          )
      )
      " {\"type\":\"GainAbility\",\"value\":{\"type\":\"Activated\",\"value\":{\"cost\":{\"mana\":null,\"components\":[{\"type\":\"TapThis\"}]},\"modal\":{\"modes\":[{}]}}}} "
