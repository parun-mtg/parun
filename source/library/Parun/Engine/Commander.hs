{-# LANGUAGE Safe #-}

-- | CR 903, the Commander variant, as far as a commander in the command zone
-- reaches it: CR 903.3's designation, CR 903.4's colour identity, CR 903.6's
-- starting zone, CR 903.8's cost increase, CR 903.9's return to the command
-- zone, and CR 903.10a's twenty-one-damage loss.
--
-- A FORMAT and not a card: rule 903 says these things of whatever card the
-- player designated, so none of this is a Parun.Types.CastingPermission, a
-- Parun.Types.PlayerEffect or a printed replacement.
--
-- The designation is a CARD IDENTITY on the player, for the reason
-- Parun.Types.Player.commander gives.
module Parun.Engine.Commander where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommanderLife as CommanderLife
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.DraftBooster as DraftBooster
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PartnerText as PartnerText
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StartingLifeChange as StartingLifeChange
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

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
-- A lone Background's arm is FIRST, ahead of `soleCommander`, so one that also
-- said it could be your commander (CR 903.3a) would still be refused (CR
-- 702.124k).
--
-- Empty is also what an ILLEGAL pair gets: Parun.Legality's Commander rule
-- family refuses such a deck, but Parun.Engine.Setup has no channel to refuse
-- one.
--
-- CR 903.3's own restriction on the card is asked of the ONE-card case alone:
-- each partner ability has its own requirements (CR 702.124a), so two
-- planeswalkers can be a legal pair.
--
-- A multiset because CR 903.13e lets a Commander Draft deck designate two of
-- one card; CR 903.13f(3)'s partner is `deckBuildingPartner`'s.
designations :: GameSettings.GameSettings -> Deck.Deck -> Map.Map Printing.Printing Natural.Type.Natural
designations settings deck =
  let named = Deck.commander deck
   in case occurrences named of
        [] -> named
        [one] | isBackground one -> Map.empty
        [one] | soleCommander settings one -> named
        [_] -> Map.empty
        [a, b] | deckBuildingPartner settings a && deckBuildingPartner settings b -> named
        [a, b] | sharesPartnerText a b -> named
        [a, b] | namesEachOther a b -> named
        [a, b] | choosesBackground a && isBackground b -> named
        [a, b] | choosesBackground b && isBackground a -> named
        [a, b] | isDoctorsCompanion a && isTheDoctor b -> named
        [a, b] | isDoctorsCompanion b && isTheDoctor a -> named
        [a, b] | admitsBeside settings a b || admitsBeside settings b a -> named
        _ -> Map.empty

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
               && not (isBackground printing)
               && soleCommander settings printing
               && Set.size (colorIdentity printing) <= 1
           )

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

-- | CR 101.1 / 903.3: `a`, itself a commander, says `b` can also be one. Asked
-- of either card alone: the permission is `a`'s, whatever `b` says or is.
admitsBeside :: GameSettings.GameSettings -> Printing.Printing -> Printing.Printing -> Bool
admitsBeside settings a b =
  let front = Card.frontFace (Printing.card b)
      admits rule = case rule of
        DeckRule.AlsoCommander also ->
          (Set.isSubsetOf (AlsoCommander.supertypes also) (TypeLine.supertypes (Face.typeLine front)) && Foldable.any (\subtype -> Set.member subtype (AlsoCommander.subtypes also)) (TypeLine.subtypes (Face.typeLine front)))
            || Set.member (Face.name front) (AlsoCommander.names also)
        _ -> False
   in soleCommander settings a && Foldable.any admits (Face.deckRules (Card.frontFace (Printing.card a)))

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
    && Set.member (printedName b) (partnerWithNames a)
    && Set.member (printedName a) (partnerWithNames b)

-- | A set because CR 702.124g lets one card carry more than one partner ability.
partnerWithNames :: Printing.Printing -> Set.Set CardName.CardName
partnerWithNames printing =
  Set.fromList
    ( do
        Keyword.PartnerWith name <- Set.toList (Face.keywordSet (Card.frontFace (Printing.card printing)))
        pure name
    )

-- | CR 702.124j's "[name]", CR 201.2a's identity.
printedName :: Printing.Printing -> CardName.CardName
printedName = Face.name . Card.frontFace . Printing.card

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

-- | CR 903.3, called once per designation with the identity of the card put into
-- the command zone, and by `promote`.
designate :: PlayerId.PlayerId -> CardIdentity.CardIdentity -> GameState.GameState -> GameState.GameState
designate pid identity gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.commander = Set.insert identity (Player.commander p)}) pid (GameState.players gs)}

-- | CR 903.3: make each card representing this object a commander of its
-- owner, beside those the player has (Year-End Review). An attribute of
-- the card, as a deck's own designation is:
-- docs/decisions/whether-a-promoted-commander-stays-one-in-a-new-game.md.
promote :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
promote oid gs = case Game.lookupObject oid gs of
  Nothing -> gs
  Just obj -> Foldable.foldl' (\g (owner, (_, identity)) -> designate owner identity g) gs (Ante.ownedCardsOf obj)

-- | CR 903.3: this player has no commander.
demoteAll :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
demoteAll pid gs = gs {GameState.players = Map.adjust (\p -> p {Player.commander = Set.empty}) pid (GameState.players gs)}

-- | CR 903.3: none of these is a commander any longer, whoever's each was. What
-- was counted against them (CR 903.8, 903.10a) stays, and counts for nothing
-- while they aren't.
demote :: Set.Set CardIdentity.CardIdentity -> GameState.GameState -> GameState.GameState
demote identities gs = gs {GameState.players = fmap (\p -> p {Player.commander = Set.difference (Player.commander p) identities}) (GameState.players gs)}

-- | CR 101.1 / 903.3: make this token, which no card represents, a commander of
-- this player, under an identity of its own (The Tale of Jimothy).
designateToken :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
designateToken pid oid gs =
  let identity = Game.mintIdentity oid pid
   in designate pid identity gs {GameState.objects = Map.adjust (\obj -> obj {Object.identity = Just identity}) oid (GameState.objects gs)}

-- | CR 903.8: this player has cast no commander from the command zone.
forgetCasts :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
forgetCasts pid gs = gs {GameState.players = Map.adjust (\p -> p {Player.commanderCasts = Map.empty}) pid (GameState.players gs)}

-- | CR 903.10a: these commanders have dealt this player no combat damage.
forgetDamage :: Set.Set CardIdentity.CardIdentity -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
forgetDamage identities pid gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.commanderDamage = Map.withoutKeys (Player.commanderDamage p) identities}) pid (GameState.players gs)}

-- | CR 903.11 / 903.12a: Brawl is one, and otherwise a designated commander
-- stands in for the variant, `Parun.Engine.Setup.startingLife`'s reason, one
-- promoted during the game too
-- (docs/decisions/whether-promoting-a-commander-makes-a-commander-game.md). A
-- subgame keeps the designations, so a subgame of a Commander game is one:
-- docs/decisions/whether-a-subgame-of-a-commander-game-is-one.md.
isCommanderGame :: GameState.GameState -> Bool
isCommanderGame gs =
  GameSettings.brawl (MatchScope.settings (GameState.match gs))
    || not (Foldable.all (Set.null . Player.commander) (GameState.players gs))

-- | CR 903.3. Neither the controller nor the current owner is asked: the
-- designation is an attribute of the card, so a stolen commander is still one,
-- and so is one whose owner an ante card changed (CR 108.3, 407.3).
isCommander :: ObjectId.ObjectId -> GameState.GameState -> Bool
isCommander oid gs = not (Foldable.null (commandersOn oid gs))

-- | CR 903.3: each commander this object is, the cards `commanderCardsOf` finds
-- and any token an effect made one (`designateToken`), which a merged permanent
-- may have among its components (CR 731.2). Rules about a CARD ask
-- `commanderCardsOf` instead.
commandersOn :: ObjectId.ObjectId -> GameState.GameState -> [CardIdentity.CardIdentity]
commandersOn oid gs =
  let tokensOf obj = fmap snd (identifiedTokens (Object.identity obj) (Object.source obj))
      tokens = filter (\identity -> Maybe.isJust (designatorOf identity gs)) (foldMap tokensOf (Game.lookupObject oid gs))
   in fmap snd (commanderCardsOf oid gs) <> tokens

-- | Each token with an identity (`designateToken`) among what represents an
-- object of this source: the object, whose own identity is given, or a merged
-- permanent's components (CR 731.2).
identifiedTokens :: Maybe CardIdentity.CardIdentity -> Source.Source -> [(PrintingId.PrintingId, CardIdentity.CardIdentity)]
identifiedTokens own source = do
  MergeComponent.OfToken printingId (Just identity) <- case source of
    Source.OfToken printingId -> [MergeComponent.OfToken printingId own]
    _ -> Foldable.toList (Game.componentsOf source)
  pure (printingId, identity)

-- | Is this a commander, face up in a public zone (CR 400.2), where Commander
-- enchantment's reminder text keeps an Aura on it?
-- docs/decisions/which-moves-commander-enchantment-follows.md
isFaceUpCommander :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFaceUpCommander oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> not (Game.isHiddenZone (Object.zone obj) || Facing.isFaceDown (Object.facing obj) || Object.exiledFaceDown obj) && isCommander oid gs

-- | Command From the Shadows: is this a commander still face down and secret in
-- the command zone? Every commander that isn't has been revealed, so a player
-- with none has revealed them all
-- (docs/decisions/whether-a-player-with-no-commander-has-revealed-them-all.md).
isSecret :: ObjectId.ObjectId -> GameState.GameState -> Bool
isSecret oid gs =
  let secret facing = case facing of
        Facing.FaceDown state -> FaceDownState.reason state == FaceDownReason.SecretCommander
        Facing.FaceUp -> False
   in Set.member oid (GameState.command gs) && maybe False (secret . Object.facing) (Game.lookupObject oid gs)

-- | This player's commanders that are still secret.
secretsOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
secretsOf pid gs = filter (\oid -> isSecret oid gs) (commandersOf pid gs)

-- | Command From the Shadows: every commander in the command zone face down.
-- Asked only as a game is set up, so none once revealed is turned down again.
hideAll :: GameState.GameState -> GameState.GameState
hideAll gs = Foldable.foldl' (flip (Game.turnFacing (Facing.faceDown FaceDownReason.SecretCommander))) gs (filter (\oid -> isCommander oid gs) (Set.toList (GameState.command gs)))

-- | Turn a secret commander face up for good; anything else is left alone.
unveil :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unveil oid gs = if isSecret oid gs then Game.turnFacing Facing.FaceUp oid gs else gs

-- | CR 903.3's designation, read off the cards representing this object: the
-- printing and identity of each designated one.
--
-- Matches on the card's IDENTITY, under whichever player it is a commander of
-- (`designatorOf`). Another copy of the printing, or a copy effect's object,
-- which carries no identity (CR 707.10), is not the commander
-- (data/scenarios/commander's "CR 903.3 a second copy of the commander's card is
-- not a commander").
--
-- CARDS in the plural for CR 903.9c's melded or merged permanent, read through
-- Game.componentsOf, a classifier over Source and never a case on
-- Source.OfMeld. Several for a permanent melded from both of a player's
-- commanders (CR 903.3b): it is each of them.
commanderCardsOf :: ObjectId.ObjectId -> GameState.GameState -> [(PrintingId.PrintingId, CardIdentity.CardIdentity)]
commanderCardsOf oid gs = do
  obj <- Maybe.maybeToList (Game.lookupObject oid gs)
  -- CR 903.9c names "the card that represents it and is a commander", so a
  -- merged permanent's component that is no card -- a token (CR 111.6) or CR
  -- 731.2's copy of a spell (CR 707.10) -- is never one.
  filter (\(_, identity) -> Maybe.isJust (designatorOf identity gs)) (Ante.cardsOf obj)

-- | CR 903.3 / 608.2h: the commanders this object is, or was as it last existed.
commandersWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardIdentity.CardIdentity
commandersWithLastKnown oid gs =
  Maybe.fromMaybe Set.empty (Game.liveOrLastKnown (const (Set.fromList (commandersOn oid gs))) LastKnown.commanders oid gs)

-- | CR 408.1 / 903.3: the commanders this player owns in the command zone.
inCommandZone :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
inCommandZone pid gs =
  filter
    (\oid -> fmap Object.owner (Game.lookupObject oid gs) == Just pid && isCommander oid gs)
    (Set.toList (GameState.command gs))

-- | CR 903.3: whose commander this card is. The player whose deck designated
-- it, or who owned it as it was promoted, who need not have started the game
-- with it (CR 108.3, 407.3).
designatorOf :: CardIdentity.CardIdentity -> GameState.GameState -> Maybe PlayerId.PlayerId
designatorOf identity gs = fmap fst (Foldable.find (Set.member identity . Player.commander . snd) (Map.toList (GameState.players gs)))

-- | CR 903.9c: the cards of a melded or merged permanent split off to the
-- command zone, or none when the whole object moves instead: a single card, or a
-- permanent every component of which is a commander, both of which go
-- (docs/decisions/how-many-commanders-brisela-puts-into-the-command-zone.md).
commandZoneComponents :: ObjectId.ObjectId -> GameState.GameState -> [PrintingId.PrintingId]
commandZoneComponents oid gs =
  let components = foldMap (Game.componentsOf . Object.source) (Game.lookupObject oid gs)
      commanders = commanderCardsOf oid gs
   in if Foldable.length commanders < Seq.length components then fmap fst commanders else []

-- | CR 903.3: the printed name of the card a commander designation names, read
-- off whichever object represents it now; Nothing when none does. A token's is
-- the name its creator defined (CR 111.3), which outlasts the token (CR 111.7).
designatedName :: CardIdentity.CardIdentity -> GameState.GameState -> Maybe CardName.CardName
designatedName identity gs =
  let named oid = do
        (printingId, _) <- Foldable.find ((== identity) . snd) (commanderCardsOf oid gs)
        nameAt printingId
      nameAt printingId = fmap printedName (Game.printingOf printingId gs)
      live = foldMap (\obj -> identifiedTokens (Object.identity obj) (Object.source obj)) (Map.elems (GameState.objects gs))
      gone = foldMap (identifiedTokens (Just identity) . LastKnown.source) (filter (Set.member identity . LastKnown.commanders) (Map.elems (Snapshots.lastKnown (GameState.snapshots gs))))
      tokens = fmap (nameAt . fst) (filter ((== identity) . snd) (live <> gone))
   in Foldable.asum (fmap named (Map.keys (GameState.objects gs)) <> tokens)

-- | CR 903.10a, by the player whose commander each is (CR 903.3) and its name.
commanderDamageTo :: PlayerId.PlayerId -> GameState.GameState -> Map.Map PlayerId.PlayerId (Map.Map CardName.CardName Natural.Type.Natural)
commanderDamageTo pid gs =
  let tally = foldMap (Map.toList . Player.commanderDamage) (Map.lookup pid (GameState.players gs))
   in Map.fromListWith
        (Map.unionWith (+))
        ( do
            (identity, amount) <- tally
            Just name <- [designatedName identity gs]
            Just whose <- [designatorOf identity gs]
            pure (whose, Map.singleton name amount)
        )

-- | CR 903.3e: the objects that are this player's commanders, in every zone, a
-- phased-out one among them for `commanderColorIdentity` (CR 903.4a); a reader
-- of its current characteristics drops it (CR 702.26b).
commandersOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
commandersOf pid gs =
  let mine identity = maybe False (Set.member identity . Player.commander) (Map.lookup pid (GameState.players gs))
   in do
        oid <- Map.keys (GameState.objects gs)
        Monad.guard (Maybe.isJust (Game.zoneOf oid gs))
        Monad.guard (Foldable.any mine (commandersOn oid gs))
        pure oid

-- | CR 903.3: the commanders this player has, a token that has ceased to exist
-- (CR 111.7) or a card that has left the game not among them.
commanderIdentitiesOf :: PlayerId.PlayerId -> GameState.GameState -> Set.Set CardIdentity.CardIdentity
commanderIdentitiesOf pid gs =
  Set.intersection
    (foldMap Player.commander (Map.lookup pid (GameState.players gs)))
    (Set.fromList (Foldable.concatMap (\oid -> commandersOn oid gs) (commandersOf pid gs)))

-- | CR 903.3 / 608.2h: whether this object is, or was as it last existed, a card
-- or token that is now this player's commander.
isCommanderOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
isCommanderOf pid oid gs =
  not (Set.disjoint (commandersWithLastKnown oid gs) (foldMap Player.commander (Map.lookup pid (GameState.players gs))))

-- | CR 903.4 / 702.124c, or Nothing without a commander, which CR 903.4f leaves
-- undefined. Read off each designated card's printing, so a colour an effect
-- gave the commander is not in it (CR 903.4a).
commanderColorIdentity :: PlayerId.PlayerId -> GameState.GameState -> Maybe (Set.Set Color.Color)
commanderColorIdentity pid gs = case Foldable.concatMap (\oid -> commanderCardsOf oid gs) (commandersOf pid gs) of
  [] -> Nothing
  cards -> Just (foldMap (maybe Set.empty colorIdentity . (\x -> Game.printingOf x gs) . fst) cards)

-- | CR 103.4: how much this player's commanders increase their starting life
-- total, each where the deck's colour identity is the one it names.
startingLifeIncrease :: PlayerId.PlayerId -> GameState.GameState -> Integer
startingLifeIncrease pid gs =
  let identity = commanderColorIdentity pid gs
      cards = filter (\(_, card) -> designatorOf card gs == Just pid) (Foldable.concatMap (\oid -> commanderCardsOf oid gs) (commandersOf pid gs))
      increase (printingId, _) = case Game.printingOf printingId gs >>= Face.commanderLife . Card.frontFace . Printing.card of
        Just life | Just (CommanderLife.identity life) == identity -> case CommanderLife.change life of
          StartingLifeChange.IncreasedBy n -> toInteger n
        _ -> 0
   in Foldable.sum (fmap increase cards)

-- | CR 903.4, over every face (CR 903.4d, 903.4e). Rules text is Face.oracleText
-- less its reminder text (CR 903.4c), plus the symbols circled on this copy
-- (CR 207.5) and the colour chosen for it as a commander (CR 903.4b).
colorIdentity :: Printing.Printing -> Set.Set Color.Color
colorIdentity printing =
  let ofFace face =
        Face.colorIndicator face
          <> foldMap (definedColors (Printing.chosenColor printing)) (Monad.mfilter (not . CharacteristicColors.outsideIdentity) (Face.characteristicColors face))
          <> symbolColors (foldMap ManaCost.unwrap (Face.manaCost face))
          <> symbolColors (foldMap ManaSymbolText.rulesTextSymbols (Face.oracleText face))
      symbolColors :: [ManaSymbol.ManaSymbol] -> Set.Set Color.Color
      symbolColors = Set.fromList . Foldable.concatMap ManaSymbolText.symbolColors
   in Printing.circled printing <> foldMap ofFace (Card.Type.faces (Printing.card printing))

-- | CR 604.3 / 903.4b: the colours a colour-defining ability defines, given
-- the colour chosen for it before the game, if any (CR 607.5a).
definedColors :: Maybe Color.Color -> CharacteristicColors.CharacteristicColors -> Set.Set Color.Color
definedColors chosen defined =
  CharacteristicColors.colors defined <> (if CharacteristicColors.chosen defined then foldMap Set.singleton chosen else Set.empty)

-- | CR 903.4b / 607.2p: the colour chosen before the game for this object's
-- commander card, kept as it changes zones; Nothing for an object no
-- designated card is, so a copy of a commander and another deck's copy of its
-- card made no choice (CR 607.5a).
chosenColorOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Color.Color
chosenColorOf oid gs = Maybe.listToMaybe (Maybe.mapMaybe (\(printingId, _) -> Game.printingOf printingId gs >>= Printing.chosenColor) (commanderCardsOf oid gs))

-- | CR 903.10a / CR 704.6c.
--
-- The MAXIMUM over the tally and never its sum, the rule's "by the SAME
-- commander" (data/scenarios/commander's "CR 702.124d two partners dealing
-- eleven each kill nobody").
--
-- CR 903.12h removes the rule outright in a Brawl game. The tally itself is
-- still kept, so a card that reads it still can.
--
-- Only damage from what is still a commander counts
-- (data/scenarios/commander/cr-903-10a-damage-from-a-card-that-stopped-being-a-commander-counts-for-nothing.json).
lethalDamage :: PlayerId.PlayerId -> GameState.GameState -> Bool
lethalDamage pid gs
  | GameSettings.brawl (MatchScope.settings (GameState.match gs)) = False
  | otherwise = case Map.lookup pid (GameState.players gs) of
      Nothing -> False
      Just player -> Foldable.any (>= 21) (Map.elems (Map.restrictKeys (Player.commanderDamage player) (foldMap Player.commander (GameState.players gs))))

-- | CR 903.8: how many times over `pid` owes the commander tax to cast `oid`.
taxedCasts :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
taxedCasts pid oid gs
  | not (canCastFromCommandZone pid oid gs) = 0
  -- The object has to be in the command zone NOW, or the tax would follow a
  -- commander cast from its owner's hand. Parun.Engine.Cost.total asks this about
  -- ACTIVATED abilities too, which a commander on the battlefield owes no tax on.
  | not (Set.member oid (GameState.command gs)) = 0
  -- CR 702.124d: the count is the one kept against THIS designation, the only one
  -- a card in the command zone has.
  | otherwise = Foldable.sum (fmap (\(_, identity) -> castCount pid identity gs) (commanderCardsOf oid gs))

-- | CR 903.8's permission half: only a commander's OWNER may.
canCastFromCommandZone :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canCastFromCommandZone pid oid gs =
  isCommander oid gs && fmap Object.owner (Game.lookupObject oid gs) == Just pid

-- | CR 903.8, asked of one designation (CR 702.124d).
castCount :: PlayerId.PlayerId -> CardIdentity.CardIdentity -> GameState.GameState -> Natural.Type.Natural
castCount pid identity gs =
  maybe 0 (Map.findWithDefault 0 identity . Player.commanderCasts) (Map.lookup pid (GameState.players gs))

-- | CR 903.8, the cast in progress included once recorded. Summed over every
-- player's tally, though only the owner can cast it from there.
timesCastFromCommandZone :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
timesCastFromCommandZone oid gs = Foldable.sum $ do
  (_, identity) <- commanderCardsOf oid gs
  player <- Map.elems (GameState.players gs)
  pure (Map.findWithDefault 0 identity (Player.commanderCasts player))

-- | CR 903.9a: the commanders their owners may put into the command zone right
-- now, paired with the owner to ask.
--
-- Rule 903.9a's "since the last time state-based actions were checked" is what
-- keeps a declining owner from being asked again. The watermark is
-- TurnRegisters.damageScannedThrough, which is not a damage-only mark despite
-- its name: it is how far the STATE-BASED ACTION CHECK has consumed the event
-- log.
--
-- Keyed off Moved.arrivals: the object ZoneChange.departed names no longer
-- exists, and ZoneChange.object alone misses one of the TWO cards a melded
-- permanent's departure puts into the zone (CR 713.8). CR 903.9c governs only
-- the CR 903.9b replacement, `commandZoneOffer` below.
--
-- GameEvent.ArrivedUnseen too: CR 702.26n's exile of a phased-out commander
-- records no Moved (CR 702.26b), but the card arriving in exile is a new,
-- phased-in object (CR 400.7) that CR 903.9a asks about all the same
-- (data/scenarios/commander/cr-903-9a-a-phased-out-commander-exiled-by-a-departure-is-offered-the-command-zone.json).
--
-- Takes the unscanned events rather than reading them off the state, because
-- Parun.Engine.Event.Record, which reads them, imports this module.
returnable :: [GameEvent.GameEvent] -> GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)]
returnable events gs =
  let arrivals = Foldable.concatMap arrivalsOf events
      arrivalsOf event = case event of
        GameEvent.Moved m
          | Foldable.elem (ZoneChange.to (Moved.change m)) [Zone.Graveyard, Zone.Exile] -> Foldable.toList (Moved.arrivals m)
        GameEvent.ArrivedUnseen oid -> [oid]
        _ -> []
      stillThere oid = case Game.lookupObject oid gs of
        Nothing -> False
        Just obj -> Foldable.elem (Object.zone obj) [Zone.Graveyard, Zone.Exile]
      offer oid = case Game.lookupObject oid gs of
        Just obj | not (Foldable.null (commanderCardsOf oid gs)) && stillThere oid -> Just (Object.owner obj, oid)
        _ -> Nothing
   in Maybe.mapMaybe offer (ListUtils.nubOrd arrivals)

-- | CR 903.9b's CONDITION half: the owner to ask.
-- Parun.Engine.Event.CommandZone.offerCommandZone is the question, and reads CR
-- 903.9c's melded or merged commander.
--
-- Asked of ZoneChange.departed, the id that still exists: the proposed event
-- has not moved anything yet.
--
-- No owner check on the destination: an object headed for any hand or library
-- goes to its OWNER's (CR 400.3).
--
-- CR 903.9b's exception to CR 614.5 needs nothing here: this is asked once per
-- proposed zone change, and CR 608.2f's batch reaches the funnel one member at
-- a time, in its owners' turn order (Event.inAskingOrder)
-- (data/scenarios/commander/cr-903-9b-the-offer-applies-once-per-commander-in-the-same-event.json).
commandZoneOffer :: ZoneChange.ZoneChange -> GameState.GameState -> Maybe PlayerId.PlayerId
commandZoneOffer zc gs
  | Foldable.notElem (ZoneChange.to zc) [Zone.Hand, Zone.Library] = Nothing
  | Foldable.null (commanderCardsOf (ZoneChange.departed zc) gs) = Nothing
  | otherwise = fmap Object.owner (Game.lookupObject (ZoneChange.departed zc) gs)

-- | CR 903.8's counter, bumped as the cast is announced. Called by
-- Parun.Engine.Cast only when the spell left the COMMAND ZONE.
--
-- Counted against THIS commander (CR 702.124d), which is why it takes an object
-- rather than the player alone: the SPELL on the stack (CR 601.2a), whose
-- identity Object.newIncarnation kept across CR 400.7.
recordCast :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordCast pid oid gs =
  let count p (_, identity) = p {Player.commanderCasts = Map.insertWith (+) identity 1 (Player.commanderCasts p)}
   in gs {GameState.players = Map.adjust (\p -> Foldable.foldl' count p (commanderCardsOf oid gs)) pid (GameState.players gs)}
