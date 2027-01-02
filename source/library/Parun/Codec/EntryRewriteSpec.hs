{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRewriteSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.EntryRewrite as EntryRewrite
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryFlip as EntryFlip
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PayToEnterBy as PayToEnterBy
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryRewrite" $ do
  -- CR 707.5: Clone becomes a copy as it enters, excepting nothing -- so the
  -- exception list is omitted and only the eligible filter is written.
  Spec.it s "AsCopy (Clone)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) (Quantity.Literal 1) Nothing [] False Seq.empty (CopyDomain.InZone Zone.Battlefield) Nothing CopyRecipient.ThisObject True))
      " {\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 707.9b / 707.9d: Quicksilver Gargantuan's "except it's 7/7".
  Spec.it s "AsCopy with an exception (Quicksilver Gargantuan)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) (Quantity.Literal 1) Nothing [CopyClause.MkCopyClause Nothing [CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness 7 7))] Nothing False] False Seq.empty (CopyDomain.InZone Zone.Battlefield) Nothing CopyRecipient.ThisObject True))
      " {\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"clauses\":[{\"exceptions\":[{\"type\":\"SetPowerToughness\",\"value\":{\"type\":\"Numbers\",\"value\":{\"power\":7,\"toughness\":7}}}]}]}} "
  -- The narrowed set the widening exists for (#1512): Copy Enchantment's "any
  -- enchantment", where Clone's is "any creature".
  Spec.it s "AsCopy with a narrower eligible set (Copy Enchantment)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Enchantment) (Quantity.Literal 1) Nothing [] False Seq.empty (CopyDomain.InZone Zone.Battlefield) Nothing CopyRecipient.ThisObject True))
      " {\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Enchantment\"}}} "
  -- CR 208.2b: two P/T-and-keyword choices, enough to show the keyword union
  -- isn't lost on the wire.
  Spec.it s "ChoiceOf (Primal Plasma)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      ( EntryRewrite.ChoiceOf
          [ EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 3 3), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty},
            EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 1 6), EntryOption.keywords = Set.singleton Keyword.Defender, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}
          ]
      )
      " {\"type\":\"ChoiceOf\",\"value\":[{\"size\":{\"power\":3,\"toughness\":3}},{\"size\":{\"power\":1,\"toughness\":6},\"keywords\":[{\"type\":\"Defender\"}]}]} "
  -- CR 614.1c with CR 705.2: the same two shapes picked by a coin instead of by
  -- a player, keyed by face rather than listed.
  Spec.it s "ChoiceByCoinFlip (Molten Sentry)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      ( EntryRewrite.ChoiceByCoinFlip
          EntryFlip.MkEntryFlip
            { EntryFlip.heads = EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 5 2), EntryOption.keywords = Set.singleton Keyword.Haste, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty},
              EntryFlip.tails = EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 2 5), EntryOption.keywords = Set.singleton Keyword.Defender, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}
            }
      )
      " {\"type\":\"ChoiceByCoinFlip\",\"value\":{\"heads\":{\"size\":{\"power\":5,\"toughness\":2},\"keywords\":[{\"type\":\"Haste\"}]},\"tails\":{\"size\":{\"power\":2,\"toughness\":5},\"keywords\":[{\"type\":\"Defender\"}]}}} "
  -- CR 614.1c: an as-enters choice of a quality.
  Spec.it s "ChooseQuality (Tablet of the Guilds)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChooseQuality PlayerRelation.You (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 2 2) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice))
      " {\"type\":\"ChooseQuality\",\"value\":{\"quality\":{\"type\":\"Colors\",\"value\":{\"least\":2,\"most\":2}}}} "
  -- CR 614.1c: an as-enters choice made by an opponent.
  Spec.it s "ChooseQuality by an opponent (Callous Oppressor)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChooseQuality PlayerRelation.Opponent (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType)))
      " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":\"Opponent\",\"quality\":{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\"}}}} "
  -- CR 702.155b / 715.3b: read ahead's pair of intrinsic abilities as one
  -- rewrite, payload-free because rule 715.2d reads the bound off the Saga.
  Spec.it s "ReadAhead (Love Song of Night and Day)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.ReadAhead
      " {\"type\":\"ReadAhead\"} "
  -- CR 614.1c / 102.3: an as-enters player choice, narrowed by its relation --
  -- Booby Trap's "choose an opponent".
  Spec.it s "ChoosePlayer (Booby Trap)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChoosePlayer ChoiceOrdinal.First PlayerRelation.Opponent False)
      " {\"type\":\"ChoosePlayer\",\"value\":\"Opponent\"} "
  Spec.it s "SecretlyChoosePlayer (Guardian Archon)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChoosePlayer ChoiceOrdinal.First PlayerRelation.Opponent True)
      " {\"type\":\"SecretlyChoosePlayer\",\"value\":\"Opponent\"} "
  -- CR 607.2d: the second of two such choices.
  Spec.it s "ChooseAnotherPlayer (Sower of Discord)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChoosePlayer ChoiceOrdinal.Second PlayerRelation.AnyPlayer False)
      " {\"type\":\"ChooseAnotherPlayer\",\"value\":{\"ordinal\":\"Second\",\"relation\":\"AnyPlayer\"}} "
  -- CR 614.1c / 201.4a: an as-enters name choice, carrying the restriction on
  -- which cards' names may be chosen -- Null Chamber's "other than a basic land
  -- card name", which is a supertype and a card type together.
  Spec.it s "ChooseCardNames (Null Chamber)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChooseCardNames (Filter.Not (Filter.And [Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic), Filter.HasCardType CardType.Land])))
      " {\"type\":\"ChooseCardNames\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasSupertype\",\"value\":\"Basic\"},{\"type\":\"HasCardType\",\"value\":\"Land\"}]}}} "
  Spec.it s "NameIt (Naming Screen)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.NameIt 4)
      " {\"type\":\"NameIt\",\"value\":4} "
  -- CR 614.1c / 201.4a: the one-chooser twin, whose restriction Runed Halo
  -- leaves empty.
  Spec.it s "ChooseQuality of a card name (Runed Halo)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChooseQuality PlayerRelation.You (ChosenQuality.CardName (Filter.And [])))
      " {\"type\":\"ChooseQuality\",\"value\":{\"quality\":{\"type\":\"CardName\",\"value\":{\"type\":\"And\",\"value\":[]}}}} "
  -- CR 614.1c / 306.5b: a planeswalker's intrinsic entry-with-counters rewrite.
  Spec.it s "WithCounters (planeswalker loyalty)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.WithCounters (WithCounters.one CounterKind.Loyalty (Quantity.Literal 3)))
      " {\"type\":\"WithCounters\",\"value\":[{\"kind\":{\"type\":\"Loyalty\"},\"count\":{\"type\":\"Literal\",\"value\":3}}]} "
  -- CR 614.1c: Boot Nipper's choice of one counter kind from a pool of two.
  Spec.it s "ChoiceOfCounters (Boot Nipper)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ChoiceOfCounters (ChoiceOfCounters.MkChoiceOfCounters (WithCounters.MkWithCounters (Map.fromList [(CounterKind.Keyword Keyword.Deathtouch, Quantity.Literal 1), (CounterKind.Keyword Keyword.Lifelink, Quantity.Literal 1)])) 1))
      " {\"type\":\"ChoiceOfCounters\",\"value\":{\"count\":1,\"from\":[{\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Deathtouch\"}},\"count\":{\"type\":\"Literal\",\"value\":1}},{\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Lifelink\"}},\"count\":{\"type\":\"Literal\",\"value\":1}}]}} "
  -- CR 614.1c: Blue, Loyal Raptor's kinds, read off the row's own source.
  Spec.it s "WithCounterOfEachKind (Blue, Loyal Raptor)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.WithCounterOfEachKind Filter.IsSource)
      " {\"type\":\"WithCounterOfEachKind\",\"value\":{\"type\":\"IsSource\"}} "
  -- CR 614.1c: Faerie Squadron's whole clause, counters and keyword in ONE row
  -- (see #3288). A set of keywords, since "with first strike and trample"
  -- (Cetavolver) is one clause naming two.
  Spec.it s "EntersWith (Faerie Squadron)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.EntersWith (EntersWith.MkEntersWith (Just (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 2))) (Set.singleton Keyword.Flying) Seq.empty Set.empty))
      " {\"type\":\"EntersWith\",\"value\":{\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":2}}],\"keywords\":[{\"type\":\"Flying\"}]}} "
  -- CR 702.136a: riot's rewrite, payload-free because rule 702.136a fixes both
  -- halves. Minted from a keyword rather than written by a card, and round-tripped
  -- anyway, because every arm of this type is.
  Spec.it s "Riot (Zhur-Taa Goblin)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.Riot
      " {\"type\":\"Riot\"} "
  -- CR 702.98a: unleash's rewrite, riot's without the declining half, and
  -- payload-free for the same reason. Encoded distinctly from Riot, since a
  -- transcript of one must not decode as the other.
  Spec.it s "Unleash (Gore-House Chainwalker)" $ do
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.Unleash
      " {\"type\":\"Unleash\"} "
    Spec.assertBool s (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) EntryRewrite.Unleash /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) EntryRewrite.Riot) "unleash and riot encode differently"
  Spec.it s "ChooseSide (Problematic Volcano)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.ChooseSide
      " {\"type\":\"ChooseSide\"} "
  -- CR 702.44a: sunburst's rewrite, payload-free for riot's reason -- rule
  -- 702.44a fixes both the counter kinds and where the count comes from. Encoded
  -- distinctly from Unleash, since a transcript of one must not decode as the
  -- other.
  Spec.it s "Sunburst (Suntouched Myr)" $ do
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.Sunburst
      " {\"type\":\"Sunburst\"} "
    Spec.assertBool s (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) EntryRewrite.Sunburst /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) EntryRewrite.Unleash) "sunburst and unleash encode differently"
  -- CR 702.43a / 702.44c: Modular--Sunburst's rewrite, distinct from Sunburst's,
  -- whose counter kind forks on card type.
  Spec.it s "ModularSunburst (Arcbound Wanderer)" $ do
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.ModularSunburst
      " {\"type\":\"ModularSunburst\"} "
    Spec.assertBool s (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) EntryRewrite.ModularSunburst /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) EntryRewrite.Sunburst) "modular--sunburst and sunburst encode differently"
  -- CR 702.54a: bloodthirst's rewrite, which DOES carry its N -- the printed
  -- number varies by card, where rule 702.136a fixes riot's. Encoded distinctly
  -- from WithCounters, whose payload names a counter kind rule 702.54a fixes.
  -- Rule 702.54b's X is the same arm with no number, since the sum it names is
  -- the board's rather than the card's.
  Spec.it s "Bloodthirst (Bloodrage Vampire)" $ do
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.Bloodthirst (Just 1))
      " {\"type\":\"Bloodthirst\",\"value\":1} "
    Spec.assertBool
      s
      (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Bloodthirst (Just 1)) /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.WithCounters (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 1))))
      "bloodthirst 1 is not an unconditional +1/+1 counter"
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.Bloodthirst Nothing)
      " {\"type\":\"Bloodthirst\"} "
    Spec.assertBool
      s
      (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Bloodthirst Nothing) /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Bloodthirst (Just 0)))
      "rule 702.54b's X is not bloodthirst 0"
  -- CR 702.104a: tribute's rewrite, whose payload is rule 702.104a's printed N.
  -- Bloodthirst's shape above with no Nothing in it, tribute having no X form.
  Spec.it s "Tribute (Snake of the Golden Grove)" $ do
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.Tribute 3)
      " {\"type\":\"Tribute\",\"value\":3} "
    Spec.assertBool
      s
      (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Tribute 3) /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Bloodthirst (Just 3)))
      "tribute 3 is not bloodthirst 3"
  -- CR 702.150a: compleated's rewrite, whose payload is the number of PHYREXIAN
  -- MANA SYMBOLS life was paid for rather than the counters subtracted -- rule
  -- 702.150a's "two" is the rule's. Encoded distinctly from Bloodthirst, which
  -- carries the same Natural and means something else entirely.
  Spec.it s "Compleated (Tamiyo, Compleated Sage)" $ do
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.Compleated 1)
      " {\"type\":\"Compleated\",\"value\":1} "
    Spec.assertBool
      s
      (Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Compleated 1) /= Codec.encode (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))) (EntryRewrite.Bloodthirst (Just 1)))
      "one Phyrexian symbol paid with life is not bloodthirst 1"
  -- CR 614.1c / 119.4: paying any amount of life as it enters, uncapped.
  Spec.it s "PayAnyLife (Phyrexian Processor)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.PayAnyLife Nothing)
      " {\"type\":\"PayAnyLife\"} "
  -- The cap a printing states, a Quantity.
  Spec.it s "PayAnyLife with a cap" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.PayAnyLife (Just (Quantity.Literal 2)))
      " {\"type\":\"PayAnyLife\",\"value\":{\"type\":\"Literal\",\"value\":2}} "
  -- CR 614.1d: the tap-state rewrite, one bare tag per state.
  Spec.it s "Tapped (Zof Bloodbog)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.EntersTapState TapState.Tapped)
      " {\"type\":\"Tapped\"} "
  Spec.it s "Untapped (Spelunking)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.EntersTapState TapState.Untapped)
      " {\"type\":\"Untapped\"} "
  -- CR 723.3a: the enters-prepared rewrite, payload-free because the rule fixes
  -- the designation and CR 723.3c the copy it mints.
  Spec.it s "Prepared (Pompous Battlemage)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.Prepared
      " {\"type\":\"Prepared\"} "
  Spec.it s "EntersAttacking (Kira Nerys, Firebrand)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.EntersAttacking
      " {\"type\":\"EntersAttacking\"} "
  -- CR 702.145b via CR 614.1d: the enters-transformed rewrite, payload-free
  -- because the rule fixes every half -- which face comes from the card's layout,
  -- and the condition from the game's designation.
  Spec.it s "EntersTransformed (Infestation Expert)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      EntryRewrite.EntersTransformed
      " {\"type\":\"EntersTransformed\"} "
  -- CR 614.1c: the same tap-state rewrite with a price on avoiding it, which is
  -- card text rather than a rule's, so unlike Tapped above it carries a payload.
  Spec.it s "OrTapped (Razorgrass Field)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.OrTapped (OrTapped.MkOrTapped (EntryPrice.PayLife 3) Nothing Nothing))
      " {\"type\":\"OrTapped\",\"value\":{\"price\":{\"type\":\"PayLife\",\"value\":3}}} "
  -- CR 616.1b: a control rewrite, carrying the recipient's relation to the
  -- source's controller.
  Spec.it s "UnderControlOf (Captive Audience)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.UnderControlOf PlayerRelation.Opponent)
      " {\"type\":\"UnderControlOf\",\"value\":\"Opponent\"} "
  Spec.it s "RevealAnyNumber (Arsenal Thresher)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.RevealAnyNumber (RevealAnyNumber.MkRevealAnyNumber (Filter.HasCardType CardType.Artifact) 1 CoEntering.Revealable))
      " {\"type\":\"RevealAnyNumber\",\"value\":{\"coEntering\":\"Revealable\",\"each\":1,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}}} "
  -- CR 614.1c / 701.21a: an as-enters sacrifice of any number, carrying both the
  -- criterion the chosen permanents must match -- Shimatsu the Bloodcloaked's is
  -- "any number of permanents", the empty conjunction -- and the counter kind the
  -- count buys.
  Spec.it s "ActOnPermanents (Shimatsu the Bloodcloaked)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents (Filter.And []) (Just CounterKind.PlusOnePlusOne) (Quantity.Literal 1) (EntryAct.Sacrifice SacrificeCause.Ordinary) EntryExtent.AnyNumber Nothing))
      " {\"type\":\"ActOnPermanents\",\"value\":{\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"And\",\"value\":[]},\"kind\":{\"type\":\"PlusOnePlusOne\"}}} "
  -- The same rewrite buying no counters: Wood Elemental's count is read back by
  -- a characteristic-defining ability instead (CR 208.2a), so the second element
  -- is null. Its criterion is the narrowing one -- an untapped Forest (CR 110.5).
  Spec.it s "ActOnPermanents with no counters (Wood Elemental)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Forest), Filter.Not Filter.IsTapped]) Nothing (Quantity.Literal 1) (EntryAct.Sacrifice SacrificeCause.Ordinary) EntryExtent.AnyNumber Nothing))
      " {\"type\":\"ActOnPermanents\",\"value\":{\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"And\",\"value\":[{\"type\":\"HasSubtype\",\"value\":\"Forest\"},{\"type\":\"Not\",\"value\":{\"type\":\"IsTapped\"}}]},\"kind\":null}} "
  -- CR 614.1a / 614.12: Heart of Yavimaya's "sacrifice a Forest instead".
  Spec.it s "PayToEnter (Heart of Yavimaya)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter 1 (Filter.HasSubtype (Subtype.Listed ListedSubtype.Forest)) PayToEnterBy.Sacrificing))
      " {\"type\":\"PayToEnter\",\"value\":{\"by\":\"Sacrificing\",\"count\":1,\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Forest\"}}} "
  -- CR 614.1c / 614.14: an as-enters exile, carrying the criterion the exiled
  -- card must match -- Living Lore's "an instant or sorcery card".
  Spec.it s "ExileFromGraveyard (Living Lore)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.ExileFromGraveyard (ExileFromGraveyard.MkExileFromGraveyard {ExileFromGraveyard.filter = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery], ExileFromGraveyard.players = PlayerScope.Related PlayerRelation.You, ExileFromGraveyard.count = HowMany.one, ExileFromGraveyard.orGraveyard = False, ExileFromGraveyard.kinds = [], ExileFromGraveyard.each = Quantity.Literal 1}))
      " {\"type\":\"ExileFromGraveyard\",\"value\":{\"filter\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Instant\"},{\"type\":\"HasCardType\",\"value\":\"Sorcery\"}]}}} "
  -- CR 614.1c / 301.5e: an as-enters host choice, carrying the filter the host
  -- must match -- Grifter's Blade's "a creature you control it could be attached
  -- to", CR 701.3a's atom written by the card.
  Spec.it s "EntersAttachedTo (Grifter's Blade)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.EntersAttachedTo (Filter.And [Filter.HasCardType CardType.Creature, Filter.CanHostSubject]))
      " {\"type\":\"EntersAttachedTo\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"CanHostSubject\"}]}} "
  Spec.it s "MergeInto (S.N.O.T.)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.MergeInto (Filter.HasCardType CardType.Creature))
      " {\"type\":\"MergeInto\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 614.1c: the rewrite that runs an effect -- Monstrous War-Leech's "mill
  -- four cards". Its "if it was kicked" is NOT here: that clause rides
  -- Parun.Types.PrintedReplacement one level up (CR 611.3a).
  Spec.it s "RunEffects (Monstrous War-Leech)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.RunEffects EntryRun.AsEnters (Seq.fromList [Effect.Type.Mill (Mill.MkMill (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 4) Nothing Nothing)]))
      " {\"type\":\"RunEffects\",\"value\":[{\"type\":\"Mill\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":4}}}]} "
  -- CR 614.1a: the same effects run after the entry, by the player who put
  -- the permanent there -- Land Equilibrium's "then sacrifices a land".
  Spec.it s "ThenPutterRuns" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.RunEffects EntryRun.ThenByPutter (Seq.fromList [Effect.Type.Mill (Mill.MkMill (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 4) Nothing Nothing)]))
      " {\"type\":\"ThenPutterRuns\",\"value\":[{\"type\":\"Mill\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":4}}}]} "
  -- CR 614.1c: the same effects run in the entry's own event, as Domesticated
  -- Mammoth's token is created.
  Spec.it s "RunAlongside" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.RunEffects EntryRun.Alongside (Seq.fromList [Effect.Type.Mill (Mill.MkMill (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 4) Nothing Nothing)]))
      " {\"type\":\"RunAlongside\",\"value\":[{\"type\":\"Mill\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":4}}}]} "
  -- CR 614.1c: one ability's rewrites in printed order, Multiversal Passage's
  -- choice and then its life payment.
  Spec.it s "InOrder (Multiversal Passage)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.InOrder False (EntryRewrite.ChooseQuality PlayerRelation.You (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.BasicLandType)) :| [EntryRewrite.OrTapped (OrTapped.MkOrTapped (EntryPrice.PayLife 2) Nothing Nothing)]))
      " {\"type\":\"InOrder\",\"value\":[{\"type\":\"ChooseQuality\",\"value\":{\"quality\":{\"type\":\"Subtype\",\"value\":{\"family\":\"BasicLandType\"}}}},{\"type\":\"OrTapped\",\"value\":{\"price\":{\"type\":\"PayLife\",\"value\":2}}}]} "
  -- CR 614.1c: the same sequence behind one "you may".
  Spec.it s "InOrder, optional (Mariposa Military Base)" $
    CommonSpec.assertCodec
      s
      (EntryRewrite.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (EntryRewrite.InOrder True (EntryRewrite.EntersTapState TapState.Tapped :| [EntryRewrite.Prepared]))
      " {\"type\":\"MayInOrder\",\"value\":[{\"type\":\"Tapped\"},{\"type\":\"Prepared\"}]} "
