{-# LANGUAGE Safe #-}

module Parun.Codec.ManaRestrictionSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaRestriction as ManaRestriction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaRestriction" $ do
  -- Mishra's Workshop: one key, and the absent one is a refusal.
  Spec.it s "only casts" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      (ManaRestriction.onlyCasts (Filter.HasCardType CardType.Artifact))
      " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  -- Omen Hawker: the other key, with CR 106.6 saying nothing about which
  -- abilities -- @And []@ being Parun.Types.Filter's trivial predicate.
  Spec.it s "only activations" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none {ManaRestriction.activations = Just (Filter.And [])}
      " {\"activations\":{\"type\":\"And\",\"value\":[]}} "
  -- Dalakos, Crafter of Wonders' "spend this mana only to cast artifact spells
  -- or activate abilities of artifacts": both keys, with a predicate each.
  Spec.it s "both, with a filter each" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.casts = Just (Filter.HasCardType CardType.Artifact),
          ManaRestriction.activations = Just (Filter.HasCardType CardType.Artifact)
        }
      " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"},\"activations\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  -- Sorcerer Class's "only to cast an instant or sorcery spell or to gain a
  -- Class level": a cast key beside CR 717.2c's ability key.
  Spec.it s "casts and keyword abilities" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.casts = Just (Filter.HasCardType CardType.Instant),
          ManaRestriction.keywordAbilities = Just (KeywordDesignator.OfFamily KeywordFamily.ClassLevel)
        }
      " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"keywordAbilities\":{\"type\":\"OfFamily\",\"value\":\"ClassLevel\"}} "
  -- Overgrown Zealot's "spend this mana only to turn permanents face up": the
  -- special-action key alone, with CR 116.2b saying nothing about WHICH
  -- permanents.
  Spec.it s "only turning permanents face up" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none {ManaRestriction.turnsFaceUp = Just (Filter.And [])}
      " {\"turnsFaceUp\":{\"type\":\"And\",\"value\":[]}} "
  -- Qarsi Deceiver's "cast a face-down creature spell, pay a mana cost to turn
  -- a manifested creature face up, or pay a morph cost": a cast key beside the
  -- procedures CR 701.40b and CR 702.37e name.
  Spec.it s "a cast and two turn-up procedures" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.casts = Just Filter.IsFaceDown,
          ManaRestriction.turnUpProcedures = Set.fromList [TurnUpProcedure.Morph, TurnUpProcedure.Manifest]
        }
      " {\"casts\":{\"type\":\"IsFaceDown\"},\"turnUpProcedures\":[\"Morph\",\"Manifest\"]} "
  -- Creeping Peeper's "spend this mana only to cast an enchantment spell, unlock
  -- a door, or turn a permanent face up": three kinds in one clause, which is
  -- what says unlocking and turning face up are two keys and not one.
  Spec.it s "a cast, an unlock and a turn-up at once" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.casts = Just (Filter.HasCardType CardType.Enchantment),
          ManaRestriction.unlocks = Just (Filter.And []),
          ManaRestriction.turnsFaceUp = Just (Filter.And [])
        }
      " {\"casts\":{\"type\":\"HasCardType\",\"value\":\"Enchantment\"},\"unlocks\":{\"type\":\"And\",\"value\":[]},\"turnsFaceUp\":{\"type\":\"And\",\"value\":[]}} "
  -- Karfell Harbinger's "only to foretell a card from your hand or cast an
  -- instant or sorcery spell": CR 116.2h's key beside a cast key.
  Spec.it s "a foretell and a cast" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.casts = Just (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]),
          ManaRestriction.foretells = Just (Filter.And [])
        }
      " {\"casts\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Instant\"},{\"type\":\"HasCardType\",\"value\":\"Sorcery\"}]},\"foretells\":{\"type\":\"And\",\"value\":[]}} "
  -- Hydraulic Helper's "can't be spent to cast a nonartifact spell": the cast
  -- key under a prohibition, leaving every other payment open.
  Spec.it s "a prohibition" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.casts = Just (Filter.Not (Filter.HasCardType CardType.Artifact)),
          ManaRestriction.prohibits = True
        }
      " {\"casts\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"prohibits\":true} "
  -- Second City's "only to cast your second spell in a turn".
  Spec.it s "the second spell" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      (ManaRestriction.onlyCasts (Filter.And [])) {ManaRestriction.nthCast = Just 2}
      " {\"casts\":{\"type\":\"And\",\"value\":[]},\"nthCast\":2} "
  -- Mishra's Toy Workshop's "only on spells and abilities that put tokens onto
  -- the battlefield".
  Spec.it s "what makes tokens" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none {ManaRestriction.casts = Just (Filter.And []), ManaRestriction.activations = Just (Filter.And []), ManaRestriction.makesTokens = True}
      " {\"casts\":{\"type\":\"And\",\"value\":[]},\"activations\":{\"type\":\"And\",\"value\":[]},\"makesTokens\":true} "
  -- Underdome's "only to pay Un-costs", the half paid as one resolves.
  Spec.it s "what is paid on resolution" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none {ManaRestriction.resolutions = Just Filter.IsUnCard}
      " {\"resolutions\":{\"type\":\"IsUnCard\"}} "
  -- Jegantha, the Wellspring's "can't be spent to pay generic mana costs": a
  -- prohibition naming no payment, barring only the generic symbols.
  Spec.it s "no generic mana" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.prohibits = True,
          ManaRestriction.paysGeneric = False
        }
      " {\"prohibits\":true,\"paysGeneric\":false} "
  -- Cultivator Drone's "or pay a cost that contains {C}": a third clause beside
  -- the two payment kinds, naming no object.
  Spec.it s "costs containing colorless" $
    CommonSpec.assertCodec
      s
      ManaRestriction.codec
      ManaRestriction.none
        { ManaRestriction.activations = Just (Filter.And []),
          ManaRestriction.paysCostsContaining = Set.singleton (ManaSymbolKind.PlainSymbol ManaType.Colorless)
        }
      " {\"activations\":{\"type\":\"And\",\"value\":[]},\"paysCostsContaining\":[{\"type\":\"PlainSymbol\",\"value\":{\"type\":\"Colorless\"}}]} "
