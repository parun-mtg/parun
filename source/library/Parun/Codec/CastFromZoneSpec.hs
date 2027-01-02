{-# LANGUAGE Safe #-}

module Parun.Codec.CastFromZoneSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastFromZone as CastFromZone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastFromZone" $ do
  -- Yawgmoth's Will's shape: your own graveyard, every card in it.
  Spec.it s "MkCastFromZone, both keys" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]}} "
  -- Sen Triplets' shape: the hand of the player a target slot named.
  Spec.it s "a slot names whose zone" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Hand, InZone.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "opponent"))}),
            CastFromZone.matching = Filter.HasCardType CardType.Creature,
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Hand\",\"player\":{\"type\":\"InSlot\",\"value\":\"opponent\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Johann, Apprentice Sorcerer's shape: the top of your own library, once each
  -- turn. The key the two cases above omit, which is what says the default is a
  -- default and not the only value that decodes.
  Spec.it s "a once-each-turn budget" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Library, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.OnceEachTurn,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Library\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"limit\":\"OnceEachTurn\"} "
  -- Serra Paragon's shape: your own graveyard, once during each of your turns,
  -- a land played or a spell cast.
  Spec.it s "a play verb" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.OnceEachOfYourTurns,
            CastFromZone.verb = PermissionVerb.Play,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"limit\":\"OnceEachOfYourTurns\",\"verb\":\"Play\"} "
  -- Shaman's Trance's shape: other players' graveyards, played from as though
  -- they were yours (CR 609.4a).
  Spec.it s "as though yours" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.AnotherPlayer}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Play,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = True,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"AnotherPlayer\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"verb\":\"Play\",\"asThoughYours\":true} "
  -- Tinybones, Bauble Burglar's rider.
  Spec.it s "a spending rider" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Exile, InZone.player = PlayerRef.Relative PlayerRelation.AnyPlayer}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AnyType,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Exile\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"spending\":\"AnyType\"} "
  -- Dawnhand Dissident's shape: the cards exiled with it, for three counters
  -- removed from among your creatures on top of the spell's other costs.
  Spec.it s "a linked pool and an additional cost" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Exile, InZone.player = PlayerRef.Relative PlayerRelation.AnyPlayer}),
            CastFromZone.matching = Filter.HasCardType CardType.Creature,
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.InExiledPile ExiledPile.OwnAbilities,
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.additionalCosts = [CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed 3)) WhichCounters.OfAnyKind (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) CounterSpread.FromAmong Nothing)],
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Exile\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"pool\":{\"type\":\"InExiledPile\",\"value\":{\"type\":\"OwnAbilities\"}},\"additionalCosts\":[{\"type\":\"RemoveCounters\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":3},\"kind\":{\"type\":\"OfAnyKind\"},\"spread\":\"FromAmong\",\"whichPermanent\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}]}}}]} "
  -- Urianger Augurelt's Play Arcanum: cards exiled with the source, played this
  -- turn, and a spell cast this way costs {2} less (CR 601.2f).
  Spec.it s "a reduction" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Exile, InZone.player = PlayerRef.Relative PlayerRelation.AnyPlayer}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Play,
            CastFromZone.pool = PermissionPool.InExiledPile ExiledPile.OwnAbilities,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 2,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Exile\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"verb\":\"Play\",\"pool\":{\"type\":\"InExiledPile\",\"value\":{\"type\":\"OwnAbilities\"}},\"reduction\":2} "
  -- Zaffai and the Tempests: once during each of your turns, an instant or
  -- sorcery from your hand without paying its mana cost (CR 118.9).
  Spec.it s "an alternative cost" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Hand, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery],
            CastFromZone.limit = PermissionLimit.OnceEachOfYourTurns,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])),
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Hand\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Instant\"},{\"type\":\"HasCardType\",\"value\":\"Sorcery\"}]},\"limit\":\"OnceEachOfYourTurns\",\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]}} "
  -- Leonardo, Sewer Samurai: a creature cast this way enters with a finality
  -- counter (CR 614.1d).
  Spec.it s "entry counters" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Just (WithCounters.one CounterKind.Finality (Quantity.Literal 1)),
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"entersWith\":[{\"kind\":{\"type\":\"Finality\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]} "
  -- Edgar, Master Machinist: an artifact cast this way enters tapped (CR
  -- 614.1d).
  Spec.it s "entering tapped" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.HasCardType CardType.Artifact,
            CastFromZone.limit = PermissionLimit.OnceEachOfYourTurns,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Tapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"},\"limit\":\"OnceEachOfYourTurns\",\"spellEnters\":\"Tapped\"} "
  -- The Tomb of Aclazotz: a creature cast this way enters with a finality
  -- counter and is a Vampire in addition to its other types (CR 205.1b).
  Spec.it s "added creature types" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.HasCardType CardType.Creature,
            CastFromZone.limit = PermissionLimit.OncePerEffect,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Just (WithCounters.one CounterKind.Finality (Quantity.Literal 1)),
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.singleton (Subtype.Listed ListedSubtype.Vampire),
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"limit\":\"OncePerEffect\",\"entersWith\":[{\"kind\":{\"type\":\"Finality\"},\"count\":{\"type\":\"Literal\",\"value\":1}}],\"creatureTypes\":[\"Vampire\"]} "
  -- Maralen, Fae Ascendant's shape: a mana value compared against a count
  -- read for the permission's source (CR 109.5).
  Spec.it s "a computed bound" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Exile, InZone.player = PlayerRef.Relative PlayerRelation.AnyPlayer}),
            CastFromZone.matching = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost Operand.EnclosingAmount),
            CastFromZone.limit = PermissionLimit.OnceEachTurn,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.InExiledPile ExiledPile.OwnAbilities,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])),
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Just (Quantity.Literal 2),
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Exile\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"Measures\",\"value\":{\"measure\":\"ManaValue\",\"comparison\":\"AtMost\",\"operand\":{\"type\":\"EnclosingAmount\"}}},\"limit\":\"OnceEachTurn\",\"pool\":{\"type\":\"InExiledPile\",\"value\":{\"type\":\"OwnAbilities\"}},\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]},\"amount\":{\"type\":\"Literal\",\"value\":2}} "
  -- The Great Work: instant and sorcery spells from any graveyard, each
  -- exiled instead of being put into a graveyard (CR 614.1a).
  Spec.it s "exiled instead" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.AnyPlayer}),
            CastFromZone.matching = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery],
            CastFromZone.limit = PermissionLimit.Unlimited,
            CastFromZone.verb = PermissionVerb.Cast,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Just PlayerRelation.AnyPlayer,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = False,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Instant\"},{\"type\":\"HasCardType\",\"value\":\"Sorcery\"}]},\"exiledInstead\":\"AnyPlayer\"} "
  -- The Holodeck: a permanent card from your graveyard or from outside the
  -- game (CR 400.11), once during each of your turns.
  Spec.it s "outside the game" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Just (InZone.MkInZone {InZone.zone = Zone.Graveyard, InZone.player = PlayerRef.Relative PlayerRelation.You}),
            CastFromZone.matching = Filter.HasCardType CardType.Land,
            CastFromZone.limit = PermissionLimit.OnceEachOfYourTurns,
            CastFromZone.verb = PermissionVerb.Play,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = True,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"limit\":\"OnceEachOfYourTurns\",\"verb\":\"Play\",\"outsideTheGame\":true} "
  -- Wish: a card you own from outside the game, opening no zone (CR 400.11).
  Spec.it s "outside the game alone" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Nothing,
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.OncePerEffect,
            CastFromZone.verb = PermissionVerb.Play,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = True,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = False
          }
      )
      " {\"matching\":{\"type\":\"And\",\"value\":[]},\"limit\":\"OncePerEffect\",\"verb\":\"Play\",\"outsideTheGame\":true} "
  -- Playtest Wish (CR 903.11).
  Spec.it s "a permission reaching into a Commander game" $
    CommonSpec.assertCodec
      s
      CastFromZone.codec
      ( CastFromZone.MkCastFromZone
          { CastFromZone.from = Nothing,
            CastFromZone.matching = Filter.And [],
            CastFromZone.limit = PermissionLimit.OncePerEffect,
            CastFromZone.verb = PermissionVerb.Play,
            CastFromZone.pool = PermissionPool.EveryCard,
            CastFromZone.additionalCosts = [],
            CastFromZone.reduction = 0,
            CastFromZone.spending = ManaSpending.AsProduced,
            CastFromZone.alternativeCost = Nothing,
            CastFromZone.entersWith = Nothing,
            CastFromZone.spellEnters = TapState.Untapped,
            CastFromZone.exiledInstead = Nothing,
            CastFromZone.amount = Nothing,
            CastFromZone.creatureTypes = Set.empty,
            CastFromZone.outsideTheGame = True,
            CastFromZone.asThoughYours = False,
            CastFromZone.spendOnly = Nothing,
            CastFromZone.intoCommanderGames = True
          }
      )
      " {\"matching\":{\"type\":\"And\",\"value\":[]},\"limit\":\"OncePerEffect\",\"verb\":\"Play\",\"outsideTheGame\":true,\"intoCommanderGames\":true} "
  Spec.it s "rejects a permission opening nothing" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastFromZone.codec =<< Common.parse (Text.pack "{\"matching\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure"
  -- Unprinted: a permission to cast cards as an Adventure, so refused.
  Spec.it s "rejects casting as an Adventure" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastFromZone.codec =<< Common.parse (Text.pack "{\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"verb\":\"CastAsAdventure\"}")))
      "expected a decode failure"
  Spec.it s "rejects an exile rider watching an opponent's graveyard" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastFromZone.codec =<< Common.parse (Text.pack "{\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"exiledInstead\":\"Opponent\"}")))
      "expected a decode failure"
  -- PlayerEffect.PlayLandsFrom is the land-only permission over a zone.
  Spec.it s "rejects a land-only verb" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastFromZone.codec =<< Common.parse (Text.pack "{\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"verb\":\"PlayLand\"}")))
      "expected a decode failure"
  -- Unprinted: "as though those cards were in your graveyard" over any zone
  -- but a graveyard, so refused.
  Spec.it s "rejects as though yours outside a graveyard" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastFromZone.codec =<< Common.parse (Text.pack "{\"from\":{\"zone\":\"Exile\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"asThoughYours\":true}")))
      "expected a decode failure"
  -- Parun.Engine.Cast.pileCandidates narrows a library to its top card for
  -- every permission, so a top-card pool is a graveyard's alone.
  Spec.it s "rejects a top-card pool outside a graveyard" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastFromZone.codec =<< Common.parse (Text.pack "{\"from\":{\"zone\":\"Library\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"pool\":{\"type\":\"TopCard\"}}")))
      "expected a decode failure"
