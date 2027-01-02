{-# LANGUAGE Safe #-}

-- What an instruction is about, as Oracle text names it: target slots (CR
-- 115), the objects and players a reference names, and the numbers it reads.
module Parun.Oracle.Target where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Count as Count
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DivisionBound as DivisionBound
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.Exponentiation as Exponentiation
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Times as Times
import qualified Parun.Types.Together as Together
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- | What a renderer needs from around the instruction: what the card calls
-- itself, the mode's target slots, and how to print a keyword a filter names.
data Context = MkContext
  { self :: Text.Text,
    slots :: Map.Map SlotName.SlotName TargetSlot.TargetSlot,
    keyword :: Keyword.Keyword -> [Text.Text],
    -- | What may separate two sentences of one ability: a space, and for a
    -- spell's instructions a paragraph break too, since this tool pairs them
    -- as one unit. A paragraph break elsewhere starts another ability, as it
    -- does in a spell too (CR 113.2c). Free in a spell: one paragraph (Dark
    -- Offering) or two (Bargain).
    breaks :: [Text.Text],
    -- | What the instruction calls the objects and players its trigger event
    -- names (CR 603.2): "it" for the card a dying creature became (CR 400.7,
    -- CR 603.10a), "defending player" for the player an attacker attacks.
    bound :: Map.Map SlotName.SlotName Text.Text,
    -- | The slots naming a card the instruction's controller is known to
    -- own: what the source became once put into "your graveyard" (CR 404.1),
    -- which returns to "your hand" (Zodiac Dragon).
    owned :: [SlotName.SlotName],
    -- | The objects an earlier instruction of the mode has named, which a
    -- later one calls "it": "Put a +1/+1 counter on Silvar. It gains
    -- indestructible until end of turn."
    earlier :: [ObjectRef.ObjectRef],
    -- | The objects an earlier instruction of the mode changed the power and
    -- toughness of, whose next change is "an additional" one (Wild Might).
    pumped :: [ObjectRef.ObjectRef],
    -- | The slots an earlier instruction of the mode bound one coin flip of
    -- yours at (CR 705.2), which a later clause reads as "you win the flip"
    -- (Winter Sky).
    flips :: [SlotName.SlotName],
    -- | The tokens an earlier instruction of the mode created, which a later
    -- one may call "those tokens" (Gather the Townsfolk).
    made :: [Card.Card],
    -- | What the instructions call the object the source is attached to (CR
    -- 303.4b, CR 301.5a): "enchanted creature", "equipped creature", or
    -- nothing for a source that attaches to nothing.
    host :: [Text.Text],
    -- | What the card calls itself by name, which a sentence after "it" may
    -- return to: "If a Rat is attacking, this creature gains trample"
    -- (Charging Hooligan).
    ownName :: Text.Text,
    -- | The card types of the source, which a change that makes it a creature
    -- keeps: "This artifact becomes a 2/2 Beast artifact creature" (Darksteel
    -- Brute).
    types :: [CardType.CardType],
    -- | How an ability the source grants reads, quoted (CR 113.3d): the
    -- context of the object granted it, and the ability. Set where the
    -- abilities' own renderers are in scope ('Parun.Oracle.grantedText').
    granted :: Context -> GrantedAbility.GrantedAbility Card.Card -> [Text.Text]
  }

-- | Words that name something, with the target slots they announce (each slot
-- is named exactly once in a mode's text, CR 601.2c), their number, which
-- a later pronoun agrees with, and the target slots they name again without
-- announcing ("it" for an earlier "target creature").
data Reference = MkReference
  { wording :: Text.Text,
    mentions :: [SlotName.SlotName],
    number :: Filter.Number,
    antecedents :: [SlotName.SlotName]
  }
  deriving (Eq, Show)

-- | Whether a description of many objects reads "each" or "all": damage is
-- dealt to "each creature" and destruction is of "all creatures". A
-- continuous effect's objects may read "all" unless a qualifier describes
-- them, and may drop it: "All creatures get -1/-1" (Night of Souls'
-- Betrayal), "Soldier creatures have vigilance" (Mobilization); but only
-- "Creatures you control get +1/+1" (Glorious Anthem).
data Determiner
  = Each
  | All
  | Affected
  deriving (Eq, Show)

-- | The slot the engine binds the object an instruction is on to, which CR
-- 700.7 names "this" and CR 201.5 the card's name; the slot names are
-- Parun.Engine.Binding's, which this layer cannot import.
selfSlot :: SlotName.SlotName
selfSlot = SlotName.MkSlotName (Text.pack "self")

-- | The slot the engine binds the object a zone change made to (CR 400.7).
becameSlot :: SlotName.SlotName
becameSlot = SlotName.MkSlotName (Text.pack "became")

-- | The slot the engine binds the instruction's controller to, CR 109.5's
-- "you".
youSlot :: SlotName.SlotName
youSlot = SlotName.MkSlotName (Text.pack "you")

-- | The slot the engine binds a chosen X to (CR 107.3).
xSlot :: SlotName.SlotName
xSlot = SlotName.MkSlotName (Text.pack "X")

-- | The slot the engine binds the permanent sacrificed to pay the cost to (CR
-- 608.2h).
sacrificedSlot :: SlotName.SlotName
sacrificedSlot = SlotName.MkSlotName (Text.pack "thatSacrificedPermanent")

-- | What was sacrificed for an emerge cost (CR 702.119a).
emergedSlot :: SlotName.SlotName
emergedSlot = SlotName.MkSlotName (Text.pack "thatEmergeSacrifice")

-- | The card a cost discarded, as it last was (CR 608.2h).
discardedSlot :: SlotName.SlotName
discardedSlot = SlotName.MkSlotName (Text.pack "thatDiscardedCard")

-- | The slot the engine binds a card exiled to pay a cost to (CR 400.7j), which
-- this layer cannot import.
exiledSlot :: SlotName.SlotName
exiledSlot = SlotName.MkSlotName (Text.pack "thatExiledCard")

-- | The slot naming the permanent that granted the ability being read (CR
-- 113.3d), which a granted ability's cost may name.
grantingSlot :: SlotName.SlotName
grantingSlot = SlotName.MkSlotName (Text.pack "thatGrantingPermanent")

-- | The slot the engine binds the amount a trigger event carried to (CR
-- 603.2), "that much".
thatMuchSlot :: SlotName.SlotName
thatMuchSlot = SlotName.MkSlotName (Text.pack "thatMuch")

-- | The slot the engine binds how many counters a cost removed to, where the
-- cost is any number of them or all (CR 602.2b).
removedCountersSlot :: SlotName.SlotName
removedCountersSlot = SlotName.MkSlotName (Text.pack "thatManyCountersRemoved")

-- | The slot naming what the source was attached to as its ability triggered
-- ("that creature" after "enchanted creature's controller").
hostSlot :: SlotName.SlotName
hostSlot = SlotName.MkSlotName (Text.pack "thatHost")

-- | The slot the engine binds the players who took a "may" offered to several to.
mayersSlot :: SlotName.SlotName
mayersSlot = SlotName.MkSlotName (Text.pack "thoseWhoMay")

-- | The objects with the most votes (CR 701.38b).
electedSlot :: SlotName.SlotName
electedSlot = SlotName.MkSlotName (Text.pack "elected")

-- | The slot the engine binds the player facing a villainous choice to (CR
-- 701.55d).
facingSlot :: SlotName.SlotName
facingSlot = SlotName.MkSlotName (Text.pack "thoseFacing")

-- | The slots the engine binds the opponents to who, in the vote that finished,
-- voted for a choice you voted for, and for one you didn't.
votedWithYouSlot, votedOtherwiseSlot :: SlotName.SlotName
votedWithYouSlot = SlotName.MkSlotName (Text.pack "thoseWhoVotedWithYou")
votedOtherwiseSlot = SlotName.MkSlotName (Text.pack "thoseWhoVotedOtherwise")

-- | A number as digits ("3 damage", "4 life"), X, a power of X ("2ˣ"), or
-- the amount a trigger event carried ("that much damage").
amount :: Quantity.Quantity -> [Text.Text]
amount q = case q of
  Quantity.Literal n | n >= 0 -> [Text.pack (show n)]
  Quantity.InSlot s
    | s == xSlot -> [Text.pack "X"]
    | s == thatMuchSlot -> [Text.pack "that much"]
  -- Mathemagics' "2ˣ", the exponent written in superscript.
  Quantity.Arithmetic (Arithmetic.Exponentiation (Exponentiation.MkExponentiation (Quantity.Literal b) (Quantity.InSlot s)))
    | b >= 0,
      s == xSlot ->
        [Text.pack (show b) <> Text.pack "\x02E3"]
  _ -> []

-- | A count of cards: "a card", "two cards", "X cards", "2ˣ cards".
cards :: Quantity.Quantity -> [Text.Text]
cards q = case q of
  Quantity.Literal 1 -> [Text.pack "a card"]
  Quantity.Literal n | n > 1 -> [Prose.cardinal n <> Text.pack " cards"]
  Quantity.InSlot s | s == xSlot -> [Text.pack "X cards"]
  Quantity.Arithmetic (Arithmetic.Exponentiation _) -> fmap (<> Text.pack " cards") (amount q)
  _ -> []

-- | A number as an instruction states it, with the target slots its words
-- name.
data Amount = MkAmount
  { reading :: Reading,
    names :: [SlotName.SlotName]
  }
  deriving (Eq, Show)

-- | How an amount reads.
data Reading
  = -- | A number in its place: "3 damage", "X cards".
    Stated Quantity.Quantity
  | -- | So many for each object counted, which reads in the singular: (2,
    -- "creature you control") in "gain 2 life for each creature you control".
    ForEach Integer Text.Text
  | -- | What the number equals: "the number of Mountains you control", "its
    -- power".
    EqualTo Text.Text
  deriving (Eq, Show)

-- | The ways a quantity reads. A count (CR 608.2h) of objects reads "for
-- each" of them or "equal to the number of" them, and which of those an
-- instruction offers, and first, is the instruction's. A characteristic
-- reads as an object's (CR 208.1): the source's, or a target's, which a mode
-- names once (CR 601.2c), so "its power" when the target is named already
-- (Swords to Plowshares) and "the power of target creature you control" when
-- it is not (Soul's Majesty).
amounts :: Context -> Quantity.Quantity -> [Amount]
amounts context q = case q of
  Quantity.Count c -> do
    (one, many, ms) <- counting context c
    -- Free: kinds disjoined read "and/or", of cards (Aatchik, Emerald Radian's
    -- "for each artifact and/or creature card in your graveyard") or of
    -- permanents (Honored Dreyleader's "for each other Squirrel and/or Food you
    -- control").
    let inclusive = do
          let replaced = Text.Extra.replace (' ' :| "or ") (Text.pack " and/or ") one
          Monad.guard (replaced /= one)
          [replaced]
        -- Free: a plural instant-or-sorcery count reads "and" (Enigma Drake's
        -- power, Cosmic Epiphany's draw), and so may a singular one of
        -- any two kinds of card (Tribute to Urborg's "for each instant and
        -- sorcery card").
        jointly = do
          let replaced = Text.Extra.replace ('i' :| "nstant or sorcery cards") (Text.pack "instant and sorcery cards") many
          Monad.guard (replaced /= many)
          [replaced]
        -- Free: plural creature types joined read "and/or" as the singular
        -- does (Silvergill Douser's "the number of Merfolk and/or Faeries you
        -- control").
        inclusivePlural = do
          let replaced = Text.Extra.replace (' ' :| "and ") (Text.pack " and/or ") many
          Monad.guard (replaced /= many)
          [replaced]
        each' = do
          let (before, after) = Text.Extra.breakOn (Text.pack " or ") one
              rest = Text.drop 4 after
          Monad.guard (fmap (Text.isPrefixOf (Text.pack "card")) (take 1 (drop 1 (Text.words rest))) == [True])
          [before <> Text.pack " and " <> rest]
        -- Free: a singular list of kinds reads "and" with its serial comma
        -- (Toil to Renown's "for each tapped artifact, creature, and land").
        serial = do
          let replaced = Text.Extra.replace (',' :| " or ") (Text.pack ", and ") one
          Monad.guard (replaced /= one)
          [replaced]
        -- Free: "other" may close the head instead, "for each attacking creature
        -- other than ~" (Marton Stromgald).
        otherThan = case Count.filter c of
          Filter.Type.And fs | Foldable.elem (Filter.Type.Not Filter.Type.IsSource) fs -> do
            (one', _, ms') <- counting context c {Count.filter = Filter.Type.And (filter (/= Filter.Type.Not Filter.Type.IsSource) fs)}
            [MkAmount (ForEach 1 (one' <> otherThanSelf)) ms']
          _ -> []
    fmap (\o -> MkAmount (ForEach 1 o) ms) (one : inclusive <> each' <> serial) <> otherThan <> fmap (\m -> MkAmount (EqualTo (Text.pack "the number of " <> m)) ms) (many : jointly <> inclusivePlural)
  Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal f) (Quantity.Count c)))
    | f > 1 -> do
        (one, _, ms) <- counting context c
        -- Free: kinds disjoined read "and/or" as a bare count's do
        -- (Honorable Scout's "2 life for each black and/or red creature").
        let replaced = Text.Extra.replace (' ' :| "or ") (Text.pack " and/or ") one
        fmap (\o -> MkAmount (ForEach f o) ms) (ListUtils.nubOrd [one, replaced])
  -- CR 509.1g: the creatures blocking the source, "for each creature blocking
  -- it" (Gang of Elk), or blocking the creature a slot names (Beastmaster's
  -- Magemark).
  Quantity.BlockersBeyond 0 -> [MkAmount (ForEach 1 (Text.pack "creature blocking " <> self context)) []]
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot s (Quantity.BlockersBeyond 0)) -> do
    blocked <- object context All (ObjectRef.InSlot s)
    Monad.guard (Foldable.null (mentions blocked) && number blocked == Filter.Singular)
    -- Free: "it" once the sentence has named the creature (Spined Sliver's
    -- "that Sliver gets +1/+1 ... for each creature blocking it").
    named <- ListUtils.nubOrd [wording blocked, Text.pack "it"]
    [MkAmount (ForEach 1 (Text.pack "creature blocking " <> named)) []]
  Quantity.Measure m -> do
    word <- measure m
    -- Free: a sentence after "it" may return to the name (Krenko, Tin Street
    -- Kingpin's "put a +1/+1 counter on it, then create ... equal to Krenko's
    -- power").
    whose <-
      self context : (Monad.guard (self context == Text.pack "it") *> [ownName context])
    [MkAmount (EqualTo (possessive whose <> Text.pack " " <> word)) []]
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot s (Quantity.Measure m)) -> do
    word <- measure m
    whose <- target context s
    Monad.guard (number whose == Filter.Singular)
    -- Free for a card in a graveyard: "that card's toughness" (Rotfeaster
    -- Maggot) or "the exiled card's toughness" (Morbid Bloom); for a creature: "that creature's mana value" (Niambi, Esteemed
    -- Speaker), and "the power of the card returned this way" for one a
    -- clause returned from it (Morgue Burst).
    let carded = case fmap TargetSlot.pool (Map.lookup s (slots context)) of
          Just (Pool.CardsInGraveyard _) -> [MkAmount (EqualTo (Text.pack "that card's " <> word)) [], MkAmount (EqualTo (Text.pack "the exiled card's " <> word)) [], MkAmount (EqualTo (Text.pack "the " <> word <> Text.pack " of the card returned this way")) []]
          -- Free: an unqualified target takes the possessive (Soul's Grace's
          -- "target creature's power").
          Just Pool.Creatures -> MkAmount (EqualTo (Text.pack "that creature's " <> word)) [] : (Monad.guard (wording whose == Text.pack "target creature") *> [MkAmount (EqualTo (Text.pack "target creature's " <> word)) (mentions whose)])
          -- Free: a countered spell's value (Draining Whelk's "where X is that
          -- spell's mana value").
          Just Pool.Spells -> [MkAmount (EqualTo (Text.pack "that spell's " <> word)) []]
          -- Free: a destroyed permanent's value (Orim's Thunder's "that
          -- permanent's mana value").
          -- Free: a filtered target's noun (Artifact Mutation's "that
          -- artifact's mana value").
          -- Free: a permanent a clause exiled (Ruinous Intrusion's "the mana
          -- value of the permanent exiled this way").
          Just Pool.Permanents -> MkAmount (EqualTo (Text.pack "the " <> word <> Text.pack " of the permanent exiled this way")) [] : MkAmount (EqualTo (Text.pack "that permanent's " <> word)) [] : foldMap (\noun -> [MkAmount (EqualTo (Text.pack "that " <> noun <> Text.pack "'s " <> word)) []]) (Text.stripPrefix (Text.pack "target ") (wording whose))
          _ -> []
    [MkAmount (EqualTo (Text.pack "its " <> word)) [], MkAmount (EqualTo (Text.pack "the " <> word <> Text.pack " of " <> wording whose)) (mentions whose)] <> carded
  _ -> Monad.guard (not (Foldable.null (amount q))) *> [MkAmount (Stated q) []]

-- | A characteristic's name (CR 208.1, CR 202.3).
measure :: Measure.Measure -> [Text.Text]
measure m = case m of
  Measure.Power -> [Text.pack "power"]
  Measure.Toughness -> [Text.pack "toughness"]
  Measure.TotalPowerAndToughness -> []
  Measure.TotalToughnessAndManaValue -> []
  Measure.BasePower -> [Text.pack "base power"]
  Measure.BaseToughness -> [Text.pack "base toughness"]
  Measure.PrintedPower -> [Text.pack "printed power"]
  Measure.PrintedToughness -> [Text.pack "printed toughness"]
  Measure.ManaValue -> [Text.pack "mana value"]
  Measure.ColorCount -> []
  Measure.NameCount -> []
  Measure.CreatureTypeCount -> []
  Measure.CardTypeCount -> []
  Measure.Loyalty -> [Text.pack "loyalty"]
  Measure.MarkedDamage -> []
  Measure.UnlockedDoors -> []
  Measure.LockedDoors -> []
  Measure.AlphabeticalPlace -> []
  Measure.ModesChosen -> []
  Measure.TargetCount -> []
  Measure.ActivatedAbilityCount -> []
  Measure.TotalKeywordValue KeywordFamily.Toxic -> [Text.pack "total toxic value"]
  Measure.TotalKeywordValue _ -> []
  Measure.CastOrdinal -> []
  Measure.NameWords -> []
  Measure.ReleaseCount -> []
  Measure.CollectorNumber -> [Text.pack "collector number"]
  Measure.ReleaseYear -> []
  Measure.CapitalLetterCount -> []
  Measure.NamedAbilityCount -> []

-- | What a name or pronoun owns: "its", "Spark's".
possessive :: Text.Text -> Text.Text
possessive word
  | word == Text.pack "it" = Text.pack "its"
  | otherwise = word <> Text.pack "'s"

-- | The objects a count counts (CR 608.2h), in both numbers, and the target
-- slots the words name: ("Mountain you control", "Mountains you control"),
-- ("card in your hand", "cards in your hand"). Permanents nothing else places
-- are "on the battlefield" (Fruition), save attacking or blocking ones, which
-- CR 506.4 already places there (Goblin Piledriver). Only a count of members of
-- a zone is spelled out here.
counting :: Context -> Count.Count Quantity.Quantity -> [(Text.Text, Text.Text, [SlotName.SlotName])]
counting context c =
  let conjuncts = case Count.filter c of
        Filter.Type.And fs -> fs
        f -> [f]
      controls f = case f of
        Filter.Type.HeldByBound Holder.Controller _ -> True
        Filter.Type.HeldByRecipient Holder.Controller -> True
        Filter.Type.ControllerRelatesToBound PlayerRelation.You Hop.Itself _ -> True
        _ -> False
      (controllers, rest) = (filter controls conjuncts, filter (not . controls) conjuncts)
      -- Free for kinds of permanent one object may be several of: "permanents
      -- you control that are creatures and/or Vehicles" (Collision Course).
      kinds zone whose = case (zone, whose, controllers, rest) of
        (Zone.Battlefield, PlayerRef.Relative PlayerRelation.AnyPlayer, [], Filter.Type.Or fs : others@(_ : _)) -> do
          ps <- traverse (\g -> Filter.phrase g (keyword context)) fs
          Monad.guard (Foldable.all (\k -> Foldable.null (Filter.adjectives k) && Foldable.null (Filter.qualifiers k)) ps)
          ones <- traverse (Filter.describe Filter.Singular permanent) ps
          manys <- traverse (Filter.describe Filter.Plural permanent) ps
          q <- Filter.phrase (Filter.Type.And others) (keyword context)
          Monad.guard (Foldable.null (Filter.nouns q))
          let that = Filter.MkQualifier (Text.pack "that's " <> Prose.article (Prose.listing "or" ones) <> Text.pack " " <> Prose.listing "or" ones) (Text.pack "that are " <> Prose.listing "and/or" manys)
              placed = Filter.merge (Filter.merge (Filter.MkPhrase [] [permanent] []) q) (Filter.MkPhrase [] [] [that])
          one <- Filter.describe Filter.Singular permanent placed
          many <- Filter.describe Filter.Plural permanent placed
          [(one, many, [])]
        _ -> []
      -- A player a slot names is named there (Theft of Dreams) or, named
      -- already, "that player"; the mode keeps the one naming it once.
      controllerOf f = case f of
        -- Oracle also says "they control" for the player a combat-damage trigger names (Emissary of Despair).
        Filter.Type.HeldByBound Holder.Controller s -> [(Text.pack "that player controls", []), (Text.pack "they control", [])] <> fmap (\r -> (wording r <> Text.pack " controls", mentions r)) (target context s)
        Filter.Type.HeldByRecipient Holder.Controller -> [(Text.pack "they control", [])]
        -- "that creature's controller controls" (Weight of Spires).
        Filter.Type.ControllerRelatesToBound PlayerRelation.You Hop.Itself s -> fmap (\(r, _) -> (wording r <> Text.pack " controls", mentions r)) (player context (PlayerRef.HolderOfBound Holder.Controller Hop.Itself s))
        _ -> []
   in case (Count.aggregation c, Count.scope c) of
        (Aggregation.Members, Scope.InZone (InZone.MkInZone zone whose)) -> (<> kinds zone whose) $ do
          p <- Filter.counted <$> Filter.phrase (Filter.Type.And rest) (keyword context)
          (placed, fallback, ms) <- case (zone, whose, controllers) of
            (Zone.Battlefield, PlayerRef.Relative PlayerRelation.AnyPlayer, []) ->
              let nowhere = Foldable.null (Filter.qualifiers p) && not (Foldable.any (\x -> Foldable.elem x [Filter.Type.IsAttacking Nothing, Filter.Type.IsBlocking Nothing]) rest)
               in [ ( Filter.merge
                        p
                        ( Filter.MkPhrase
                            []
                            []
                            (Monad.guard nowhere *> [Filter.MkQualifier (Text.pack "on the battlefield") (Text.pack "on the battlefield")])
                        ),
                      permanent,
                      []
                    )
                  ]
                    -- Oracle also places it before a keyword qualifier (Radiant, Archangel's "creature on the battlefield with flying").
                    <> ( Monad.guard (not nowhere && Foldable.all (Text.isPrefixOf (Text.pack "with ") . Filter.one) (Filter.qualifiers p) && not (Foldable.any (\x -> Foldable.elem x [Filter.Type.IsAttacking Nothing, Filter.Type.IsBlocking Nothing]) rest))
                           *> [(Filter.merge (Filter.MkPhrase [] [] [Filter.MkQualifier (Text.pack "on the battlefield") (Text.pack "on the battlefield")]) p, permanent, [])]
                       )
            (Zone.Battlefield, PlayerRef.Relative PlayerRelation.AnyPlayer, [controller]) -> do
              (controls', ms) <- controllerOf controller
              [(Filter.merge p (Filter.MkPhrase [] [] [Filter.MkQualifier controls' controls']), permanent, ms)]
            (_, _, []) -> do
              place <- zoneOf zone whose
              [(Filter.merge p (Filter.MkPhrase [] [card] [Filter.MkQualifier place place]), card, [])]
            _ -> []
          one <- Filter.describe Filter.Singular fallback placed
          many <- Filter.describe Filter.Plural fallback placed
          [(one, many, ms)]
        -- Power Surge's "lands they controlled at the beginning of this turn".
        (Aggregation.Members, Scope.AsTurnBegan (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) -> do
          p <- Filter.phrase (Filter.Type.And rest) (keyword context)
          (controls', ms) <- controllers >>= \f -> (Text.pack "they control", []) : controllerOf f
          let began = Text.dropWhileEnd (== 's') controls' <> Text.pack "led at the beginning of this turn"
              placed = Filter.merge p (Filter.MkPhrase [] [] [Filter.MkQualifier began began])
          one <- Filter.describe Filter.Singular permanent placed
          many <- Filter.describe Filter.Plural permanent placed
          [(one, many, ms)]
        (Aggregation.Members, Scope.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent))
          | Count.filter c == Filter.Type.And [] -> [(Text.pack "opponent you have", Text.pack "opponents you have", [])]
        (Aggregation.Members, Scope.OverPlayers PlayerRef.LostTheGame)
          | Count.filter c == Filter.Type.And [] -> [(Text.pack "player who has lost the game", Text.pack "players who have lost the game", [])]
        _ -> []

-- | A zone of a player's that cards are counted in: "in your hand", "in their
-- graveyard" for the player an instruction is applied to (Nature's
-- Resurgence), "in that player's hand" for one a slot names.
zoneOf :: Zone.Zone -> PlayerRef.PlayerRef -> [Text.Text]
zoneOf zone whose = do
  name <- case zone of
    Zone.Hand -> [Text.pack "hand"]
    Zone.Graveyard -> [Text.pack "graveyard"]
    _ -> []
  case whose of
    PlayerRef.Relative PlayerRelation.You -> [Text.pack "in your " <> name]
    PlayerRef.Candidate -> [Text.pack "in their " <> name]
    -- Free: "that player's" (Sudden Impact) or "their" after naming them
    -- (Guiltfeeder).
    PlayerRef.InSlot _ -> [Text.pack "in that player's " <> name, Text.pack "in their " <> name]
    _ -> []

-- | The objects or players a reference names, with the given determiner for a
-- description of many: damage is dealt to "each of two target creatures"
-- (Jagged Lightning), and two target lands are destroyed.
object :: Context -> Determiner -> ObjectRef.ObjectRef -> [Reference]
object context determiner ref = case ref of
  _
    | Foldable.elem ref (earlier context) -> case ref of
        ObjectRef.InSlot s
          | s == selfSlot -> [MkReference (Text.pack "it") [] Filter.Singular []]
          -- The slot's "other than ~" wording is not a second announcement.
          | Just slot <- Map.lookup s (slots context),
            fmap number (filter (not . Text.isSuffixOf otherThanSelf . wording) (target context s)) == [Filter.Singular] -> case (TargetSlot.pool slot, pooled slot) of
              (Pool.Players, _) -> [MkReference (Text.pack "that player") [] Filter.Singular [s]]
              -- Any target (CR 115.4) named again: "that permanent or player"
              -- (Lightning Surge).
              (Pool.AnyTarget, _) | Maybe.isNothing (TargetSlot.filter slot) -> [MkReference (Text.pack "that permanent or player") [] Filter.Singular [s]]
              -- Free: "it" (Cryogenic Stasis), "that creature" (Burning
              -- Cloak) or "the creature" (Dark Temper).
              (_, nouns@(_ : _)) -> MkReference (Text.pack "it") [] Filter.Singular [s] : fmap (\noun -> MkReference (Text.pack "that " <> noun) [] Filter.Singular [s]) nouns <> fmap (\noun -> MkReference (Text.pack "the " <> noun) [] Filter.Singular [s]) nouns
              -- Any other target that may be a player or an object named
              -- again is not spelled out here.
              _ -> []
        -- The host named again: "it", or "that creature" after "enchanted
        -- creature" (Parallax Dementia).
        ObjectRef.EachMatching Filter.Type.IsHostOfSource -> do
          h <- host context
          MkReference (Text.pack "it") [] Filter.Singular [] : fmap (\noun -> MkReference (Text.pack "that " <> noun) [] Filter.Singular []) (Maybe.maybeToList (Text.stripPrefix (Text.pack "enchanted ") h))
        -- A plural slot named again: "those creatures" (Colossal Heroics), or
        -- free, "them" (Leo's Guidance).
        ObjectRef.InSlot s
          | determiner == All,
            Just slot <- Map.lookup s (slots context),
            fmap number (target context s) == [Filter.Plural],
            nouns@(_ : _) <- pooled slot ->
              fmap (\noun -> MkReference (Text.pack "those " <> Filter.pluralOf noun) [] Filter.Plural [s]) nouns <> [MkReference (Text.pack "them") [] Filter.Plural [s]]
        -- Objects a continuous effect changes again: "They get an
        -- additional +0/+2" (Rhystic Shield), or, free, "those creatures"
        -- of the card type the filter names (Kytheon's Tactics). Several
        -- objects named again anywhere else are not spelled out here.
        _
          | determiner == Affected,
            [MkReference _ _ Filter.Plural _] <- object context {earlier = []} determiner ref ->
              let conjuncts f = case f of
                    Filter.Type.And fs -> fs
                    _ -> [f]
               in MkReference (Text.pack "they") [] Filter.Plural [] : do
                    ObjectRef.EachMatching f <- [ref]
                    t <- Maybe.mapMaybe Filter.cardTypeOf (conjuncts f)
                    pure (MkReference (Text.pack "those " <> Filter.cardType Filter.Plural t) [] Filter.Plural [])
        _ -> []
  ObjectRef.InSlot s
    | s == selfSlot -> [MkReference (self context) [] Filter.Singular []]
    | s == youSlot -> [MkReference (Text.pack "you") [] Filter.Singular []]
    | Just word <- Map.lookup s (bound context) -> [MkReference word [] (if Text.isPrefixOf (Text.pack "those ") word then Filter.Plural else Filter.Singular) []]
    | otherwise -> do
        named <- target context s
        case (determiner, number named) of
          (Each, Filter.Plural) -> [named {wording = Text.pack "each of " <> wording named}]
          _ -> [named]
  ObjectRef.EachMatching Filter.Type.IsHostOfSource -> fmap (\h -> MkReference h [] Filter.Singular []) (host context)
  ObjectRef.EachMatching f -> case determiner of
    -- Free for a disjunction: one description (Magmaquake's "each creature
    -- without flying or planeswalker", or Iron Spider, Stark Upgrade's "each
    -- artifact creature and/or Vehicle") or one per disjunct ("each creature
    -- without flying and each planeswalker"), or nouns joined with "and" and
    -- qualified in the plural (Fulminous Forte's "each creature and
    -- planeswalker your opponents control").
    Each ->
      let whole = do
            p <- ListUtils.nubOrd (Filter.phrase f (keyword context) <> Filter.phraseJoining Filter.Inclusive f (keyword context))
            -- Aku Djinn's "each creature each opponent controls", beside "each creature an opponent controls" (Tolarian Contempt).
            let eachOpponent q = if q == Filter.opponentControls then Filter.MkQualifier (Text.pack "each opponent controls") (Text.pack "each opponent controls") else q
            let eachOpponentToo :: [Filter.Phrase]
                eachOpponentToo = do
                  Monad.guard (Foldable.elem Filter.opponentControls (Filter.qualifiers p))
                  pure p {Filter.qualifiers = fmap eachOpponent (Filter.qualifiers p)}
            p' <- p : eachOpponentToo
            text <- Filter.describe Filter.Singular permanent p'
            [MkReference (Text.pack "each " <> text) [] Filter.Plural []]
          apart = case f of
            Filter.Type.Or fs@(_ : _ : _) -> do
              texts <- traverse (\g -> Filter.phrase g (keyword context) >>= Filter.describe Filter.Singular permanent) fs
              [MkReference (Prose.listing "and" (fmap (Text.pack "each " <>) texts)) [] Filter.Plural []]
            _ -> []
          conjoined = do
            p <- Filter.phraseJoining Filter.Conjoined f (keyword context)
            text <- Filter.describe Filter.Singular permanent p {Filter.qualifiers = []}
            after <- traverse (Filter.agreeing Filter.Plural) (Filter.qualifiers p)
            let wording' = Text.unwords (Text.pack "each " <> text : after)
            ( do
                Monad.guard (Foldable.notElem wording' (fmap wording whole))
                [MkReference wording' [] Filter.Plural []]
              )
          -- "each creature you control other than this creature" (Dawnstrike
          -- Vanguard) for "each other creature you control".
          otherThan = case f of
            Filter.Type.And fs | Foldable.elem (Filter.Type.Not Filter.Type.IsSource) fs -> do
              p <- Filter.phrase (Filter.Type.And (filter (/= Filter.Type.Not Filter.Type.IsSource) fs)) (keyword context)
              text <- Filter.describe Filter.Singular permanent p
              [MkReference (Text.pack "each " <> text <> Text.pack " other than ~") [] Filter.Plural []]
            _ -> []
          -- "each other creature you control that's a Fungus or Saproling"
          -- (Sporecrown Thallid) for the creature types joined by "or".
          thatsA = case f of
            Filter.Type.And fs
              | (kinds@(Filter.Type.Or ds@(_ : _ : _)) : _) <-
                  ( do
                      g@(Filter.Type.Or _) <- fs
                      pure g
                  ) -> do
                  ps <- traverse (\g -> Filter.phrase g (keyword context)) ds
                  Monad.guard (Foldable.all (\k -> Foldable.null (Filter.adjectives k) && Foldable.null (Filter.qualifiers k)) ps)
                  ones <- traverse (Filter.describe Filter.Singular permanent) ps
                  q <- Filter.phrase (Filter.Type.And (filter (/= kinds) fs)) (keyword context)
                  Monad.guard (not (Foldable.null (Filter.nouns q)))
                  -- One article for the whole list (Sporecrown Thallid) or one
                  -- per member (Spirit of the Hunt's "a Wolf or a Werewolf").
                  let listed = [Prose.article (Prose.listing "or" ones) <> Text.pack " " <> Prose.listing "or" ones, Prose.listing "or" (fmap (\one -> Prose.article one <> Text.pack " " <> one) ones)]
                  thats <- listed
                  let that = Filter.MkQualifier (Text.pack "that's " <> thats) (Text.pack "that are " <> Prose.listing "or" ones)
                  text <- Filter.describe Filter.Singular permanent (Filter.merge q (Filter.MkPhrase [] [] [that]))
                  [MkReference (Text.pack "each " <> text) [] Filter.Plural []]
            _ -> []
       in whole <> apart <> conjoined <> otherThan <> thatsA
    All -> do
      p <- Filter.phrase f (keyword context)
      text <- Filter.describe Filter.Plural permanent p
      let -- "all permanents other than this artifact" (Worldslayer) for "all
          -- other permanents"; "all creatures except for Mageta" (Mageta the
          -- Lion) is the same filter.
          otherThan = case f of
            Filter.Type.And fs | Foldable.elem (Filter.Type.Not Filter.Type.IsSource) fs -> do
              q <- Filter.phrase (Filter.Type.And (filter (/= Filter.Type.Not Filter.Type.IsSource) fs)) (keyword context)
              rest <- Filter.describe Filter.Plural permanent q
              [MkReference (Text.pack "all " <> rest <> Text.pack " other than ~") [] Filter.Plural [], MkReference (Text.pack "all " <> rest <> Text.pack " except for ~") [] Filter.Plural []]
            Filter.Type.Not Filter.Type.IsSource -> [MkReference (Text.pack "all permanents other than ~") [] Filter.Plural []]
            _ -> []
          -- Free: "all Forests and all green creatures" (Patron of the Orochi).
          apiece = case f of
            Filter.Type.Or [g, h] -> do
              qs <- traverse (\d -> Filter.phrase d (keyword context)) [g, h]
              kinds <- traverse (Filter.describe Filter.Plural permanent) qs
              [MkReference (Prose.listing "and" (fmap (Text.pack "all " <>) kinds)) [] Filter.Plural []]
            _ -> []
      [MkReference (Text.pack "all " <> text) [] Filter.Plural []] <> otherThan <> apiece
    Affected -> do
      p <- Filter.phrase f (keyword context)
      text <- Filter.describe Filter.Plural permanent p
      -- Free: "all other ... you control" (Tori D'Avenant, Fury Rider).
      let bare = Foldable.null (Filter.adjectives p) && Foldable.null (Filter.qualifiers p)
          other = Foldable.any ((== Text.pack "other") . Filter.many) (Filter.adjectives p)
          adjectival = not bare && (Foldable.null (Filter.qualifiers p) || other)
      ( do
          w <-
            if bare
              then [Text.pack "all " <> text, text]
              else
                [text] <> (Monad.guard adjectival *> [Text.pack "all " <> text])
          pure (MkReference w [] Filter.Plural [])
        )
  ObjectRef.EachCardInGraveyard e
    | determiner == All,
      EachCardInGraveyard.filter e == Filter.Type.And [],
      EachCardInGraveyard.graveyards e == ZoneScope.Scoped (PlayerScope.Related PlayerRelation.Opponent) ->
        [MkReference (Text.pack "each opponent's graveyard") [] Filter.Singular []]
    | determiner == All -> do
        p <- Filter.phrase (EachCardInGraveyard.filter e) (keyword context)
        from <- graveyard (EachCardInGraveyard.graveyards e) Nothing
        text <- Filter.describe Filter.Plural permanent (Filter.merge p (Filter.MkPhrase [] [card] [from]))
        -- Free: kinds disjoined read "and" (Brilliant Restoration's "all
        -- artifact and enchantment cards").
        let jointly = do
              let replaced = Text.Extra.replace (' ' :| "or ") (Text.pack " and ") text
              Monad.guard (replaced /= text)
              [replaced]
        -- Free: "from all graveyards" for "from graveyards" (Saprazzan Bailiff).
        let everywhere t = do
              let replaced = Text.Extra.replace (' ' :| "from graveyards") (Text.pack " from all graveyards") t
              Monad.guard (replaced /= t)
              [replaced]
            wordings = text : jointly
        fmap (\t -> MkReference (Text.pack "all " <> t) [] Filter.Plural []) (wordings <> Foldable.concatMap everywhere wordings)
  ObjectRef.ChosenPermanents c
    | ChosenPermanents.chooser c == PlayerRef.Relative PlayerRelation.You && ChosenPermanents.zone c == Zone.Battlefield && Set.null (ChosenPermanents.ownZones c) && Maybe.isNothing (ChosenPermanents.total c) && ChosenPermanents.selection c == CardSelection.ByChoice && Set.null (ChosenPermanents.differentIn c) -> do
        p <- Filter.phrase (ChosenPermanents.filter c) (keyword context)
        one <- Filter.describe Filter.Singular permanent p
        many <- Filter.describe Filter.Plural permanent p
        case ChosenPermanents.count c of
          -- "another permanent", as Parun.Oracle.Cost.some reads "other" (Invasive Species).
          -- Free: "a creature you control other than ~" (Wormfang Drake).
          HowMany.Exactly (Quantity.Literal 1) ->
            let articled t = Prose.article t <> Text.pack " " <> t
                worded = maybe [articled one] (\t -> [Text.pack "another " <> t, articled t <> otherThanSelf]) (Text.stripPrefix (Text.pack "other ") one)
             in fmap (\t -> MkReference t [] Filter.Singular []) worded
          HowMany.Exactly (Quantity.Literal n) | n > 1 -> [MkReference (Prose.cardinal n <> Text.pack " " <> many) [] Filter.Plural []]
          HowMany.UpTo (Just (Quantity.Literal 1)) -> [MkReference (Text.pack "up to one " <> one) [] Filter.Singular []]
          HowMany.UpTo (Just (Quantity.Literal n)) | n > 1 -> [MkReference (Text.pack "up to " <> Prose.cardinal n <> Text.pack " " <> many) [] Filter.Plural []]
          _ -> []
  -- Objects one wording names alike read as it: "that creature" for the
  -- creature the source blocks or is blocked by (Inferno Elemental).
  ObjectRef.AllOf refs -> do
    r NonEmpty.:| rs <- traverse (object context determiner) refs
    Monad.guard (Foldable.all (== r) rs && Foldable.null (mentions r) && number r == Filter.Singular)
    [r]
  ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.You) Nothing Nothing) -> [MkReference (Text.pack "you") [] Filter.Singular []]
  ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing) -> [MkReference (Text.pack "each player") [] Filter.Plural []]
  ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing Nothing) -> [MkReference (Text.pack "each opponent") [] Filter.Plural []]
  _ -> []

-- | A player as the subject of a sentence, and whether the verb takes the
-- second person ("you gain") or the third ("target player gains").
data Person
  = Second
  | Third
  | -- | "They" or "you and that player each", which take the plural verb: "they
    -- lose 2 life".
    ThirdPlural
  deriving (Eq, Show)

-- | The players a reference names, as a subject.
player :: Context -> PlayerRef.PlayerRef -> [(Reference, Person)]
player context ref = case ref of
  PlayerRef.Relative PlayerRelation.You -> [(MkReference (Text.pack "you") [] Filter.Singular [], Second)]
  -- Free: "each opponent" (Basilica Bell-Haunt) or "each of your opponents"
  -- (Everything Pizza).
  PlayerRef.Relative PlayerRelation.Opponent -> fmap (\wording' -> (MkReference (Text.pack wording') [] Filter.Plural [], Third)) ["each opponent", "each of your opponents"]
  PlayerRef.Relative PlayerRelation.AnyPlayer -> [(MkReference (Text.pack "each player") [] Filter.Plural [], Third)]
  PlayerRef.InSlot s
    | s == youSlot -> [(MkReference (Text.pack "you") [] Filter.Singular [], Second)]
    -- Free for a player an event names: "that player" (Kambal, Consul of
    -- Allocation) or "they" (Mai, Scornful Striker).
    | Just word <- Map.lookup s (bound context) ->
        (MkReference word [] Filter.Singular [], Third)
          : ( do
                Monad.guard (word == Text.pack "that player")
                [(MkReference (Text.pack "they") [] Filter.Singular [], ThirdPlural)]
            )
    | otherwise -> fmap (\r -> (r, Third)) (target context s)
  -- CR 701.55a's facing player, one at a time.
  PlayerRef.EachInSlot s | Just word <- Map.lookup s (bound context) -> [(MkReference word [] Filter.Singular [], Third)]
  PlayerRef.HolderOfBound holder Hop.Itself s ->
    let -- "that artifact's controller" (Crumble), once the slot's announcement
        -- has said "target artifact" or "up to one other target creature"
        -- (Solitude).
        thatNoun =
          do
            announced <- target context s
            Just noun <- fmap (\before -> Text.stripPrefix (Text.pack before) (wording announced)) ["target ", "up to one target ", "up to one other target "]
            pure (MkReference (Text.pack "that " <> noun <> Text.pack "'s " <> Text.pack (holderWord holder)) [] Filter.Singular [], Third)
            <> do
              -- Free: a qualified spell is "that spell's controller" once the
              -- announcement has said "target black spell" (Thrull Wizard).
              announced <- target context s
              Just stem <- [Text.stripPrefix (Text.pack "target ") (wording announced)]
              Monad.guard (Text.isSuffixOf (Text.pack " spell") stem && stem /= Text.pack "spell")
              pure (MkReference (Text.pack "that spell's " <> Text.pack (holderWord holder)) [] Filter.Singular [], Third)
        -- Free: "its controller" or "that player" (Massacre Wurm), "its owner"
        -- or "that player" (Recoil).
        thatPlayer = [(MkReference (Text.pack "that player") [] Filter.Singular [], Third)]
        possessor = case Map.lookup s (bound context) of
          Just word | word /= Text.pack "it" -> word <> Text.pack "'s "
          _ -> Text.pack "its "
        holderWord h = case h of
          Holder.Owner -> "owner"
          Holder.Controller -> "controller"
          Holder.Caster -> "caster"
          Holder.CastFromPile -> "player"
          Holder.PlayedBy -> "player"
          Holder.Protector -> "protector"
          Holder.Exiler -> "exiler"
          Holder.StartingDeck -> "player"
          Holder.Putter -> "player"
     in (MkReference (possessor <> Text.pack (holderWord holder)) [] Filter.Singular [], Third) : thatNoun <> thatPlayer
  -- "You and target opponent each" (Commander William Riker), one instruction
  -- to both (CR 121.2c).
  PlayerRef.Together (PlayerRef.Relative PlayerRelation.You :| [other]) -> do
    (r, Third) <- player context other
    Monad.guard (number r == Filter.Singular)
    pure (r {wording = Text.pack "you and " <> wording r <> Text.pack " each", number = Filter.Plural}, ThirdPlural)
  _ -> []

-- | A target slot as its announcement reads: "target creature", "any
-- target", "two target lands", "up to three target creatures", and one
-- randomness fills, "any target chosen at random" (Goblin Test Pilot). A slot
-- whose damage is divided reads through 'among' instead.
target :: Context -> SlotName.SlotName -> [Reference]
target context s = case Map.lookup s (slots context) of
  Just slot
    | Maybe.isNothing (TargetSlot.chooser slot),
      Maybe.isNothing (TargetSlot.perPlayer slot),
      Maybe.isNothing (TargetSlot.amount slot),
      Maybe.isNothing (TargetSlot.total slot),
      Maybe.isNothing (TargetSlot.asCast slot),
      Maybe.isNothing (TargetSlot.divided slot) -> do
        (one, many) <- heads context slot
        (text, n) <- counted (TargetSlot.count slot) one many
        case TargetSlot.selection slot of
          TargetSelection.ByChoice -> [MkReference text [s] n []]
          TargetSelection.OfRandomController -> []
          TargetSelection.WithNumberAtRandom -> []
          TargetSelection.AtRandom
            | n == Filter.Singular -> [MkReference (text <> Text.pack " chosen at random") [s] n []]
            | otherwise -> []
  _ -> []

-- | A slot whose damage is divided (CR 601.2d), as "among" reads it: "one or
-- two targets", "any number of target creatures".
among :: Context -> SlotName.SlotName -> [(Reference, Quantity.Quantity)]
among context s = case Map.lookup s (slots context) of
  Just slot
    | Maybe.isNothing (TargetSlot.chooser slot),
      Maybe.isNothing (TargetSlot.perPlayer slot),
      Maybe.isNothing (TargetSlot.together slot),
      Maybe.isNothing (TargetSlot.amount slot),
      Maybe.isNothing (TargetSlot.total slot),
      Maybe.isNothing (TargetSlot.asCast slot),
      TargetSlot.selection slot == TargetSelection.ByChoice,
      TargetSlot.dividedBound slot == DivisionBound.Exactly,
      Just total <- TargetSlot.divided slot -> do
        (_, many) <- heads context slot
        text <- case TargetSlot.count slot of
          SlotCount.Printed (TargetCount.MkTargetCount 1 (Just most))
            | most > 1 -> [Prose.listing "or" (fmap (Prose.cardinal . toInteger) [1 .. most]) <> Text.pack " " <> many]
          SlotCount.Printed (TargetCount.MkTargetCount 0 Nothing) -> [Text.pack "any number of " <> many]
          _ -> []
        [(MkReference text [s] Filter.Plural [], total)]
  _ -> []

-- | The noun a slot's pool names its objects by, which "that" names one of
-- again: "that creature", "that permanent".
pooled :: TargetSlot.TargetSlot -> [Text.Text]
pooled slot = case TargetSlot.pool slot of
  Pool.Creatures -> [Text.pack "creature"]
  -- Free: "that permanent", or the one card type its filter names (Metallic
  -- Mastery's "that artifact").
  Pool.Permanents -> Text.pack "permanent" : fmap (Filter.cardType Filter.Singular) (Maybe.mapMaybe Filter.cardTypeOf (Maybe.maybeToList (TargetSlot.filter slot)))
  Pool.Spells -> [Text.pack "spell"]
  Pool.CardsInGraveyard _ -> [Text.pack "card"]
  _ -> []

-- | A slot's head in both numbers, "target" included: ("target creature",
-- "target creatures"), ("another target creature", "other target
-- creatures"), or ("any target", "targets") for CR 115.4's phrase.
heads :: Context -> TargetSlot.TargetSlot -> [(Text.Text, Text.Text)]
heads context slot =
  let -- "other" stands before "target", as "another" in the singular, and
      -- "third" with its article (Raven's Run).
      targeted other text
        | Just rest <- Text.stripPrefix (Text.pack "other ") text = other <> rest
        | Just rest <- Text.stripPrefix (Text.pack "third ") text = Text.pack "a third target " <> rest
        | otherwise = Text.pack "target " <> text
      -- Free: "other" may close the head instead, "target nonland permanent
      -- other than this creature" (Council of Echoes).
      otherThan one many = do
        one' <- Maybe.maybeToList (Text.stripPrefix (Text.pack "other ") one)
        many' <- Maybe.maybeToList (Text.stripPrefix (Text.pack "other ") many)
        [(Text.pack "target " <> one' <> otherThanSelf, Text.pack "target " <> many' <> otherThanSelf)]
   in case (TargetSlot.pool slot, TargetSlot.filter slot) of
        (Pool.AnyTarget, Nothing) -> [(Text.pack "any target", Text.pack "targets")]
        (Pool.PlayersAndPlaneswalkers, Nothing) -> [(Text.pack "target player or planeswalker", Text.pack "target players and/or planeswalkers")]
        (Pool.PermanentsAnd PermanentPartner.Players, Nothing) -> [(Text.pack "target permanent or player", Text.pack "target permanents and/or players")]
        _ -> do
          (one, many) <- described context slot
          (targeted (Text.pack "another target ") one, targeted (Text.pack "other target ") many) : otherThan one many

-- | What closes a head 'heads' reads "other" at the end of.
otherThanSelf :: Text.Text
otherThanSelf = Text.pack " other than ~"

-- | What a slot's objects are, in both numbers and without "target":
-- ("creature", "creatures"), as an Aura's enchant ability names them too
-- ("Enchant creature", CR 702.5a). Only cards in a graveyard are described
-- as all in one zone ("from a single graveyard").
described :: Context -> TargetSlot.TargetSlot -> [(Text.Text, Text.Text)]
described context slot =
  let both fallback p = do
        one <- Filter.describe Filter.Singular fallback p
        many <- Filter.describe Filter.Plural fallback p
        [(one, many)]
      filtered = case TargetSlot.filter slot of
        Nothing -> [Filter.empty]
        Just f -> Filter.phrase f (keyword context)
      noun s = Filter.MkNoun (Text.pack s) (Just (Text.pack (s <> "s")))
      -- Free: each kind of a disjunction a card of its own, "target Dragon
      -- creature card or Ugin planeswalker card from your graveyard"
      -- (Haven of the Spirit Dragon).
      perKind scope = case TargetSlot.filter slot of
        Just (Filter.Type.Or gs@(_ : _ : _)) -> do
          ps <- traverse (\g -> Filter.phrase g (keyword context)) gs
          from <- graveyard scope (TargetSlot.together slot)
          apart <- differing (TargetSlot.together slot)
          ones <- traverse (Filter.describe Filter.Singular card . (\p -> Filter.merge p (Filter.MkPhrase [] [card] []))) ps
          manys <- traverse (Filter.describe Filter.Plural card . (\p -> Filter.merge p (Filter.MkPhrase [] [card] []))) ps
          let closing f = Text.concat (fmap ((Text.pack " " <>) . f) (apart <> [from]))
          [(Prose.listing "or" ones <> closing Filter.one, Prose.listing "and/or" manys <> closing Filter.many)]
        _ -> []
   in case (TargetSlot.pool slot, TargetSlot.filter slot) of
        (Pool.CardsInGraveyard scope, _) -> do
          p <- filtered
          from <- graveyard scope (TargetSlot.together slot)
          apart <- differing (TargetSlot.together slot)
          both card (Filter.merge p (Filter.MkPhrase [] [card] (apart <> [from])))
            <> perKind scope
        (Pool.Creatures, _)
          | Just together <- TargetSlot.together slot,
            together /= Together.InOneZone -> do
              p <- filtered
              apart <- differing (TargetSlot.together slot)
              creature (Filter.merge p (Filter.MkPhrase [] [] apart)) >>= both (noun "creature")
        _ | Maybe.isJust (TargetSlot.together slot) -> []
        (Pool.AnyTarget, Just _) -> filtered >>= both (Filter.MkNoun Text.empty Nothing)
        (Pool.Creatures, _) -> filtered >>= creature >>= both (noun "creature")
        (Pool.Players, _) -> filtered >>= both (noun "player")
        (Pool.Permanents, _) -> filtered >>= both (noun "permanent")
        (Pool.Spells, _) -> filtered >>= both (noun "spell") . (\p -> Filter.merge p (Filter.MkPhrase [] [noun "spell"] []))
        _ -> []

-- | A description of creatures, ending in "creature": "target artifact
-- creature". Free when a creature type names them: "target attacking Goblin
-- you control" (Boggart Prankster) or "target Merfolk creature" (Merfolk
-- Sovereign).
creature :: Filter.Phrase -> [Filter.Phrase]
creature p =
  let withCreature = Filter.merge p (Filter.MkPhrase [] [Filter.MkNoun (Text.pack "creature") (Just (Text.pack "creatures"))] [])
   in if Foldable.any ((== Text.pack "creature") . Filter.singular) (Filter.nouns p)
        then [p]
        else
          if not (Foldable.all Filter.kind (Filter.nouns p))
            then [p, withCreature]
            else [withCreature]

-- | A slot's count before its head: one target reads singular, a fixed number
-- or a range plural ("up to three target creatures", "one or two target
-- creatures"), any plural head passing through 'andOr'.
counted :: SlotCount.SlotCount -> Text.Text -> Text.Text -> [(Text.Text, Filter.Number)]
counted c one many = Foldable.concatMap andOr $ case c of
  SlotCount.Printed (TargetCount.MkTargetCount 1 (Just 1)) -> [(one, Filter.Singular)]
  -- "up to one other target creature" (Sunpearl Kirin), as "other" reads
  -- after a number.
  SlotCount.Printed (TargetCount.MkTargetCount 0 (Just 1)) -> [(Text.pack "up to one " <> maybe one (Text.pack "other " <>) (Text.stripPrefix (Text.pack "another ") one), Filter.Singular)]
  SlotCount.Printed (TargetCount.MkTargetCount least (Just most))
    | least == most -> [(Prose.cardinal (toInteger most) <> Text.pack " " <> many, Filter.Plural)]
    | least == 0 -> [(Text.pack "up to " <> Prose.cardinal (toInteger most) <> Text.pack " " <> many, Filter.Plural)]
    | least == 1 -> [(Prose.listing "or" (fmap (Prose.cardinal . toInteger) [1 .. most]) <> Text.pack " " <> many, Filter.Plural)]
  SlotCount.Printed (TargetCount.MkTargetCount 0 Nothing) -> [(Text.pack "any number of " <> many, Filter.Plural)]
  SlotCount.Printed (TargetCount.MkTargetCount 1 Nothing) -> [(Text.pack "one or more " <> many, Filter.Plural)]
  SlotCount.AnnouncedX -> [(Text.pack "X " <> many, Filter.Plural)]
  _ -> []

-- | Free: a plural instant-or-sorcery head reads "and/or" (Scholar of the Ages,
-- Ghitu Lavarunner), as does any plural disjunction of target cards
-- (Archenemy's Charm's "one or two target creature and/or planeswalker cards"),
-- and so may a plural disjunction of target permanents (Lagorin, Soul of
-- Alacria's "up to two target Mounts and/or Vehicles").
andOr :: (Text.Text, Filter.Number) -> [(Text.Text, Filter.Number)]
andOr entry = case entry of
  (words', Filter.Plural)
    | let replaced = Text.Extra.replace ('i' :| "nstant or sorcery cards") (Text.pack "instant and/or sorcery cards") words',
      replaced /= words' ->
        [(words', Filter.Plural), (replaced, Filter.Plural)]
    | (before, after) <- Text.Extra.breakOnEnd (Text.pack "target ") words',
      not (Text.null before),
      let replaced = Text.Extra.replace (' ' :| "or ") (Text.pack " and/or ") after,
      replaced /= after,
      Text.isInfixOf (Text.pack " cards") after ->
        [(words', Filter.Plural), (before <> replaced, Filter.Plural)]
    | (before, after) <- Text.Extra.breakOnEnd (Text.pack "target ") words',
      not (Text.null before),
      let replaced = Text.Extra.replace (' ' :| "and ") (Text.pack " and/or ") after,
      replaced /= after ->
        [(words', Filter.Plural), (before <> replaced, Filter.Plural)]
  other -> [other]

-- | Which graveyards cards are in, as words after their noun: "from your
-- graveyard", "from a graveyard" or "from graveyards", "from a single
-- graveyard" for cards all in one (CR 601.2c, Carrion Beetles), "from an
-- opponent's graveyard". Cards a count reads in a graveyard are described by
-- 'zoneOf'.
graveyard :: ZoneScope.ZoneScope -> Maybe Together.Together -> [Filter.Qualifier]
graveyard scope together = case scope of
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You) -> [Filter.MkQualifier (Text.pack "from your graveyard") (Text.pack "from your graveyard")]
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)
    | Just Together.InOneZone <- together -> [Filter.MkQualifier (Text.pack "from a single graveyard") (Text.pack "from a single graveyard")]
    | otherwise -> [Filter.MkQualifier (Text.pack "from a graveyard") (Text.pack "from graveyards")]
  ZoneScope.Scoped (PlayerScope.Related PlayerRelation.Opponent) -> [Filter.MkQualifier (Text.pack "from an opponent's graveyard") (Text.pack "from an opponent's graveyard")]
  _ -> []

-- | What keeps a slot's targets apart (Filter.apart), or what they have in
-- common: "with equal toughness" (V.A.T.S.), "of the creature type of your
-- choice" (Selective Snare).
differing :: Maybe Together.Together -> [[Filter.Qualifier]]
differing together =
  let chosenType = Text.pack "of the creature type of your choice"
      equalToughness = Text.pack "with equal toughness"
   in case together of
        Just (Together.Differing axis) -> [[Filter.apart axis]]
        Just (Together.Sharing DifferentIn.Toughnesses) -> [[Filter.MkQualifier equalToughness equalToughness]]
        Just (Together.Sharing _) -> []
        Just (Together.OfChosenSubtype SubtypeFamily.CreatureType) -> [[Filter.MkQualifier chosenType chosenType]]
        Just (Together.OfChosenSubtype _) -> []
        _ -> [[]]

-- | The noun a description of cards ends in.
card :: Filter.Noun
card = Filter.MkNoun (Text.pack "card") (Just (Text.pack "cards"))

-- | The noun a description of permanents falls back to.
permanent :: Filter.Noun
permanent = Filter.MkNoun (Text.pack "permanent") (Just (Text.pack "permanents"))
