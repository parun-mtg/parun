{-# LANGUAGE Safe #-}

-- | A game's things in a player's words: seats, objects, mana, counters,
-- witnessed entries and results, as the web client and the line protocol say
-- them. Reads nothing but the decoded view, and a card's printed text by a
-- name the view shows.
module Parun.Play.Wording where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Keyword as Engine.Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerView as Engine.PlayerView
import qualified Parun.Engine.Sba as Sba
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Cost as Oracle.Cost
import qualified Parun.Oracle.Effect as Oracle.Effect
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AwaitedRoll as AwaitedRoll
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GuessAnswer as GuessAnswer
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.Held as Held
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordExpansion as KeywordExpansion
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LeftOut as LeftOut
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.LossCause as LossCause
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.ReplacedEvent as ReplacedEvent
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.RuleChange as RuleChange
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourceQuality as SourceQuality
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Tracker as Tracker
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | A seat as the naming calls it, else by its number from one: "Player 1".
player :: Naming.Naming -> PlayerId.PlayerId -> Text.Text
player naming pid = Map.findWithDefault (Text.pack ("Player " <> show (PlayerId.unwrap pid + 1))) pid (Naming.unwrap naming)

-- | CR 706.2: the roll to visit an object phased out waits for, as an event
-- ("Alice rolls a 3 or less to visit their Attractions").
awaitedRoll :: Naming.Naming -> AwaitedRoll.AwaitedRoll -> Text.Text
awaitedRoll naming awaiting =
  let watched = AwaitedRoll.roll awaiting
      number = case RollTrigger.result watched of
        RolledNumber.Stated n -> "a " <> show n
        RolledNumber.Highest -> "the highest number"
        RolledNumber.Unread -> "any number"
      compared = case RollTrigger.comparison watched of
        Comparison.Exactly -> number
        Comparison.AtLeast -> number <> " or more"
        Comparison.AtMost -> number <> " or less"
        Comparison.LessThan -> "less than " <> number
        Comparison.GreaterThan -> "more than " <> number
   in player naming (AwaitedRoll.controller awaiting) <> Text.pack (" rolls " <> compared <> " to visit their Attractions")

-- | No seat named, as the line protocol says them: each "Player N".
unnamed :: Naming.Naming
unnamed = Naming.MkNaming Map.empty

-- | A team's name (CR 808.1), "Team 1" for the first, as the lobby names it.
team :: TeamId.TeamId -> Text.Text
team t = Text.pack ("Team " <> show (TeamId.unwrap t + 1))

-- | A hand's cards, lands first, then spells, each by `ordered`.
handOrder :: PlayerView.PlayerView -> [ObjectView.ObjectView] -> [ObjectView.ObjectView]
handOrder view held =
  let (lands, spells) = List.partition (isA CardType.Land) held
   in ordered view lands <> ordered view spells

-- | Whether the seat sees the object as having a card type.
isA :: CardType.CardType -> ObjectView.ObjectView -> Bool
isA t = maybe False (Set.member t . ProjectedCharacteristics.cardTypes) . ObjectView.characteristics

-- | By mana value, then name, ties in the view's order.
ordered :: PlayerView.PlayerView -> [ObjectView.ObjectView] -> [ObjectView.ObjectView]
ordered view = List.sortOn (\o -> (Maybe.fromMaybe 0 (ObjectView.characteristics o >>= ProjectedCharacteristics.manaValue), Text.toLower (nameOf view o)))

-- | An object's name, power and toughness, status, which ability it is (CR
-- 113.7a), the modes (CR 700.2) and X (CR 601.2b) chosen for it, and what it
-- targets, divided how (CR 601.2c-d / 602.2b / 603.3d).
describe :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> Text.Text
describe naming view o =
  let pt = do
        c <- ObjectView.characteristics o
        p <- ProjectedCharacteristics.power c
        t <- ProjectedCharacteristics.toughness c
        pure (Text.pack (" " <> show p <> "/" <> show t))
      status =
        (Monad.guard (ObjectView.tapped o == TapState.Tapped) *> [Text.pack "tapped"])
          <> ( do
                 Monad.guard (ObjectView.damage o > 0)
                 [Text.pack (show (ObjectView.damage o) <> " damage")]
             )
          <> fmap (\(kind, n) -> counters n kind) (filter (\(_, n) -> n > 0) (Map.toList (ObjectView.counters o)))
      targeting = case targetNames naming view o of
        [] -> Text.empty
        targets -> Text.pack " targeting " <> listing targets
      moded = case Foldable.toList (ObjectView.modes o) of
        [] -> Text.empty
        [idx] -> Text.pack " with mode " <> modeWords idx
        several -> Text.pack " with modes " <> listing (fmap modeWords several)
      modeWords idx = maybe (modeNumber idx) (\text -> Text.pack "\"" <> text <> Text.pack "\"") (modeText view o idx)
      which = foldMap (\text -> Text.pack " \"" <> text <> Text.pack "\"") (ObjectView.ability o >>= abilityText view)
   in nameOf view o <> Maybe.fromMaybe Text.empty pt <> (if Foldable.null status then Text.empty else Text.pack " (" <> Text.intercalate (Text.pack ", ") status <> Text.pack ")") <> which <> moded <> foldMap (\x -> Text.pack (" with X = " <> show x)) (ObjectView.announcedX o) <> targeting

-- | CR 601.2c-d: what a spell or ability on the stack targets, each with what
-- its division gives it: "Goblin Piker (3)".
targetNames :: Naming.Naming -> PlayerView.PlayerView -> ObjectView.ObjectView -> [Text.Text]
targetNames naming view o =
  let shares r = Maybe.mapMaybe (Map.lookup r) (Foldable.toList (ObjectView.divisions o))
      divided r = case shares r of
        [] -> Text.empty
        ns -> Text.pack (" (" <> List.intercalate ", " (fmap show ns) <> ")")
   in fmap (\r -> recipientName naming view r <> divided r) (ObjectView.targets o)

-- | CR 700.2: the modal a spell or ability on the stack carries out.
modalOf :: ObjectView.ObjectView -> Maybe (Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card))
modalOf o = case fmap AbilityView.ability (ObjectView.ability o) of
  Just (Just (StackedAbility.Activated activated)) -> Just (ActivatedAbility.modal activated)
  Just (Just (StackedAbility.Triggered triggered)) -> Just (TriggeredAbility.modal triggered)
  Just Nothing -> Nothing
  Nothing -> fmap ProjectedCharacteristics.spell (ObjectView.characteristics o)

-- | CR 700.2: the Oracle text of a mode of a spell or ability on the stack,
-- its source named as abilityText names it; Nothing for one Parun.Oracle does
-- not render yet.
modeText :: PlayerView.PlayerView -> ObjectView.ObjectView -> ModeIndex.ModeIndex -> Maybe Text.Text
modeText view o idx = do
  mode <- modalOf o >>= Modal.modeAtIndex idx
  let name = Maybe.fromMaybe (Text.pack "this object") (maybe (knownName view (ObjectView.object o)) (\a -> sourceName view (AbilityView.source a) (AbilityView.hiddenSource a)) (ObjectView.ability o))
  Foldable.find (not . Text.null) (Oracle.Effect.mode (Oracle.contextOf name []) mode)

-- | A mode by its place in the printed list, the first being 1.
modeNumber :: ModeIndex.ModeIndex -> Text.Text
modeNumber idx = Text.pack (show (ModeIndex.unwrap idx + 1))

-- | CR 113.7a: an ability on the stack's Oracle text, which tells apart two
-- abilities of one source, its source called by the name the seat knows it
-- by, else "this object"; Nothing for one hidden from the seat, or that
-- Parun.Oracle does not render yet.
abilityText :: PlayerView.PlayerView -> AbilityView.AbilityView -> Maybe Text.Text
abilityText view a = AbilityView.ability a >>= stackedText view (AbilityView.source a) (sourceName view (AbilityView.source a) (AbilityView.hiddenSource a))

-- | What the seat calls an ability's source: by the name it knows the object
-- by, else the one a hidden source had as the ability triggered.
sourceName :: PlayerView.PlayerView -> Maybe ObjectId.ObjectId -> Maybe CardName.CardName -> Maybe Text.Text
sourceName view source hidden = Monad.mplus (source >>= knownName view) (fmap CardName.unwrap hidden)

-- | An ability's Oracle text, its source called `called`, else "this object".
stackedText :: PlayerView.PlayerView -> Maybe ObjectId.ObjectId -> Maybe Text.Text -> StackedAbility.StackedAbility -> Maybe Text.Text
stackedText view source called stacked =
  let name = Maybe.fromMaybe (Text.pack "this object") called
      context = Oracle.contextOf name []
      -- CR 702.1: a keyword's ability as the keyword prints, "Cycling {2}",
      -- where that keyword mints no other activated ability; reconfigure's two
      -- (CR 702.151a) are not told apart by it.
      keyworded activated =
        do
          Just k <- [ActivatedAbility.keyword activated]
          let minted = Engine.Keyword.expansionOf k
          Monad.guard (Foldable.length (KeywordExpansion.fromHand minted <> KeywordExpansion.fromGraveyard minted <> KeywordExpansion.onBattlefield minted 1) == 1)
          Oracle.Keyword.printed name k
      creature = Foldable.any (isA CardType.Creature) (source >>= (\x -> Map.lookup x (objects view)))
   in Maybe.listToMaybe $ case stacked of
        StackedAbility.Activated activated -> Oracle.activated context context activated <> keyworded activated
        StackedAbility.Triggered triggered -> Oracle.triggered context creature triggered

-- | CR 708.2a: a face-down object has no name, and a hidden one shows none;
-- CR 406.3 / 708.5: a face-down card the seat may look at names its card too.
-- CR 113.7a / 602.2a: an ability has no name, so it is named by its source,
-- and one hidden from the seat is said to be.
nameOf :: PlayerView.PlayerView -> ObjectView.ObjectView -> Text.Text
nameOf view o = case ObjectView.ability o of
  Just a
    | Maybe.isNothing (AbilityView.ability a) -> Text.pack "a hidden ability"
    | otherwise -> maybe (Text.pack "an ability") (<> Text.pack "'s ability") (sourceName view (AbilityView.source a) (AbilityView.hiddenSource a))
  Nothing -> cardName o

-- | A card's name as the seat sees it.
cardName :: ObjectView.ObjectView -> Text.Text
cardName o =
  let shown = case ObjectView.characteristics o of
        Nothing | Maybe.isNothing (ObjectView.face o) -> Text.pack "a hidden card"
        Just c | not (Set.null (ProjectedCharacteristics.names c)) -> PromptOffer.namesText (ProjectedCharacteristics.names c)
        -- A Room with both doors locked has neither half's name (CR 709.5).
        Just c | Just whole <- ProjectedCharacteristics.halves c -> Text.intercalate (Text.pack " // ") (fmap (CardName.unwrap . Face.name) (Foldable.toList (Card.faces whole))) <> Text.pack " (locked)"
        _ -> Text.pack "a face-down card"
      card = foldMap (\f -> Text.pack " (" <> PromptOffer.namesText (ProjectedCharacteristics.names f) <> Text.pack ")") (ObjectView.face o)
   in shown <> card

-- | How an object's own text names it (CR 201.5): by its names, or past
-- PromptOffer.nameLimit as stackedText names a source it can't.
selfName :: Set.Set CardName.CardName -> Text.Text
selfName names = if Set.size names > PromptOffer.nameLimit then Text.pack "this object" else PromptOffer.namesText names

-- | The names a reader reads an object's card by: none past
-- PromptOffer.nameLimit.
readableNames :: Set.Set CardName.CardName -> Set.Set CardName.CardName
readableNames names = if Set.size names > PromptOffer.nameLimit then Set.empty else names

-- | The names a seat may read an object's card by: the card behind a face-down
-- object it may look at (CR 708.5), else the object's own, which a face-down
-- one has none of (CR 708.2a).
cardNames :: ObjectView.ObjectView -> Set.Set CardName.CardName
cardNames o =
  let -- A Room's locked halves still print their text (CR 709.5).
      readable c = readableNames (ProjectedCharacteristics.names c) <> foldMap (Set.fromList . fmap Face.name . Foldable.toList . Card.faces) (ProjectedCharacteristics.halves c)
   in maybe (foldMap readable (ObjectView.characteristics o)) (readableNames . ProjectedCharacteristics.names) (ObjectView.face o)

-- | An object in full, as the seat sees it: its summary, its characteristics
-- now, the card behind it when face down and the seat may look, a foretell
-- cost it was given (CR 702.143e), its counters, and the printed Oracle text
-- of the faces it is named for; or why the card data could not say.
details :: Naming.Naming -> (CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)) -> PlayerView.PlayerView -> ObjectView.ObjectView -> Either InvalidCorpus.InvalidCorpus [Text.Text]
details naming lookUp view o =
  let names = cardNames o
      counted (kind, n) = Text.pack (show n <> " ") <> counterName kind
   in do
        looked <- traverse lookUp (Set.toList names)
        let faces = Foldable.concatMap (filter ((\x -> Set.member x names) . Face.name) . Foldable.toList . Card.faces) (ListUtils.nubOrd (Maybe.catMaybes looked))
            oracle f =
              (Monad.guard (Foldable.length faces > 1) *> [CardName.unwrap (Face.name f) <> Text.pack ":"])
                <> foldMap Text.lines (Face.oracleText f)
        pure $
          [describe naming view o]
            <> foldMap characteristicLines (ObjectView.characteristics o)
            <> foldMap (\f -> Text.pack "Face down. You may look at it:" : characteristicLines f) (ObjectView.face o)
            <> foldMap (\amount -> [Text.pack "Foretell cost: its mana cost reduced by " <> manaCost amount]) (ObjectView.foretellCostReduction o)
            <> ( do
                   Monad.guard (not (Map.null (ObjectView.counters o)))
                   [Text.pack "Counters: " <> Text.intercalate (Text.pack ", ") (fmap counted (Map.toList (ObjectView.counters o)))]
               )
            <> foldMap oracle faces

-- | CR 201.1 / 202.1 / 205.1 / 208.1: the name line with its mana cost, the type line, and
-- power and toughness, loyalty or defense; the subtypes in printed order
-- (Parun.Engine.Subtype.inPrintedOrder).
characteristicLines :: ProjectedCharacteristics.ProjectedCharacteristics -> [Text.Text]
characteristicLines c =
  let title = Monad.guard (not (Set.null (ProjectedCharacteristics.names c))) *> [PromptOffer.namesText (ProjectedCharacteristics.names c)]
      supertypes = fmap Oracle.Filter.supertypeWord (Set.toList (ProjectedCharacteristics.supertypes c))
      types = fmap Oracle.Filter.cardTypeWord (Set.toList (ProjectedCharacteristics.cardTypes c))
      subtypes = fmap Subtype.subtypeWord (Subtype.inPrintedOrder c)
      loyalty l = case l of
        Loyalty.Literal n -> Text.pack (show n)
        Loyalty.Variable -> Text.pack "X"
        Loyalty.Star -> Text.pack "*"
   in (Monad.guard (not (Foldable.null title) || Maybe.isJust (ProjectedCharacteristics.manaCost c)) *> [Text.unwords (title <> foldMap (pure . manaCost) (ProjectedCharacteristics.manaCost c))])
        <> [Text.unwords (supertypes <> types <> if Foldable.null subtypes then [] else Text.pack "\8212" : subtypes)]
        <> foldMap (\(p, t) -> [Text.pack (show p <> "/" <> show t)]) ((,) <$> ProjectedCharacteristics.power c <*> ProjectedCharacteristics.toughness c)
        <> foldMap (\l -> [Text.pack "Loyalty " <> loyalty l]) (ProjectedCharacteristics.loyalty c)
        <> foldMap (\d -> [Text.pack ("Defense " <> show (Defense.unwrap d))]) (ProjectedCharacteristics.defense c)

-- | CR 122.1: a counter's kind as a player says it, as Oracle text prints it
-- (Parun.Oracle.Cost.counterWord); a keyword counter by its keyword (CR
-- 122.1b), every one of which has a word.
counterName :: CounterKind.CounterKind Keyword.Keyword -> Text.Text
counterName = Maybe.fromMaybe Text.empty . Maybe.listToMaybe . Oracle.Cost.counterWord (Oracle.Keyword.keywordWord Text.empty)

-- | CR 107.4's symbols as the cost is printed.
manaCost :: ManaCost.ManaCost -> Text.Text
manaCost cost =
  let symbol s = Text.pack "{" <> inside s <> Text.pack "}"
      inside s = case s of
        ManaSymbol.Generic n -> Text.pack (show n)
        ManaSymbol.OfType t -> manaType t
        ManaSymbol.Hybrid h -> manaType (Hybrid.left h) <> Text.pack "/" <> manaType (Hybrid.right h)
        ManaSymbol.MonocoloredHybrid t -> Text.pack "2/" <> manaType t
        ManaSymbol.Phyrexian t -> manaType t <> Text.pack "/P"
        ManaSymbol.HybridPhyrexian h -> manaType (ManaType.Colored (HybridPhyrexian.left h)) <> Text.pack "/" <> manaType (ManaType.Colored (HybridPhyrexian.right h)) <> Text.pack "/P"
        ManaSymbol.FromSource quality -> Text.pack $ case quality of
          SourceQuality.Snow -> "S"
          SourceQuality.Legendary -> "L"
          SourceQuality.Rainbow -> "Z"
        ManaSymbol.Variable -> Text.pack "X"
        -- A confined X's mana, by the types it may actually be (CR 601.2h), or X where
        -- no mana may pay it.
        ManaSymbol.ConfinedX types -> if Set.null types then Text.pack "X" else Text.intercalate (Text.pack "/") (fmap manaType (Set.toList types))
        -- Never shown: only ever asked of a payment.
        ManaSymbol.Endless each -> inside each
   in case ManaCost.unwrap cost of
        [] -> Text.pack "{0}"
        symbols -> foldMap symbol symbols

-- | CR 107.4: a mana type's symbol letter.
manaType :: ManaType.ManaType -> Text.Text
manaType t = Text.pack $ case t of
  ManaType.Colored Color.White -> "W"
  ManaType.Colored Color.Blue -> "U"
  ManaType.Colored Color.Black -> "B"
  ManaType.Colored Color.Red -> "R"
  ManaType.Colored Color.Green -> "G"
  ManaType.Colored Color.Gold -> "Gold"
  ManaType.Colored Color.Pink -> "Pink"
  ManaType.Colorless -> "C"

-- | How much of each type a pool holds (CR 106.4), in WUBRG order and then
-- colorless. A unit's other facts (snow, a restriction) are not told apart.
manaTotals :: Mana.Mana -> [(ManaType.ManaType, Natural.Natural)]
manaTotals = Map.toAscList . Map.fromListWith (+) . fmap (\u -> (ManaUnit.manaType u, 1)) . Mana.unwrap

-- | Every object the view shows, by id.
objects :: PlayerView.PlayerView -> Map.Map ObjectId.ObjectId ObjectView.ObjectView
objects view =
  Map.fromList . fmap (\o -> (ObjectView.object o, o)) $
    PlayerView.battlefield view
      <> PlayerView.phasedOut view
      <> PlayerView.command view
      <> PlayerView.stack view
      <> Foldable.concat (PlayerView.parkedStacks view)
      <> Foldable.concatMap (\s -> SeatView.hand s <> SeatView.knownHand s <> SeatView.library s <> SeatView.graveyard s <> SeatView.exile s <> SeatView.ante s) (PlayerView.seats view)

-- | An object by id as the view shows it, or else as the last witnessed move,
-- look or reveal of it showed it: its characteristics then and no status, so
-- a card looked at in a library can be read. A snapshot names no owner, so
-- the viewer stands in, or with none the active player, which no reader of a
-- recalled object shows.
recalled :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe ObjectView.ObjectView
recalled view oid = case Map.lookup oid (objects view) of
  Just o -> Just o
  Nothing -> fmap (Engine.PlayerView.asLastSeen (Maybe.fromMaybe (PlayerView.active view) (PlayerView.viewer view)) oid) (Map.lookup oid (snapshots view))

-- | An object by id, named as the view shows it, or else as the last witnessed
-- move, look or reveal of it showed it, so one that has since left or is
-- hidden again still has a name.
named :: PlayerView.PlayerView -> ObjectId.ObjectId -> Text.Text
named view oid = Maybe.fromMaybe (Text.pack ("object " <> show (ObjectId.unwrap oid))) (knownName view oid)

-- | An object as a prompt lists it, told apart from others of its name: on
-- the battlefield or the stack, by its controller and its status (CR 108.4);
-- in a graveyard, exile or the ante, by its owner and that zone; elsewhere by
-- name.
choosable :: Naming.Naming -> PlayerView.PlayerView -> ObjectId.ObjectId -> Text.Text
choosable naming view oid =
  let whose = maybe Text.empty (\pid -> if Just pid == PlayerView.viewer view then Text.pack "Your " else player naming pid <> Text.pack "'s ")
   in case located view oid of
        Just (Zone.Battlefield, o) -> whose (ObjectView.controller o) <> describe naming view o
        Just (Zone.Stack, o) -> whose (ObjectView.controller o) <> describe naming view o <> Text.pack ", on the stack"
        Just (Zone.Graveyard, o) -> whose (Just (ObjectView.owner o)) <> describe naming view o <> Text.pack ", in a graveyard"
        Just (Zone.Exile, o) -> whose (Just (ObjectView.owner o)) <> describe naming view o <> Text.pack ", in exile"
        Just (Zone.Ante, o) -> whose (Just (ObjectView.owner o)) <> describe naming view o <> Text.pack ", in the ante"
        _ -> named view oid

-- | The seat an object is listed under: its controller on the battlefield or
-- the stack, else its owner (CR 108.4a).
seatOf :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe PlayerId.PlayerId
seatOf view oid = case located view oid of
  Just (z, o) | Foldable.elem z [Zone.Battlefield, Zone.Stack] -> ObjectView.controller o
  Just (_, o) -> Just (ObjectView.owner o)
  Nothing -> Nothing

-- | The zone the view shows an object in, and the object; not a card only
-- remembered in a hand (SeatView.knownHand), which no seat sees there now.
located :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe (Zone.Zone, ObjectView.ObjectView)
located view oid =
  Foldable.find ((== oid) . ObjectView.object . snd) $
    fmap ((,) Zone.Battlefield) (PlayerView.battlefield view)
      <> fmap ((,) Zone.Stack) (PlayerView.stack view <> Foldable.concat (PlayerView.parkedStacks view))
      <> fmap ((,) Zone.Command) (PlayerView.command view)
      <> Foldable.concatMap
        ( \s ->
            fmap ((,) Zone.Hand) (SeatView.hand s)
              <> fmap ((,) Zone.Library) (SeatView.library s)
              <> fmap ((,) Zone.Graveyard) (SeatView.graveyard s)
              <> fmap ((,) Zone.Exile) (SeatView.exile s)
              <> fmap ((,) Zone.Ante) (SeatView.ante s)
        )
        (PlayerView.seats view)

-- | A zone as an entry names it to its reader: a library, hand or graveyard
-- by its owner where the entry knows them (CR 400.3), else as
-- PromptOffer.zoneName does.
ownedZone :: Naming.Naming -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Zone.Zone -> Text.Text
ownedZone naming reader owner z = case (owner, z) of
  (Just p, Zone.Library) -> possessive naming reader p <> Text.pack " library"
  (Just p, Zone.Hand) -> possessive naming reader p <> Text.pack " hand"
  (Just p, Zone.Graveyard) -> possessive naming reader p <> Text.pack " graveyard"
  _ -> PromptOffer.zoneName z

-- | A seat as a sentence's object, to the sentence's reader: "you" for the
-- reader, else as `player` names it. The reader is the seat a sentence
-- addresses, if any: the web client's viewer; nobody for the line protocol.
objective :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Text.Text
objective naming reader pid = if reader == Just pid then Text.pack "you" else player naming pid

-- | A seat's, to the sentence's reader: "your", else "Player 1's".
possessive :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Text.Text
possessive naming reader pid = if reader == Just pid then Text.pack "your" else player naming pid <> Text.pack "'s"

-- | What a seat does, to the sentence's reader, the predicate given in the
-- third person: "Player 1 casts", or "You cast" for the reader.
acts :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> String -> Text.Text
acts naming reader pid predicate = subject naming reader pid <> Text.pack " " <> conjugated reader pid predicate

-- | A seat as a sentence's subject, to the sentence's reader: "You", else as
-- `player` names it.
subject :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Text.Text
subject naming reader pid = if reader == Just pid then Text.pack "You" else player naming pid

-- | A third-person predicate as said of the seat: its first word in the
-- second person for the reader ("has" as "have", "draws" as "draw").
conjugated :: Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> String -> Text.Text
conjugated reader pid predicate
  | reader == Just pid, (verb, rest) <- Text.break (== ' ') (Text.pack predicate), (word, punctuation) <- Text.span Char.isLetter verb = secondPerson word <> punctuation <> rest
  | otherwise = Text.pack predicate

-- | A third-person verb in the second person: "has" as "have", "draws" as
-- "draw".
secondPerson :: Text.Text -> Text.Text
secondPerson word
  | word == Text.pack "has" = Text.pack "have"
  | word == Text.pack "is" = Text.pack "are"
  | Just stem <- Text.stripSuffix (Text.pack "ies") word = stem <> Text.pack "y"
  | Just stem <- Text.stripSuffix (Text.pack "es") word, Foldable.any ((\z -> Text.isSuffixOf z stem) . Text.pack) ["ch", "sh", "ss", "x"] = stem
  | otherwise = Maybe.fromMaybe word (Text.stripSuffix (Text.pack "s") word)

-- | The seat's own, to the sentence's reader: "your", else "their".
their :: Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Text.Text
their reader pid = if reader == Just pid then Text.pack "your" else Text.pack "their"

-- | An object's name, if the view shows it or a witnessed move, look or
-- reveal of it did.
knownName :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe Text.Text
knownName view oid = case Map.lookup oid (objects view) of
  Just o -> Just (nameOf view o)
  Nothing -> fmap PromptOffer.snapshotName (Map.lookup oid (snapshots view))

-- | What each witnessed move, look (CR 701.20e) or reveal (CR 701.20a)
-- showed its object as, a move by either end's id, the latest winning: a
-- library card looked at keeps its name while the view hides it.
snapshots :: PlayerView.PlayerView -> Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics
snapshots view =
  Map.fromList
    ( do
        happened <- fmap LoggedEvent.event (witnessed view)
        case happened of
          GameEvent.Moved m -> fmap (\oid -> (oid, Moved.characteristics m)) (ZoneChange.departed (Moved.change m) : Foldable.toList (Moved.arrivals m))
          GameEvent.Looked l -> [(Looked.card l, Looked.characteristics l)]
          GameEvent.Revealed r -> [(Revealed.card r, Revealed.characteristics r)]
          _ -> []
    )

-- | The entries the view says the seat witnessed: the final turns' of the
-- games that ended into this one, last turn's and this turn's.
witnessed :: PlayerView.PlayerView -> [LoggedEvent.LoggedEvent]
witnessed view = foldMap (Foldable.toList . EndedGame.events) (PlayerView.endedGames view) <> PlayerView.witnessedLastTurn view <> PlayerView.witnessed view

-- | Witnessed entries as sentences to a reader (objective), each of
-- `runs` told as one.
events :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> [LoggedEvent.LoggedEvent] -> [Text.Text]
events naming reader view = Foldable.concatMap (sentences naming reader view) . runs naming reader view

-- | Witnessed entries as `kept` keeps them, a run of one player's draws,
-- looks or mana abilities (those paying for a spell, CR 601.2g) together, and
-- a run of objects leaving the game from one zone (CR 800.4a).
runs :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> [LoggedEvent.LoggedEvent] -> [[LoggedEvent.LoggedEvent]]
runs naming reader view =
  let -- The player and the predicate a run of their entries shares, or the zone
      -- a run of departures shares.
      runner logged = case LoggedEvent.event logged of
        GameEvent.Drew d -> Just (Right (Drew.player d, "draws"))
        GameEvent.Looked l -> Just (Right (Looked.player l, "looks at"))
        GameEvent.AbilityActivated a | isManaAbility a -> Just (Right (AbilityWasActivated.player a, "gets mana from"))
        GameEvent.LeftTheGame l | LeftTheGame.cause l /= GameExit.IntoPermanent -> Just (Left (LeftTheGame.from l))
        _ -> Nothing
   in List.groupBy (\a b -> Maybe.isJust (runner a) && runner a == runner b) . kept . filter (Maybe.isJust . event naming reader view)

-- | One of `runs` as sentences to a reader: a run of draws, looks or mana
-- abilities as one, anything else a sentence an entry.
sentences :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> [LoggedEvent.LoggedEvent] -> [Text.Text]
sentences naming reader view run =
  let together logged = case LoggedEvent.event logged of
        GameEvent.Drew d -> Just (Drew.player d, "draws", count (List.genericLength run) "card")
        GameEvent.Looked l -> Just (Looked.player l, "looks at", listing (Maybe.mapMaybe looked run))
        _ -> Nothing
      looked logged = case LoggedEvent.event logged of
        GameEvent.Looked l -> Just (PromptOffer.snapshotName (Looked.characteristics l))
        _ -> Nothing
      leftName logged = case LoggedEvent.event logged of
        GameEvent.LeftTheGame l -> knownName view (LeftTheGame.object l)
        _ -> Nothing
   in case run of
        _ | Just (pid, sources) <- manaRun view run -> [gotMana naming reader pid sources]
        first : _ : _
          | Just (pid, predicate, what) <- together first ->
              [acts naming reader pid predicate <> Text.pack " " <> what <> Text.pack "."]
          -- CR 800.4a: what left with a departed player, gone from the view, by the
          -- names the seat saw them by, else counted.
          | GameEvent.LeftTheGame l <- LoggedEvent.event first ->
              let departed = maybe (count (List.genericLength run) (departedNoun (LeftTheGame.from l))) listing (traverse leftName run)
               in [departed <> Text.pack " leave the game."]
        _ -> Foldable.concatMap (\logged -> foldMap (: announced naming reader view logged) (event naming reader view logged)) run

-- | Whose resolution a mark begins, to a reader: "Your Lightning Bolt", "Player
-- 2's Prodigal Sorcerer's ability", or by its kind where the seat can't name it.
resolution :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> Resolving.Resolving -> Text.Text
resolution naming reader view r =
  let whose = if reader == Just (Resolving.controller r) then Text.pack "Your " else player naming (Resolving.controller r) <> Text.pack "'s "
      ability = maybe (Text.pack "ability") (<> Text.pack "'s ability") (Monad.mplus (Resolving.source r >>= knownName view) (triggering view (Resolving.object r) >>= triggerSource view))
   in whose <> case Resolving.kind r of
        StackObjectKind.Spell -> Maybe.fromMaybe (Text.pack "spell") (knownName view (Resolving.object r))
        StackObjectKind.ActivatedAbility -> ability
        StackObjectKind.TriggeredAbility -> ability

-- | What became of a resolution or of combat damage that a heading over it
-- says, from the entries it logged, each once: what it countered (CR 701.6a),
-- that it did not resolve (CR 608.2a, 608.2b), or that damage was prevented (CR
-- 615.13), if only some of it.
outcomes :: PlayerView.PlayerView -> [LoggedEvent.LoggedEvent] -> [Text.Text]
outcomes view logs =
  let dealt = Foldable.any (\logged -> case LoggedEvent.event logged of GameEvent.DamageDealt _ -> True; _ -> False) logs
      outcome logged = case LoggedEvent.event logged of
        GameEvent.SpellCountered c -> Just (counteredName view c <> Text.pack " is countered")
        GameEvent.AbilityCountered c -> Just (counteredName view c <> Text.pack " is countered")
        GameEvent.DamagePrevented _ -> Just (Text.pack (if dealt then "some damage prevented" else "damage prevented"))
        GameEvent.Resolving r -> case Resolving.moment r of
          ResolutionMoment.Begins -> Nothing
          ResolutionMoment.NoLongerTrue -> Just (Text.pack "its condition is no longer true")
          ResolutionMoment.NoLegalTarget -> Just (Text.pack "no legal target")
          ResolutionMoment.Ends -> Nothing
        _ -> Nothing
   in ListUtils.nubOrd (Maybe.mapMaybe outcome logs)

-- | The name of the source of an ability that triggered, where the seat knows it.
triggerSource :: PlayerView.PlayerView -> AbilityTriggered.AbilityTriggered -> Maybe Text.Text
triggerSource view t = case AbilityTriggered.source t of
  TriggerSource.OfObject source -> sourceName view (Just source) (AbilityTriggered.audience t >>= TriggerAudience.name)
  TriggerSource.Sourceless -> Nothing

-- | The witnessed record of the ability of this id on the stack triggering.
triggering :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe AbilityTriggered.AbilityTriggered
triggering view oid = Maybe.listToMaybe $ do
  GameEvent.AbilityTriggered t <- fmap LoggedEvent.event (witnessed view)
  Monad.guard (AbilityTriggered.stackObject t == Just oid)
  pure t

-- | What was countered (CR 701.6a): a spell by its name, an ability, gone from
-- the stack, by its source's.
counteredName :: PlayerView.PlayerView -> Countering.Countering -> Text.Text
counteredName view c =
  let ability = Countering.countered c
      sourceOf logged = case LoggedEvent.event logged of
        GameEvent.AbilityTriggered t | AbilityTriggered.stackObject t == Just ability, TriggerSource.OfObject source <- AbilityTriggered.source t -> Just (Maybe.fromMaybe (named view source) (triggerSource view t) <> Text.pack "'s ability")
        GameEvent.AbilityActivated a | AbilityWasActivated.ability a == Just ability -> Just (named view (AbilityWasActivated.source a) <> Text.pack "'s ability")
        GameEvent.AbilityPutOntoStack p | AbilityPutOntoStack.ability p == ability, AbilityPutOntoStack.concealed p, Maybe.isNothing (triggering view ability) -> Just (Text.pack "a hidden ability")
        _ -> Nothing
   in case Maybe.mapMaybe sourceOf (witnessed view) of
        said : _ -> said
        [] -> named view ability

-- | What left the game from a zone is called, unnamed: a permanent from the
-- battlefield (CR 110.1), else a card (CR 730.4a).
departedNoun :: Zone.Zone -> String
departedNoun zone = if zone == Zone.Battlefield then "permanent" else "card"

-- | A cast spell's (CR 601.2c) or activated ability's (CR 602.2b) targets, to
-- a reader, a sentence each in the order announced: told after its cast or
-- activation, logged once the spell becomes cast (CR 601.2i).
announced :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> LoggedEvent.LoggedEvent -> [Text.Text]
announced naming reader view logged =
  let toldOf oid what =
        do
          GameEvent.BecameTarget b <- fmap LoggedEvent.event (witnessed view)
          Monad.guard (BecameTarget.source b == oid)
          Monad.guard (BecameTarget.kind b /= StackObjectKind.TriggeredAbility)
          pure (Text.unwords [what, Text.pack "targets", recipientTo naming reader view (BecameTarget.targeted b)] <> Text.pack ".")
   in case LoggedEvent.event logged of
        GameEvent.SpellCast c -> toldOf (SpellWasCast.spell c) (PromptOffer.snapshotName (SpellWasCast.characteristics c))
        GameEvent.AbilityActivated a
          | Just ability <- AbilityWasActivated.ability a -> toldOf ability (named view (AbilityWasActivated.source a) <> Text.pack "'s ability")
        _ -> []

-- | A run of one player's mana abilities (CR 605.1a): the player and the
-- names of the abilities' sources.
manaRun :: PlayerView.PlayerView -> [LoggedEvent.LoggedEvent] -> Maybe (PlayerId.PlayerId, [Text.Text])
manaRun view run =
  let activation logged = case LoggedEvent.event logged of
        GameEvent.AbilityActivated a | isManaAbility a -> Just (AbilityWasActivated.player a, named view (AbilityWasActivated.source a))
        _ -> Nothing
   in do
        activations <- traverse activation run
        (pid, rest) <- List.uncons (fmap fst activations)
        if Foldable.all (== pid) rest then Just (pid, fmap snd activations) else Nothing

-- | A player getting mana from these sources (manaRun), to a reader.
gotMana :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> [Text.Text] -> Text.Text
gotMana naming reader pid sources = acts naming reader pid "gets mana from" <> Text.pack " " <> listing sources <> Text.pack "."

-- | The entries a log tells, less those another entry beside them already tells
-- or no seat acts on: a search's looks (CR 701.23a), told by the search; a
-- drawn card's move to a hand the seat sees, told by the draw (CR 121.1); life
-- lost to damage (CR 120.3a), told by the damage; and the crime committed (CR
-- 700.13) and mana spent on spells (CR 700.14).
kept :: [LoggedEvent.LoggedEvent] -> [LoggedEvent.LoggedEvent]
kept =
  let -- The player whose search the looks that follow are part of, and the
      -- damage each player was just dealt that no life lost has told yet.
      go searcher dealt entries = case entries of
        [] -> []
        logged : rest -> case LoggedEvent.event logged of
          GameEvent.Expended _ -> go searcher dealt rest
          GameEvent.CostAnswered _ -> go searcher dealt rest
          GameEvent.CommittedCrime _ -> go searcher dealt rest
          GameEvent.Looked l | searcher == Just (Looked.player l) -> go searcher dealt rest
          GameEvent.Moved m
            | ZoneChange.from (Moved.change m) == Zone.Library,
              ZoneChange.to (Moved.change m) == Zone.Hand,
              next : _ <- rest,
              GameEvent.Drew d <- LoggedEvent.event next,
              fmap ObjectSnapshot.owner (Moved.arrived m) == Just (Drew.player d) ->
                go searcher dealt rest
          GameEvent.LifeLost l
            | Just n <- Map.lookup (LifeChange.player l) dealt,
              n >= LifeChange.amount l ->
                go Nothing (Map.insert (LifeChange.player l) (n - LifeChange.amount l) dealt) rest
          GameEvent.DamageDealt d
            | Recipient.ToPlayer pid <- DamageEvent.target d -> logged : go Nothing (Map.insertWith (+) pid (DamageEvent.amount d) dealt) rest
            | otherwise -> logged : go Nothing dealt rest
          GameEvent.PlayerActed a | PlayerActed.action a == PlayerAction.SearchLibrary -> logged : go (Just (PlayerActed.player a)) Map.empty rest
          _ -> logged : go Nothing Map.empty rest
   in go Nothing Map.empty

-- | A witnessed entry as a sentence naming its cards, players and amounts, or
-- nothing for the bookkeeping a seat can read off the board (a step, a tap,
-- mana) or another entry already tells (a die roll, a spell's move
-- to the stack, a land play's, discard's or mill's move, a block's
-- per-attacker records, a mana ability's tap and mana, told by its
-- activation); to a reader, as objective says.
event :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> LoggedEvent.LoggedEvent -> Maybe Text.Text
event naming reader view logged =
  let name = named view
      -- The source of an ability that triggered.
      borne source t = Maybe.fromMaybe (name source) (triggerSource view t)
      -- A triggered ability on the stack by its source, which outlasts it.
      triggeredBy oid = maybe (name oid) (<> Text.pack "'s ability") (triggering view oid >>= triggerSource view)
      said parts = Just (Text.unwords parts <> Text.pack ".")
      lower :: (Show x) => x -> Text.Text
      lower = Text.toLower . Text.pack . show
      -- CR 608.2d: what an announced choice chose.
      announcement choice = case choice of
        AnnouncedChoice.MkColors colors -> listing (fmap Oracle.Filter.color (Set.toList colors))
        AnnouncedChoice.MkColorless -> Text.pack "colorless"
        AnnouncedChoice.MkSubtype subtype -> Subtype.subtypeWord subtype
        AnnouncedChoice.MkCardType cardType -> Oracle.Filter.cardType Oracle.Filter.Singular cardType
        AnnouncedChoice.MkKeyword keyword -> foldMap Text.toLower (Maybe.listToMaybe (Oracle.Keyword.printed (Text.pack "this creature") keyword))
        AnnouncedChoice.MkCounterKind kind -> counterName kind <> Text.pack " counters"
        AnnouncedChoice.MkNumber n -> Text.pack (show n)
        AnnouncedChoice.MkParity parity -> lower parity
        AnnouncedChoice.MkWord word -> word
        AnnouncedChoice.MkName named' -> CardName.unwrap named'
        AnnouncedChoice.MkCard card -> name card
        AnnouncedChoice.MkPlayer pid -> objective naming reader pid
        AnnouncedChoice.MkGuess GuessAnswer.Holds -> Text.pack "yes"
        AnnouncedChoice.MkGuess GuessAnswer.DoesNotHold -> Text.pack "no"
        AnnouncedChoice.MkNumberGuess n -> Text.pack (show n)
      less a b = if a > b then a - b else 0
      by actors one many object =
        let names = fmap name (Set.toList actors)
         in said [listing names, Text.pack (if Foldable.length names == 1 then one else many), name object]
      ballot b =
        acts naming reader (Ballot.voter b) "votes for" <> Text.pack " " <> case Ballot.choice b of
          BallotChoice.ForObject o -> PromptOffer.snapshotName (ObjectSnapshot.characteristics o)
          BallotChoice.ForWord w -> SlotName.unwrap w
          BallotChoice.ForPlayer pid
            | pid == Ballot.voter b && reader == Just pid -> Text.pack "yourself"
            | otherwise -> objective naming reader pid
      attacked target = case target of
        AttackTarget.OfPlayer pid -> objective naming reader pid
        AttackTarget.OfPlaneswalker oid -> name oid
        AttackTarget.OfBattle oid -> name oid
      recipient = recipientTo naming reader view
   in case LoggedEvent.event logged of
        GameEvent.SpellCast c -> said [acts naming reader (SpellWasCast.player c) "casts", PromptOffer.snapshotName (SpellWasCast.characteristics c)]
        GameEvent.AbilityActivated a
          | isManaAbility a -> said [acts naming reader (AbilityWasActivated.player a) "gets mana from", name (AbilityWasActivated.source a)]
          | otherwise -> said [acts naming reader (AbilityWasActivated.player a) "activates", name (AbilityWasActivated.source a) <> Text.pack "'s ability"]
        GameEvent.LandPlayed l -> said [acts naming reader (LandPlayed.player l) "plays", name (LandPlayed.land l)]
        GameEvent.AttackerDeclared a -> said [name (AttackerDeclared.attacker a), Text.pack "attacks", attacked (AttackerDeclared.target a)]
        GameEvent.BecameBlocking b -> said [name (BecameBlocking.blocker b), Text.pack "blocks", name (BecameBlocking.attacker b)]
        GameEvent.DamageDealt d -> said [name (DamageEvent.source d), Text.pack "deals", Text.pack (show (DamageEvent.amount d)), Text.pack "damage to", recipient (DamageEvent.target d)]
        GameEvent.LifeLost l -> said [acts naming reader (LifeChange.player l) "loses", Text.pack (show (LifeChange.amount l)), Text.pack "life"]
        GameEvent.LifeGained l -> said [acts naming reader (LifeChange.player l) "gains", Text.pack (show (LifeChange.amount l)), Text.pack "life"]
        GameEvent.Moved m ->
          let -- CR 400.3: a library, hand or graveyard a card is in is its owner's.
              owner = Monad.mplus (fmap ObjectSnapshot.owner (Moved.arrived m)) (fmap (ObjectView.owner . snd) (located view (ZoneChange.object (Moved.change m))))
              zoneOf = ownedZone naming reader owner
              from = ZoneChange.from (Moved.change m)
              to = ZoneChange.to (Moved.change m)
           in if Foldable.any (\y -> Set.member y (told view)) (Moved.arrivals m)
                -- CR 601.2a: a spell's move to the stack begins its cast, which the
                -- SpellCast entry tells once the cast is complete.
                || to == Zone.Stack
                then Nothing
                -- CR 111.1: a token's creation is logged as a move from the battlefield
                -- to it.
                else
                  if from == Zone.Battlefield && to == Zone.Battlefield
                    then said [PromptOffer.snapshotName (Moved.characteristics m), Text.pack "is created"]
                    else
                      -- Event.Record.recordMintedArrival's: it left no zone.
                      if ZoneChange.departed (Moved.change m) == ZoneChange.object (Moved.change m)
                        then said [PromptOffer.snapshotName (Moved.characteristics m), Text.pack "is put into", zoneOf to]
                        else
                          if to == Zone.Graveyard
                            then said [PromptOffer.snapshotName (Moved.characteristics m), Text.pack "is put into", zoneOf to, Text.pack "from", zoneOf from]
                            else said [PromptOffer.snapshotName (Moved.characteristics m), Text.pack "moves from", zoneOf from, Text.pack "to", zoneOf to]
        GameEvent.Discarded d -> said [acts naming reader (Discarded.player d) "discards", name (Discarded.card d)]
        GameEvent.Milled m -> said [acts naming reader (Milled.player m) "mills", Text.intercalate (Text.pack ", ") (fmap name (Foldable.toList (Milled.cards m)))]
        GameEvent.Drew d -> said [acts naming reader (Drew.player d) "draws a card"]
        GameEvent.Revealed r -> said [acts naming reader (Revealed.player r) "reveals", PromptOffer.snapshotName (Revealed.characteristics r)]
        GameEvent.Looked l -> said [acts naming reader (Looked.player l) "looks at", PromptOffer.snapshotName (Looked.characteristics l)]
        GameEvent.SpellCountered c -> said [counteredName view c, Text.pack "is countered"]
        GameEvent.MulliganDeclared d -> case MulliganDeclared.decision d of
          MulliganDecision.Keep -> said [acts naming reader (MulliganDeclared.player d) "keeps"]
          MulliganDecision.Mulligan -> said [acts naming reader (MulliganDeclared.player d) "mulligans, bottoming", count (MulliganDeclared.bottomCount d) "card"]
        GameEvent.PickedToChooseStarter pid -> said [acts naming reader pid "is picked at random to choose who plays first"]
        GameEvent.StartingPlayerDetermined pid -> said [acts naming reader pid "plays first"]
        GameEvent.StepBegan {} -> Nothing
        -- A placed trigger is told by its AbilityTriggered line, targets and
        -- all, unless the seat is not shown that.
        GameEvent.AbilityPutOntoStack p
          | AbilityPutOntoStack.concealed p,
            Maybe.isNothing (triggering view (AbilityPutOntoStack.ability p)) ->
              said [acts naming reader (AbilityPutOntoStack.controller p) "puts", Text.pack "a hidden ability on the stack"]
          | otherwise -> Nothing
        GameEvent.GameBegan -> Nothing
        GameEvent.CardArrived {} -> Nothing
        GameEvent.KeptDrawUnrevealed {} -> Nothing
        GameEvent.AttackersDeclared {} -> Nothing
        GameEvent.BandDeclared {} -> Nothing
        GameEvent.BecameAttacked {} -> Nothing
        GameEvent.AttackerBlocked {} -> Nothing
        GameEvent.AttackerUnblocked {} -> Nothing
        GameEvent.BlocksDeclared {} -> Nothing
        GameEvent.BecameTapped {} -> Nothing
        GameEvent.TappedToPay {} -> Nothing
        GameEvent.BecameUntapped {} -> Nothing
        GameEvent.TappedForMana {} -> Nothing
        GameEvent.ManaAdded {} -> Nothing
        GameEvent.ManaAbilityResolved {} -> Nothing
        -- CR 603.3: a triggered ability put on the stack, with what it says; a
        -- sourceless one (TriggerSource.Sourceless) is told by what it does.
        GameEvent.AbilityTriggered t
          | TriggerSource.OfObject source <- AbilityTriggered.source t,
            Just _ <- AbilityTriggered.stackObject t ->
              Just $ case stackedText view (Just source) (Just (borne source t)) (StackedAbility.Triggered (AbilityTriggered.ability t)) of
                Just text -> borne source t <> Text.pack "'s ability triggers: \"" <> text <> Text.pack "\""
                Nothing -> borne source t <> Text.pack "'s ability triggers."
          | otherwise -> Nothing
        GameEvent.ActivatedAbilityResolved {} -> Nothing
        GameEvent.TriggeredAbilityResolved {} -> Nothing
        GameEvent.TriggeredAbilityFinished _ -> Nothing
        GameEvent.Resolving _ -> Nothing
        -- CR 603.3d: a triggered ability's targets, chosen as it is put on the
        -- stack, which no other entry tells; a spell's and an activated ability's
        -- are told after its cast or activation (announced).
        GameEvent.BecameTarget b
          | BecameTarget.kind b == StackObjectKind.TriggeredAbility -> said [triggeredBy (BecameTarget.source b), Text.pack "targets", recipient (BecameTarget.targeted b)]
          | otherwise -> Nothing
        GameEvent.PermanentActed {} -> Nothing
        GameEvent.PlayerActed a -> playerActed naming reader (PlayerActed.player a) (PlayerActed.action a)
        GameEvent.CountedAct d -> case CountedAct.action d of
          PlayerAction.Discover -> said [acts naming reader (CountedAct.player d) "discovers", Text.pack (show (CountedAct.value d))]
          PlayerAction.ScryToBottom -> said [acts naming reader (CountedAct.player d) "puts", Text.pack (show (CountedAct.value d)), Text.pack "scried cards on the bottom"]
          PlayerAction.Conjure -> said [acts naming reader (CountedAct.player d) "conjures", if CountedAct.value d == 1 then Text.pack "a card" else Text.pack (show (CountedAct.value d)) <> Text.pack " cards"]
          action -> playerActed naming reader (CountedAct.player d) action
        -- CR 702.26b / 702.26n: a phased-out card's arrival in exile, which no seat sees.
        GameEvent.ArrivedUnseen {} -> Nothing
        GameEvent.DamagePrevented p ->
          said
            [ Text.intercalate
                (Text.pack " and ")
                ( do
                    (source, toward) <- Map.toList (DamagePrevented.amounts p)
                    (r, n) <- Map.toList toward
                    pure (Text.pack (show n <> " damage ") <> name source <> Text.pack " would deal to " <> recipient r)
                ),
              Text.pack "is prevented"
            ]
        GameEvent.Regenerated r -> said [name (Regenerated.permanent r), Text.pack "regenerates"]
        GameEvent.SpellCopied c -> said [acts naming reader (SpellWasCopied.player c) "copies", name (SpellWasCopied.copy c)]
        GameEvent.BecameMonarch (Crowned.MkCrowned crown pid) -> said [acts naming reader pid (case crown of Crown.Monarch -> "becomes the monarch"; Crown.HeadChef -> "becomes the head chef")]
        GameEvent.TookInitiative pid -> said [acts naming reader pid "takes the initiative"]
        GameEvent.Voted v -> said [ballot (Voted.ballot v)]
        -- An open vote's ballots are each told as they are cast.
        GameEvent.VoteFinished v
          | VoteFinished.secret v -> said [Text.pack "The votes are revealed:", listing (fmap ballot (Foldable.toList (VoteFinished.ballots v)))]
          | otherwise -> Nothing
        GameEvent.ChoseSecretly c -> said [subject naming reader (SecretChoice.player (ChoseSecretly.choice c)), Text.pack "secretly", conjugated reader (SecretChoice.player (ChoseSecretly.choice c)) "chooses", announcement (SecretChoice.choice (ChoseSecretly.choice c))]
        GameEvent.ChoiceRevealed c -> said [acts naming reader (SecretChoice.player c) "reveals the chosen", announcement (SecretChoice.choice c)]
        GameEvent.Announced a ->
          let verb = case Announced.choice a of
                AnnouncedChoice.MkGuess {} -> "guesses"
                AnnouncedChoice.MkNumberGuess {} -> "guesses"
                _ -> "chooses"
           in said [acts naming reader (Announced.player a) verb, announcement (Announced.choice a), Text.pack "for", name (Announced.object a)]
        GameEvent.AbilityCountered c -> said [counteredName view c, Text.pack "is countered"]
        GameEvent.CountersPut c -> said [acts naming reader (CountersPlaced.putter c) "puts", counters (less (CountersPlaced.after c) (CountersPlaced.before c)) (CountersPlaced.kind c), Text.pack "on", name (CountersPlaced.object c)]
        GameEvent.PlayerCountersPut c -> said [acts naming reader (PlayerCountersPlaced.putter c) "puts", count (less (PlayerCountersPlaced.after c) (PlayerCountersPlaced.before c)) (Char.toLower <$> show (PlayerCountersPlaced.kind c) <> " counter"), Text.pack "on", if PlayerCountersPlaced.player c == PlayerCountersPlaced.putter c && reader == Just (PlayerCountersPlaced.putter c) then Text.pack "yourself" else objective naming reader (PlayerCountersPlaced.player c)]
        GameEvent.PlayerCountersRemoved c -> said [acts naming reader (PlayerCountersRemoved.player c) "loses", count (PlayerCountersRemoved.amount c) (Char.toLower <$> show (PlayerCountersRemoved.kind c) <> " counter")]
        GameEvent.CountersRemoved c ->
          let n = less (CounterChange.before c) (CounterChange.after c)
           in said [counters n (CounterChange.kind c), Text.pack (if n == 1 then "is removed from" else "are removed from"), name (CounterChange.object c)]
        GameEvent.HalfUnlocked h -> said [acts naming reader (HalfUnlocked.actor h) "unlocks", CardName.unwrap (HalfUnlocked.name h)]
        GameEvent.TurnedFaceUp t -> said [name (TurnedFaceUp.object t), Text.pack "is turned face up"]
        GameEvent.Transformed t -> said [name (Transformed.object t), Text.pack "transforms"]
        GameEvent.BecameDesignated d -> said [name (BecameDesignated.object d), designation (BecameDesignated.designation d)]
        GameEvent.Mentored m -> said [name (Mentored.mentor m), Text.pack "mentors", name (Mentored.mentored m)]
        GameEvent.Exploited e -> said [name (Exploited.exploiter e), Text.pack "exploits", name (Exploited.exploited e)]
        GameEvent.Convoked c -> by (Convoking.convokedBy c) "convokes" "convoke" (Convoking.spell c)
        GameEvent.BecameCrewed c -> said [name (Crewing.vehicle c), Text.pack "becomes crewed"]
        GameEvent.TappedForKeyword t ->
          let verb = case TappedForKeyword.keyword t of
                TapKeyword.Crew -> "crews"
                TapKeyword.Saddle -> "saddles"
                TapKeyword.Station -> "stations"
           in said [name (TappedForKeyword.creature t), Text.pack verb, name (TappedForKeyword.permanent t)]
        GameEvent.Enlisted e -> said [name (Enlisted.enlister e), Text.pack "enlists", name (Enlisted.enlisted e)]
        GameEvent.PermanentSacrificed p -> said [acts naming reader (PermanentWasSacrificed.player p) "sacrifices", name (PermanentWasSacrificed.permanent p)]
        GameEvent.ControlChanged c -> said [acts naming reader (ControlChanged.after c) "gains control of", name (ControlChanged.object c)]
        GameEvent.VentureMarkerEntered v -> said [acts naming reader (VentureMarkerEntered.player v) "moves", their reader (VentureMarkerEntered.player v), Text.pack "venture marker in", name (VentureMarkerEntered.dungeon v)]
        GameEvent.BecameAttached a -> said [name (BecameAttached.attachment a), Text.pack "becomes attached to", recipient (BecameAttached.host a)]
        GameEvent.BecameUnattached a -> said [name (BecameUnattached.attachment a), Text.pack "becomes unattached from", recipient (BecameUnattached.host a)]
        GameEvent.LeftTheGame l -> said [Maybe.fromMaybe (Text.pack ("A " <> departedNoun (LeftTheGame.from l))) (knownName view (LeftTheGame.object l)), Text.pack (if LeftTheGame.cause l == GameExit.IntoPermanent then "becomes part of a permanent" else "leaves the game")]
        GameEvent.LostTheGame pid -> said [acts naming reader pid "loses the game"]
        GameEvent.ManifestedDread d -> said [acts naming reader (ManifestedDread.player d) "manifests dread"]
        GameEvent.Instructed d ->
          let did predicate = said [maybe (Text.pack ("A player " <> predicate)) (\who -> acts naming reader who predicate) (Instructed.player d), name (Instructed.object d)]
           in case Instructed.act d of
                InstructedAct.FaceDilemma -> did "faces a dilemma over"
                InstructedAct.GroupIntoPile -> did "makes a pile for"
                -- The guess is said as it is announced.
                InstructedAct.Guess -> Nothing
        GameEvent.CommittedCrime c -> said [acts naming reader (CommittedCrime.player c) "commits a crime with", name (CommittedCrime.object c)]
        GameEvent.Expended e -> said [acts naming reader (Expended.player e) "has spent", Text.pack (show (Expended.after e)), Text.pack "mana on spells this turn"]
        GameEvent.CostAnswered a -> case CostAnswered.answer a of
          CostAnswer.Paid n -> said [acts naming reader (CostAnswered.payer a) "has paid a tax of", Text.pack (show n), Text.pack "mana"]
          CostAnswer.Declined _ -> said [acts naming reader (CostAnswered.payer a) "does not pay"]
        -- A roll is told by its result; its natural results beside it are not.
        GameEvent.DieResultSettled r -> case DieResult.reading r of
          RollReading.FinalResult -> said [acts naming reader (DieResult.roller r) "rolls", Text.pack (show (DieResult.result r))]
          RollReading.NaturalResult -> Nothing
          RollReading.ReplacedResult -> Nothing
        GameEvent.RolledToVisit v -> let r = VisitRoll.rolled v in said [acts naming reader (DieResult.roller r) "rolls", Text.pack (show (DieResult.result r)), Text.pack "to visit", their reader (DieResult.roller r), Text.pack "Attractions"]
        GameEvent.PlanarDieRolled r -> case PlanarDieRolled.face r of
          Just f -> said [acts naming reader (PlanarDieRolled.roller r) "rolls", planarFace f, Text.pack "on the planar die"]
          Nothing -> said [acts naming reader (PlanarDieRolled.roller r) "rerolls", Text.pack "the planar die"]
        GameEvent.TurnedUpOffDeck t -> said [acts naming reader (TurnedUpOffDeck.player t) "turns up", name (TurnedUpOffDeck.card t), Text.pack "from", their reader (TurnedUpOffDeck.player t), sideDeck (TurnedUpOffDeck.deck t)]
        GameEvent.ChaosEnsued _ -> said [Text.pack "Chaos ensues"]
        GameEvent.DaytimeChanged Daytime.Day -> said [Text.pack "Night becomes day"]
        GameEvent.DaytimeChanged Daytime.Night -> said [Text.pack "Day becomes night"]
        GameEvent.ClassLevelSet c -> said [name (ClassLevelChange.object c), Text.pack "becomes level", Text.pack (show (ClassLevel.unwrap (ClassLevelChange.after c)))]
        GameEvent.TrackerChanged c ->
          let at = case TrackerChange.place c of
                TrackerPlace.Numbered n -> Text.pack (show n)
                TrackerPlace.Worded word -> word
                TrackerPlace.OfPlayer p -> player naming p
           in said [Text.pack "The tracker on", name (TrackerChange.object c), Text.pack "goes from", Text.pack (show (TrackerChange.before c)), Text.pack "to", Text.pack (show (TrackerChange.after c)), Text.pack "for", at]
        GameEvent.Plotted oid -> said [name oid, Text.pack "becomes plotted"]
        GameEvent.CoinFlipped c ->
          said
            ( [acts naming reader (CoinFlipped.flipper c) "flips a coin"]
                <> foldMap (\won -> [Text.pack "and", conjugated reader (CoinFlipped.flipper c) (if won then "wins the flip" else "loses the flip")]) (CoinFlipped.won c)
            )
        GameEvent.StickerPut p -> said [acts naming reader (StickerPut.placer p) "puts", sticker (StickerPut.kind p), Text.pack "on", maybe (Text.pack "an object from outside the game") name (StickerPut.object p)]

-- | A player or object a damage event, an attachment or a target names, to
-- a reader, as objective says.
recipientTo :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerView.PlayerView -> Recipient.Recipient -> Text.Text
recipientTo naming reader view r = case r of
  Recipient.ToPlayer pid -> objective naming reader pid
  _ -> recipientName naming view r

-- | Whether an activation is of a mana ability (CR 605.1a).
isManaAbility :: AbilityWasActivated.AbilityWasActivated -> Bool
isManaAbility a = AbilityFacts.kind (AbilityWasActivated.facts a) == AbilityKind.ManaAbility

-- | A player or object a damage event, an attachment or a target names.
recipientName :: Naming.Naming -> PlayerView.PlayerView -> Recipient.Recipient -> Text.Text
recipientName naming view r = case r of
  Recipient.ToPlayer pid -> player naming pid
  Recipient.ToCreature oid -> named view oid
  Recipient.ToPlaneswalker oid -> named view oid
  Recipient.ToBattle oid -> named view oid
  Recipient.ToObject oid -> named view oid
  -- Drawn from before it is anything's target (CR 406.4), so a prompt alone
  -- offers one, named by Parun.Play.Offer.targetName.
  Recipient.ToPile _ -> Text.pack "a face-down pile"
  Recipient.ToTracker tracker -> trackerName naming tracker

-- | A gameplay tracker, as a target or an offer names it.
trackerName :: Naming.Naming -> Tracker.Tracker -> Text.Text
trackerName naming tracker = case tracker of
  Tracker.Sole (SoleDesignation.Crown Crown.Monarch) -> Text.pack "the monarchy"
  Tracker.Sole (SoleDesignation.Crown Crown.HeadChef) -> Text.pack "the head chef"
  Tracker.Sole SoleDesignation.Initiative -> Text.pack "the initiative"
  Tracker.CitysBlessing pid -> Text.pack "the city's blessing of " <> player naming pid
  Tracker.DayAndNight -> Text.pack "day and night"

-- | CR 406.4: a pile of face-down exiled cards, by its number
-- (ObjectView.faceDownPile).
faceDownPile :: Natural.Natural -> Text.Text
faceDownPile n = Text.pack ("face-down pile " <> show n)

-- | A player action as a sentence, or nothing for one another entry tells: a
-- die roll (CR 706.1), by its DieResultSettled or PlanarDieRolled, a planeswalk
-- (CR 901.11), by its TurnedUpOffDeck, a coin flip (CR 705.1), by its
-- CoinFlipped, a discard at random (CR 701.9b), by its Discarded, and card
-- advantage, by what the spell did.
playerActed :: Naming.Naming -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerAction.PlayerAction -> Maybe Text.Text
playerActed naming reader pid action =
  let does predicate = Just (acts naming reader pid predicate <> Text.pack ".")
   in case action of
        PlayerAction.Scry -> does "scries"
        PlayerAction.Surveil -> does "surveils"
        PlayerAction.Proliferate -> does "proliferates"
        PlayerAction.RollDice -> Nothing
        PlayerAction.OpenAttraction -> does "opens an Attraction"
        PlayerAction.ClaimPrize -> does "claims the prize"
        PlayerAction.TemptedByRing -> does "is tempted by the Ring"
        PlayerAction.Blight -> does "blights"
        PlayerAction.Forage -> does "forages"
        PlayerAction.Foretell -> does "foretells a card"
        PlayerAction.CollectEvidence -> does "collects evidence"
        PlayerAction.GiveGift -> does "gives a gift"
        PlayerAction.Earthbend -> does "earthbends"
        PlayerAction.Waterbend -> does "waterbends"
        PlayerAction.Airbend -> does "airbends"
        PlayerAction.Firebend -> does "firebends"
        PlayerAction.CompleteDungeon -> does "completes a dungeon"
        -- Logged under the library's owner, who need not be the shuffler.
        PlayerAction.Shuffle -> Just (if reader == Just pid then Text.pack "Your library is shuffled." else player naming pid <> Text.pack "'s library is shuffled.")
        PlayerAction.SearchLibrary -> Just (acts naming reader pid "searches" <> Text.pack " " <> their reader pid <> Text.pack " library.")
        PlayerAction.Discover -> does "discovers"
        PlayerAction.ScryToBottom -> does "puts scried cards on the bottom"
        PlayerAction.Investigate -> does "investigates"
        PlayerAction.Clash -> does "clashes"
        PlayerAction.WinClash -> does "wins the clash"
        PlayerAction.Planeswalk -> Nothing
        PlayerAction.FlipCoin -> Nothing
        PlayerAction.DiscardAtRandom -> Nothing
        PlayerAction.SelectTargetAtRandom -> does "selects targets at random"
        PlayerAction.ChooseModeAtRandom -> does "chooses modes at random"
        PlayerAction.Conjure -> does "conjures"
        PlayerAction.Seek -> does "seeks"
        PlayerAction.LoseUnspentMana -> does "loses unspent mana"
        PlayerAction.GainCardAdvantage -> Nothing
        PlayerAction.Donate -> does "donates a permanent"

-- | The objects whose arrival another witnessed entry already tells: a spell
-- cast, a land played, a card discarded or milled. Only the move that made
-- one is told; a later move of it is not.
told :: PlayerView.PlayerView -> Set.Set ObjectId.ObjectId
told view =
  let telling e = case e of
        GameEvent.SpellCast c -> [SpellWasCast.spell c]
        GameEvent.LandPlayed l -> [LandPlayed.land l]
        GameEvent.Discarded d -> [Discarded.card d]
        GameEvent.Milled m -> Foldable.toList (Milled.cards m)
        _ -> []
   in Set.fromList . Foldable.concatMap (telling . LoggedEvent.event) $ witnessed view

-- | "1 +1/+1 counter", "2 stun counters".
counters :: Natural.Natural -> CounterKind.CounterKind Keyword.Keyword -> Text.Text
counters n kind = Text.pack (show n) <> Text.pack " " <> counterName kind <> Text.pack (if n == 1 then " counter" else " counters")

-- | Names joined as a list: "A", "A and B", "A, B and C".
listing :: [Text.Text] -> Text.Text
listing names = case reverse names of
  [] -> Text.empty
  [only] -> only
  final : rest -> Text.intercalate (Text.pack ", ") (reverse rest) <> Text.pack " and " <> final

-- | Why the viewer's last action was reversed (CR 734.1), naming the creatures
-- a requirement of their own says attack or block that a declaration left out.
undoing :: Naming.Naming -> PlayerView.PlayerView -> Undoing.Undoing -> Text.Text
undoing naming view why = case why of
  Undoing.IllegalProposal -> Text.pack "Your last spell or ability was reversed: a choice announced for it made it illegal."
  Undoing.UnpaidCost -> Text.pack "Your last action was reversed: its cost was not paid."
  Undoing.IllegalDeclaration out ->
    Text.pack "Your last combat declaration was reversed: it broke a restriction or requirement." <> foldMap (Text.pack " " <>) (mustJoin naming view (LeftOut.declaration out) (Set.toList (LeftOut.creatures out)))
  Undoing.RepeatedLoop -> Text.pack "Your last action was reversed: it repeated a choice the loop had already made."

-- | That these creatures must attack or block if able (CR 508.1d, 509.1c),
-- one sentence; Nothing for none.
mustJoin :: Naming.Naming -> PlayerView.PlayerView -> CombatDeclaration.CombatDeclaration -> [ObjectId.ObjectId] -> Maybe Text.Text
mustJoin naming view declaration creatures =
  let lowered t = maybe t (Text.pack "your " <>) (Text.stripPrefix (Text.pack "Your ") t)
      verb = case declaration of
        CombatDeclaration.Attackers -> " must attack if able."
        CombatDeclaration.Blockers -> " must block if able."
   in case fmap (choosable naming view) creatures of
        [] -> Nothing
        first : rest -> Just (listing (first : fmap lowered rest) <> Text.pack verb)

-- | What gaining a designation does to a permanent, as a predicate.
designation :: Designation.Designation -> Text.Text
designation d = Text.pack $ case d of
  Designation.Renowned -> "becomes renowned"
  Designation.Monstrous -> "becomes monstrous"
  Designation.Suspected -> "becomes suspected"
  Designation.Soospected -> "becomes soospected"
  Designation.Solved -> "becomes solved"
  Designation.Saddled -> "becomes saddled"
  Designation.Prepared -> "becomes prepared"
  Designation.Harnessed -> "becomes harnessed"
  Designation.Embalmed -> "becomes embalmed"
  Designation.AlphaSector -> "is assigned to the alpha sector"
  Designation.BetaSector -> "is assigned to the beta sector"
  Designation.GammaSector -> "is assigned to the gamma sector"
  Designation.Sprocket1 -> "is assigned to sprocket 1"
  Designation.Sprocket2 -> "is assigned to sprocket 2"
  Designation.Sprocket3 -> "is assigned to sprocket 3"
  Designation.SharedFeelings -> "shares its feelings"
  Designation.Stage -> "moves to another stage"

planarFace :: PlanarDieFace.PlanarDieFace -> Text.Text
planarFace f = Text.pack $ case f of
  PlanarDieFace.Blank -> "a blank"
  -- CR 107.12
  PlanarDieFace.Chaos -> "{CHAOS}"
  -- CR 107.11
  PlanarDieFace.Planeswalker -> "{PW}"

sideDeck :: SideDeck.SideDeck -> Text.Text
sideDeck d = Text.pack $ case d of
  SideDeck.Attraction -> "Attraction deck"
  SideDeck.Contraption -> "Contraption deck"
  SideDeck.Planar -> "planar deck"
  SideDeck.Scheme -> "scheme deck"

-- | CR 905.2b: a note a player made, a player in it named by @seat@.
note :: (PlayerId.PlayerId -> Text.Text) -> DraftNote.DraftNote -> Text.Text
note seat x = case x of
  DraftNote.Number n -> Text.pack (show n)
  DraftNote.Color color -> Text.pack (show color)
  DraftNote.Name name -> CardName.unwrap name
  DraftNote.CreatureType subtype -> Subtype.subtypeWord subtype
  DraftNote.Player pid -> seat pid
  DraftNote.Removed name _ -> CardName.unwrap name

sticker :: StickerKind.StickerKind -> Text.Text
sticker k = Text.pack $ case k of
  StickerKind.Name -> "a name sticker"
  StickerKind.Ability -> "an ability sticker"
  StickerKind.PowerToughness -> "a power and toughness sticker"
  StickerKind.Art -> "an art sticker"

-- | Who won, to the sentence's reader: "Alice wins", "You and Bob win".
whoWon :: Naming.Naming -> Maybe PlayerId.PlayerId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Text.Text
whoWon naming reader pids = case pids of
  pid :| [] -> acts naming reader pid "wins"
  _ -> listing (fmap (subject naming reader) (filter ((== reader) . Just) (Foldable.toList pids) <> filter ((/= reader) . Just) (Foldable.toList pids))) <> Text.pack " win"

-- | How the game came out, to the sentence's reader.
result :: Naming.Naming -> Maybe PlayerId.PlayerId -> Result.Result -> Text.Text
result naming reader r = case r of
  Result.Won pids -> whoWon naming reader pids <> Text.pack "."
  Result.TeamWon t -> team t <> Text.pack " wins."
  Result.Drawn -> Text.pack "The game is a draw."

-- | How each player who left the game left, to the sentence's reader, in
-- seating order: by conceding (CR 104.3a), a draw (CR 104.4), or losing, to
-- each state-based action they meet (Sba.lossCauses) or, meeting none, to an
-- effect (CR 104.3e).
departures :: Naming.Naming -> Maybe PlayerId.PlayerId -> GameState.GameState -> [Text.Text]
departures naming reader gs =
  let how pid departure p = case departure of
        Departure.Conceded -> Text.pack " conceded."
        Departure.Drew -> Text.pack " drew the game."
        Departure.Lost -> case Sba.lossCauses gs pid of
          [] -> Text.pack " lost the game to an effect."
          causes -> Text.pack " lost the game: " <> Text.intercalate (Text.pack " and ") (fmap (cause p) causes) <> Text.pack "."
      cause p c = case c of
        LossCause.NoLife -> Text.pack ("life total " <> show (Player.life p))
        LossCause.EmptyLibrary -> Text.pack "drew from an empty library"
        LossCause.Poison -> count (Map.findWithDefault 0 PlayerCounterKind.Poison (Player.counters p)) "poison counter"
        LossCause.CommanderDamage -> Text.pack "21 or more combat damage from one commander"
        LossCause.PsychicDamage -> Text.pack "20 or more psychic damage"
   in do
        pid <- GameState.seating gs
        Just p <- [Map.lookup pid (GameState.players gs)]
        Status.Departed departure <- [Player.status p]
        pure (subject naming reader pid <> how pid departure p)

phase :: Phase.Phase -> Text.Text
phase p = Text.pack $ case p of
  Phase.Beginning step -> case step of
    BeginningStep.Untap -> "untap step"
    BeginningStep.Upkeep -> "upkeep"
    BeginningStep.DrawStep -> "draw step"
  Phase.PrecombatMain -> "precombat main phase"
  Phase.Combat step -> case step of
    CombatStep.BeginningOfCombat -> "beginning of combat"
    CombatStep.DeclareAttackers -> "declare attackers step"
    CombatStep.DeclareBlockers -> "declare blockers step"
    CombatStep.CombatDamage -> "combat damage step"
    CombatStep.EndOfCombat -> "end of combat"
  Phase.PostcombatMain -> "postcombat main phase"
  Phase.Ending step -> case step of
    EndingStep.EndStep -> "end step"
    EndingStep.Cleanup -> "cleanup step"

-- | A rule a resolved effect changed for one object (CR 613.11), said of that
-- object to the view's reader.
ruled :: Naming.Naming -> PlayerView.PlayerView -> RuleChange.RuleChange -> Text.Text
ruled naming view change =
  let reader = PlayerView.viewer view
      say = Text.unwords . fmap Text.pack
      by verb = maybe (Text.pack verb) (\oid -> Text.pack (verb <> " ") <> named view oid)
      kindsOf aim = Set.toAscList (AimedAt.kinds aim)
      barred aim = case AimedAt.defenders aim of
        AimedPlayers.BoundPlayer pid
          | Maybe.isNothing (AimedAt.permanents aim) ->
              let ofKind kind = case kind of
                    AttackTargetKind.OfPlayer -> objective naming reader pid
                    AttackTargetKind.OfPlaneswalker -> possessive naming reader pid <> Text.pack " planeswalkers"
                    AttackTargetKind.OfBattle -> Text.unwords [Text.pack "battles", objective naming reader pid, conjugated reader pid "protects"]
               in fmap ofKind (kindsOf aim)
        _ -> fmap (\kind -> Text.pack ("certain " <> case kind of AttackTargetKind.OfPlayer -> "players"; AttackTargetKind.OfPlaneswalker -> "planeswalkers"; AttackTargetKind.OfBattle -> "battles")) (kindsOf aim)
   in case change of
        RuleChange.Prohibited what -> case what of
          Prohibition.Activate -> say ["its activated abilities can't be activated"]
          Prohibition.Block -> say ["can't block"]
          Prohibition.Counters -> say ["can't have counters put on it"]
          Prohibition.EnterFrom zone -> say ["can't enter the battlefield from", Text.unpack (PromptOffer.zoneName zone)]
          Prohibition.Phase PhaseDirection.In -> say ["can't phase in"]
          Prohibition.Phase PhaseDirection.Out -> say ["can't phase out"]
          Prohibition.Regenerate -> say ["can't be regenerated"]
          Prohibition.Sacrifice -> say ["can't be sacrificed"]
          Prohibition.TapExceptAttacking -> say ["can't become tapped except by attacking"]
          Prohibition.TurnFaceUp -> say ["can't be turned face up"]
          Prohibition.Untap UntapScope.UntapStep -> say ["doesn't untap in its controller's untap step"]
          Prohibition.Untap UntapScope.WholeUntapStep -> say ["doesn't untap"]
          Prohibition.Untap UntapScope.AnyUntap -> say ["can't become untapped"]
        RuleChange.CannotAttack aim -> maybe (say ["can't attack"]) (\a -> Text.pack "can't attack " <> Text.intercalate (Text.pack " or ") (barred a)) aim
        RuleChange.MustAttack target -> case target of
          Nothing -> say ["must attack"]
          Just (AttackTarget.OfPlayer pid) -> Text.pack "must attack " <> objective naming reader pid
          Just (AttackTarget.OfPlaneswalker oid) -> by "must attack" (Just oid)
          Just (AttackTarget.OfBattle oid) -> by "must attack" (Just oid)
        RuleChange.MustBlock attacker -> by "must block" attacker
        RuleChange.Replaced event' -> case event' of
          ReplacedEvent.Damage -> say ["damage to it is replaced or prevented"]
          ReplacedEvent.Destruction -> say ["its destruction is replaced"]
          ReplacedEvent.TappedForMana -> say ["the mana it makes is replaced"]
          ReplacedEvent.ZoneChange Nothing -> say ["its change of zone is replaced"]
          ReplacedEvent.ZoneChange (Just Zone.Graveyard) -> say ["its move to a graveyard is replaced"]
          ReplacedEvent.ZoneChange (Just zone) -> say ["its move to", Text.unpack (PromptOffer.zoneName zone), "is replaced"]
        RuleChange.MustBeBlocked blocker -> if Maybe.isNothing blocker then say ["must be blocked"] else by "must be blocked by" blocker

-- | The next occurrence of a step in one of these seats' turns, to the view's
-- reader: "the next upkeep", "your next end step".
stepOf :: Naming.Naming -> PlayerView.PlayerView -> StepOfSeats.StepOfSeats -> [Text.Text]
stepOf naming view at =
  let reader = PlayerView.viewer view
      seats = StepOfSeats.seats at
      step = phase (StepOfSeats.step at)
   in if Set.isSubsetOf (Set.fromList (fmap SeatView.player (PlayerView.seats view))) seats
        then [Text.pack "the next", step]
        else case Set.toList seats of
          [pid] -> [possessive naming reader pid, Text.pack "next", step]
          several -> [Text.pack "the next", step, Text.pack "of", listing (fmap (objective naming reader) several)]

-- | When a delayed trigger waiting for a step triggers (CR 603.7b).
nextStep :: Naming.Naming -> PlayerView.PlayerView -> StepOfSeats.StepOfSeats -> Text.Text
nextStep naming view at = Text.unwords (Text.pack "at" : stepOf naming view at)

-- | How long a stored effect on the object `oid` lasts (CR 611.2a), to the
-- view's reader. A condition, event or price is not spelled out.
lasting :: Naming.Naming -> PlayerView.PlayerView -> ObjectId.ObjectId -> Expiry.Expiry -> Text.Text
lasting naming view oid expiry =
  let reader = PlayerView.viewer view
      say = Text.unwords . fmap Text.pack
      whose = Text.unpack . possessive naming reader
      controllerOf x = if x == oid then "its controller's" else Text.unpack (named view x) <> "'s controller's"
      -- The turn an AfterTurn names, unless it is under way already.
      begun after = PlayerView.turn view > AfterTurn.turn after && Foldable.all (== PlayerView.active view) (AfterTurn.player after)
      turnOf after = [maybe "the" whose (AfterTurn.player after), "next turn"]
   in case expiry of
        Expiry.AtCleanup -> say ["until end of turn"]
        Expiry.Never -> say ["for the rest of the game"]
        Expiry.Perpetual _ -> say ["perpetually"]
        Expiry.While while -> case While.limit while of
          WhileLimit.Unlimited -> say ["for as long as its condition holds"]
          WhileLimit.UntilEndOfTurn -> say ["until end of turn, for as long as its condition holds"]
        Expiry.AtTurnOf pid -> say ["until", whose pid, "next turn"]
        Expiry.AtStepOf at -> say ((if Maybe.isJust (StepOfSeats.endsAfter at) then "until the end of" else "until") : fmap Text.unpack (stepOf naming view at))
        Expiry.AtStepOfControllerOf at -> say ["until", controllerOf (StepOfControllerOf.object at), "next", Text.unpack (phase (StepOfControllerOf.phase at))]
        Expiry.AtEndOfTurnOf after -> say (if begun after then ["until end of turn"] else "until the end of" : turnOf after)
        Expiry.DuringTurnOf after -> say (if begun after then ["until end of turn"] else "during" : turnOf after)
        Expiry.DuringUntapStepOf pid -> say ["during", whose pid, "next untap step"]
        Expiry.DuringTurnOfControllerOf after -> say ["during", controllerOf (AfterObjectTurn.object after), "next turn"]
        Expiry.DuringCombatPhaseOfControllerOf x -> say ["during", controllerOf x, "next combat phase"]
        Expiry.DuringExtraTurn _ -> say ["during that extra turn"]
        Expiry.DuringAddedCombatPhase _ -> say ["during that extra combat phase"]
        Expiry.AtEndOf selector -> case selector of
          PhaseSelector.Step step -> say ["until the end of the", Text.unpack (phase step)]
          PhaseSelector.BeginningPhase -> say ["until the end of the beginning phase"]
          PhaseSelector.CombatPhase -> say ["until end of combat"]
          PhaseSelector.EndingPhase -> say ["until the end of the ending phase"]
        Expiry.AtEndOfCombatOn after -> say ("until end of combat" : if begun after then [] else "on" : turnOf after)
        Expiry.WhenPaid paid -> say ["until", Text.unpack (objective naming reader (PaidExpiry.player paid)), Text.unpack (conjugated reader (PaidExpiry.player paid) "pays to end it") <> if Maybe.isJust (PaidExpiry.orEvent paid) then " or its event happens" else ""]
        Expiry.WhenUsed _ limit -> say ["until it is used" <> if limit == WhileLimit.UntilEndOfTurn then " or the turn ends" else ""]
        Expiry.OnEvent (EventExpiry.MkEventExpiry _ _ WhileLimit.UntilEndOfTurn) -> say ["until end of turn or its event happens"]
        Expiry.OnEvent _ -> say ["until its event happens"]
        Expiry.Held held ->
          let holders = say ["for as long as", Text.unpack (Text.intercalate (Text.pack " or ") (fmap (named view) (Set.toList (Held.by held)))), "stays tapped"]
           in if Held.due held then holders else lasting naming view oid (Held.expiry held) <> Text.pack ", and " <> holders

count :: Natural.Natural -> String -> Text.Text
count n noun = Text.pack (show n <> " " <> noun <> if n == 1 then "" else "s")

-- | A phrase's leading verb in the third person: "cast Shock" as "casts Shock".
thirdPerson :: Text.Text -> Text.Text
thirdPerson phrase =
  let (verb, rest) = Text.Extra.breakOn (Text.pack " ") phrase
      ends suffix = Text.isSuffixOf (Text.pack suffix) verb
      inflected
        | Text.null verb = verb
        | Foldable.any ends ["s", "sh", "ch", "x", "z"] = verb <> Text.pack "es"
        | ends "y", not (Foldable.any ends ["ay", "ey", "oy", "uy"]) = Text.dropEnd 1 verb <> Text.pack "ies"
        | otherwise = verb <> Text.pack "s"
   in inflected <> rest

-- | "SpellCast" as "spell cast".
spaced :: Text.Text -> Text.Text
spaced = Text.strip . Text.toLower . Text.concatMap (\c -> if Char.isUpper c then Text.pack [' ', c] else Text.singleton c)
