{-# LANGUAGE Safe #-}

-- | CR 903.3 / 702.124: which cards a deck may designate as its commanders,
-- judged as it is built. Apart from Parun.Engine.Commander because a card's
-- deck rule reads the other card through the projection, which imports that.
module Parun.Engine.Commander.Designation where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.DraftBooster as DraftBooster
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PartnerText as PartnerText
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

-- | CR 903.3 \/ CR 702.124: one card is rule 903.3's; two must fit one limb of
-- rule 702.124 (702.124h, i, j, k, m).
--
-- Read off the FRONT FACE's printed keywords and type line rather than through
-- the projection: a partner ability functions before the game begins (CR
-- 702.124a), so there is no object for a continuous effect to have touched.
--
-- More than two is empty (CR 702.124g). The limbs are separate disjuncts
-- because different partner abilities cannot be combined (CR 702.124f).
--
-- Empty is also what an ILLEGAL pair gets: Parun.Legality's Commander rule
-- family refuses such a deck, but Parun.Engine.Setup has no channel to refuse
-- one.
--
-- CR 903.3's own restriction on the card is asked of the ONE-card case alone:
-- each partner ability has its own requirements (CR 702.124a), so two
-- planeswalkers can be a legal pair.
--
-- A card another's deck rule makes legendary is so in the result, and so in
-- the game: docs/decisions/whether-a-commander-made-legendary-is-copied-legendary.md.
--
-- A multiset because CR 903.13e lets a Commander Draft deck designate two of
-- one card; CR 903.13f(3)'s partner is `deckBuildingPartner`'s.
designations :: GameSettings.GameSettings -> Deck.Deck -> Map.Map Printing.Printing Natural.Type.Natural
designations settings deck =
  let named = Deck.commander deck
   in case occurrences named of
        [] -> named
        [one] | aloneCommander settings one -> named
        [_] -> Map.empty
        [a, b] | deckBuildingPartner settings a && deckBuildingPartner settings b -> paired (besidePartner b a) (besidePartner a b)
        [a, b] | sharesPartnerText a b -> named
        [a, b] | namesEachOther a b -> named
        [a, b] | choosesBackground a && isBackground b -> named
        [a, b] | choosesBackground b && isBackground a -> named
        [a, b] | isDoctorsCompanion a && isTheDoctor b -> named
        [a, b] | isDoctorsCompanion b && isTheDoctor a -> named
        [a, b] | Just beside <- admitsBeside settings a b -> paired a beside
        [a, b] | Just beside <- admitsBeside settings b a -> paired b beside
        _ -> Map.empty

-- | The cards a deck's commanders are as the game begins: those designated, or
-- those it named where CR 903.3 refuses them, which are still of its starting
-- deck (CR 103.2a).
brought :: GameSettings.GameSettings -> Deck.Deck -> Map.Map Printing.Printing Natural.Type.Natural
brought settings deck =
  let designated = designations settings deck
   in if Map.null designated then Deck.commander deck else designated

-- | A multiset of two.
paired :: Printing.Printing -> Printing.Printing -> Map.Map Printing.Printing Natural.Type.Natural
paired a b = Map.fromListWith (+) [(a, 1), (b, 1)]

-- | Each designation of a commander multiset, in printing order.
occurrences :: Map.Map Printing.Printing Natural.Type.Natural -> [Printing.Printing]
occurrences = Map.foldrWithKey (\printing n rest -> replicate (Natural.toIntSaturating n) printing <> rest) []

-- | CR 702.124h's partner as deck building sees it: printed, or, CR
-- 903.13f(3), held by a card that can be a commander by itself with at most
-- one colour in its identity, in a Commander Draft that held Commander Masters
-- boosters.
deckBuildingPartner :: GameSettings.GameSettings -> Printing.Printing -> Bool
deckBuildingPartner settings printing =
  let masters format = Format.rules format == RuleFamily.CommanderDraft && Set.member DraftBooster.CommanderMasters (Format.boosters format)
   in hasPartner printing
        || ( Foldable.any masters (GameSettings.format settings)
               && aloneCommander settings printing
               && Set.size (Commander.colorIdentity printing) <= 1
           )

-- | Whether a deck's one commander can be this card: `soleCommander`, and no
-- Background, even one that said it could be your commander (CR 702.124k,
-- 903.3a).
aloneCommander :: GameSettings.GameSettings -> Printing.Printing -> Bool
aloneCommander settings printing = not (isBackground printing) && soleCommander settings printing

-- | CR 903.3's requirement of a deck's one commander, or CR 903.3a's, which asks
-- for no supertype (Parun.LegalitySpec's "CR 903.3a: a nonlegendary sorcery").
-- Brawl adds a planeswalker card (CR 903.12c).
--
-- The Vehicle and Spacecraft clauses, (b) and (c), are REGRESSION FENCES and
-- not proved: neither has a legendary printing in the corpus (Dawnsire, Sunstar
-- Dreadnought and U.S.S. Enterprise-D, Galaxy-Class would prove them).
soleCommander :: GameSettings.GameSettings -> Printing.Printing -> Bool
soleCommander settings printing =
  Face.canBeYourCommander (Card.frontFace (Printing.card printing))
    || ( legendary printing
           && ( creatureCard printing
                  || hasType CardType.Artifact (Subtype.Listed ListedSubtype.Vehicle) printing
                  || (hasType CardType.Artifact (Subtype.Listed ListedSubtype.Spacecraft) printing && hasPowerToughnessBox printing)
                  || (GameSettings.brawl settings && Set.member CardType.Planeswalker (printedTypes printing))
              )
       )

-- | CR 903.3(c)'s "with one or more power\/toughness boxes".
-- Reads a station symbol's Modification.SetBasePowerToughness beside
-- Face.power, because CR 722.1 puts the box inside a striation and CR 722.2b
-- makes it a static ability, leaving Face.power empty (CR 722.2c).
hasPowerToughnessBox :: Printing.Printing -> Bool
hasPowerToughnessBox printing =
  let face = Card.frontFace (Printing.card printing)
      sets ability = Foldable.any isBaseSet (NonEmpty.toList (StaticAbility.modifications ability))
      isBaseSet modification = case modification of
        Modification.SetBasePowerToughness {} -> True
        _ -> False
   in Maybe.isJust (Face.power face) || Foldable.any sets (Face.staticAbilities face)

-- | CR 903.3(a)'s "a creature card", asked of the card as it is in the COMMAND
-- ZONE rather than of its printed type line, because CR 113.6c functions an
-- ability stating which zones it does NOT function in before the game begins
-- (data/scenarios/commander's "CR 903.3 a legendary planeswalker that is a
-- creature card off the battlefield is designated").
--
-- The command zone stands in for "before the game begins" because
-- Parun.Types.StaticAbility.functionsFrom cannot tell rule 113.6b's positive
-- zone statement from rule 113.6c's negative one. A card printed "as long as
-- this card isn't in the command zone" would tell the two apart; Scryfall
-- o:"isn't in the command zone", 2026-09-18, has none.
--
-- Reads the modifications without asking `affected` or `condition`, which is
-- wider than the rule: an ability making some OTHER object a creature from the
-- command zone would count here. Grist's is the corpus's only ability that adds
-- a card type from that zone (checked over data\/cards, 2026-09-18).
creatureCard :: Printing.Printing -> Bool
creatureCard printing =
  let face = Card.frontFace (Printing.card printing)
      added =
        do
          ability <- Face.staticAbilities face
          Monad.guard (Set.member Zone.Command (StaticAbility.functionsFrom ability))
          Modification.CardType _ cardType <- NonEmpty.toList (StaticAbility.modifications ability)
          pure cardType
   in Set.member CardType.Creature (printedTypes printing)
        || Foldable.elem CardType.Creature added

-- | CR 903.3(b) and CR 903.3(c)'s card kinds, off the printed front face for the
-- reason `designations` gives.
-- The card TYPE is asked beside the subtype because CR 205.3g makes Vehicle and
-- Spacecraft artifact types, and CR 205.3n prints Spacecraft as a planar type as
-- well -- a subtype on its own would not tell the two apart.
hasType :: CardType.CardType -> Subtype.Subtype -> Printing.Printing -> Bool
hasType cardType subtype printing =
  Set.member cardType (printedTypes printing)
    && Foldable.elem subtype (TypeLine.subtypes (Face.typeLine (Card.frontFace (Printing.card printing))))

printedTypes :: Printing.Printing -> Set.Set CardType.CardType
printedTypes printing = TypeLine.types (Face.typeLine (Card.frontFace (Printing.card printing)))

-- | CR 101.1 / 903.3: `b` as it is beside `a`, a commander saying `b` can also
-- be one; Nothing where no such rule of `a`'s admits it. Asked of either card
-- alone: the permission is `a`'s, whatever `b` says or is. A Background can say
-- so too, though it is never a commander alone (Wizard from Beyond).
--
-- A card the rule makes legendary must then be one CR 903.3 allows: the rule
-- waives no more than the supertype.
admitsBeside :: GameSettings.GameSettings -> Printing.Printing -> Printing.Printing -> Maybe Printing.Printing
admitsBeside settings a b = Maybe.listToMaybe $ do
  Monad.guard (isBackground a || soleCommander settings a)
  DeckRule.AlsoCommander also <- Set.toList (Face.deckRules (Card.frontFace (Printing.card a)))
  Monad.guard (Filter.matches (Filter.contextFor Teams.none Nothing Nothing) (Projection.viewOfPrinting b) (AlsoCommander.matching also))
  Monad.guard (Foldable.all (Set.size (Commander.colorIdentity b) <=) (fmap Natural.toIntSaturating (AlsoCommander.maximumIdentity also)))
  if AlsoCommander.becomesLegendary also
    then do
      let promoted = madeLegendary b
      Monad.guard (aloneCommander settings promoted)
      pure promoted
    else pure b

-- | CR 707.2 / 707.9b: `card` as it is with this partner: a copy of it but for
-- the name where its deck rule says so, as the whole card is where a deck option
-- makes it one (Parun.Engine.DeckOption.copying). Two such cards copy nothing
-- (docs/decisions/what-enolc-copies.md).
--
-- Unprinted: a partner with two faces, of which only the front would take the
-- name; Parun.CardSpec's "no card with partner has a second face" keeps one out.
besidePartner :: Printing.Printing -> Printing.Printing -> Printing.Printing
besidePartner partner printing =
  let copies x = Set.member DeckRule.CopiesPartner (Face.deckRules (Card.frontFace (Printing.card x)))
      card = Printing.card printing
      front :| others = Card.Type.faces (Printing.card partner)
      named = front {Face.name = Face.name (Card.frontFace card)}
   in if copies printing && not (copies partner)
        then printing {Printing.card = card {Card.Type.layout = Card.Type.layout (Printing.card partner), Card.Type.faces = named :| others}, Printing.circled = Printing.circled partner}
        else printing

-- | This card, legendary on every face.
madeLegendary :: Printing.Printing -> Printing.Printing
madeLegendary printing =
  let card = Printing.card printing
      onLine typeLine = typeLine {TypeLine.supertypes = Set.insert (Supertype.Listed ListedSupertype.Legendary) (TypeLine.supertypes typeLine)}
      onFace face = face {Face.typeLine = onLine (Face.typeLine face)}
   in printing {Printing.card = card {Card.Type.faces = fmap onFace (Card.Type.faces card)}}

-- | CR 702.124h.
hasPartner :: Printing.Printing -> Bool
hasPartner = printedKeyword Keyword.Partner

-- | CR 702.124i. An intersection rather than one ability each, for CR 702.124g: a
-- card with two partner abilities may use either.
sharesPartnerText :: Printing.Printing -> Printing.Printing -> Bool
sharesPartnerText a b = not (Set.null (Set.intersection (partnerTexts a) (partnerTexts b)))

partnerTexts :: Printing.Printing -> Set.Set PartnerText.PartnerText
partnerTexts printing =
  Set.fromList
    ( do
        Keyword.PartnerText text <- Set.toList (Face.keywordSet (Card.frontFace (Printing.card printing)))
        pure text
    )

-- | CR 702.124j. Both memberships, because the rule asks it of EACH card; every
-- printed pair names both ways, so the two are proved only as a conjunction.
-- The legendary conjunct is proved by data/scenarios/commander's "CR 702.124j:
-- Ley Weaver and Lore Weaver name each other but are not legendary".
namesEachOther :: Printing.Printing -> Printing.Printing -> Bool
namesEachOther a b =
  legendary a
    && legendary b
    && Set.member (Commander.printedName b) (partnerWithNames a)
    && Set.member (Commander.printedName a) (partnerWithNames b)

-- | A set because CR 702.124g lets one card carry more than one partner ability.
partnerWithNames :: Printing.Printing -> Set.Set CardName.CardName
partnerWithNames printing =
  Set.fromList
    ( do
        Keyword.PartnerWith name <- Set.toList (Face.keywordSet (Card.frontFace (Printing.card printing)))
        pure name
    )

-- | CR 702.124j's "two LEGENDARY cards", creatures or not.
legendary :: Printing.Printing -> Bool
legendary printing =
  Set.member (Supertype.Listed ListedSupertype.Legendary) (TypeLine.supertypes (Face.typeLine (Card.frontFace (Printing.card printing))))

-- | CR 702.124k.
choosesBackground :: Printing.Printing -> Bool
choosesBackground = printedKeyword Keyword.ChooseABackground

-- | CR 702.124k's "a legendary Background enchantment card", which an
-- enchantment CREATURE is too.
isBackground :: Printing.Printing -> Bool
isBackground printing =
  let face = Card.frontFace (Printing.card printing)
      typeLine = Face.typeLine face
   in Set.member (Supertype.Listed ListedSupertype.Legendary) (TypeLine.supertypes typeLine)
        && Set.member CardType.Enchantment (TypeLine.types typeLine)
        && Foldable.elem (Subtype.Listed ListedSubtype.Background) (TypeLine.subtypes typeLine)

-- | CR 702.124m, whose pair are both legendary creature cards.
isDoctorsCompanion :: Printing.Printing -> Bool
isDoctorsCompanion printing = legendaryCreature printing && printedKeyword Keyword.DoctorsCompanion printing

-- | CR 702.124m's "legendary Time Lord Doctor creature card that has no other
-- creature types". The last clause is why this counts the creature types rather
-- than testing two memberships, which a Time Lord Doctor Warrior would pass.
-- Subtype.isCreatureType keeps an Equipment or a Vehicle's subtypes out of the
-- count.
isTheDoctor :: Printing.Printing -> Bool
isTheDoctor printing =
  let face = Card.frontFace (Printing.card printing)
      creatureTypes = Set.filter Subtype.Engine.isCreatureType (Set.fromList (TypeLine.subtypes (Face.typeLine face)))
   in legendaryCreature printing && creatureTypes == Set.fromList [Subtype.Listed ListedSubtype.TimeLord, Subtype.Listed ListedSubtype.Doctor]

-- | CR 702.124m's "two legendary CREATURE cards". Neither rule 702.124h's limb
-- nor rule 702.124k's shares this.
legendaryCreature :: Printing.Printing -> Bool
legendaryCreature printing =
  legendary printing
    && Set.member CardType.Creature (TypeLine.types (Face.typeLine (Card.frontFace (Printing.card printing))))

-- | CR 702.124a: a partner ability is read off the printed front face, for the
-- reason `designations` gives.
printedKeyword :: Keyword.Keyword -> Printing.Printing -> Bool
printedKeyword keyword printing =
  Set.member keyword (Face.keywordSet (Card.frontFace (Printing.card printing)))
