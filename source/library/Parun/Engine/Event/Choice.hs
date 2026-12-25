{-# LANGUAGE Safe #-}

-- The choices made for an object as it enters, is turned face up, transforms
-- or is set in motion (CR 614.1c, 614.1e, 614.12), mostly by its controller,
-- and CR 607.2's announced word.
module Parun.Engine.Event.Choice where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardTypeOffer as CardTypeOffer
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal.Type
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SubtypeChoice as SubtypeChoice

-- CR 614.1c / 701.27i / 701.32b: an "as [this permanent] enters" (Stuffy
-- Doll), "as [this permanent] transforms" (Shinryu, Transcendent Rival) or "as
-- you set this scheme in motion" (Bow to My Command) choice of a player in the
-- relation, made by the object's controller other than the earlier ordinals'
-- (Sower of Discord's ruling, 2018-07-13: two different players) and written to
-- ObjectChoices.players at the ordinal, replacing it and every later one, NOT
-- to the copiable snapshot -- see EntryRewrite.ChoosePlayer. Only a `secret`
-- choice (Guardian Archon) is logged, through recordSecretChoice: an open one is
-- there to see on the object.
choosePlayerAs :: ReplacementCandidate.ReplacementCandidate -> ChoiceOrdinal.Type.ChoiceOrdinal -> PlayerRelation.PlayerRelation -> Bool -> ObjectId.ObjectId -> Game.Type.Game ()
choosePlayerAs candidate ordinal relation secret oid = do
  gs <- State.get
  let earlier choice = case choice of
        PlayerChoice.ChosenPlayer other -> other < ordinal
        _ -> False
      taken = foldMap (Game.chosenPlayersAmong . Map.filterWithKey (\choice _ -> earlier choice)) (Game.choiceWithLastKnown Chosen.Players (Game.acquisitionOf oid gs) oid gs)
      chooser = Projection.controllerOf oid gs
  picked <- case chooser of
    -- Unreachable, and defensive for ChoiceOf's reason: the object is on the
    -- battlefield (an entering one is materialized before the entry loop
    -- runs) or a face-up scheme, so controllerOf falls back to its owner.
    -- Chooses NOBODY, as chooseQualityAs does -- and CR 101.3 already ignores
    -- the share of a later instruction that names nobody.
    Nothing -> pure Nothing
    -- CR 801.5a's offer, asked through Players.chooseOne. Nobody left to
    -- choose from is a board CR 104.2a has already ended the game on, and
    -- chooses nobody, the posture designateProtector takes for a battle
    -- with no legal protector.
    Just controller -> Players.chooseOne controller oid Nothing (filter (\x -> Set.notMember x taken) (Players.offer controller gs relation))
  Replacement.consume (ReplacementCandidate.identity candidate)
  let replaced choice = case choice of
        PlayerChoice.ChosenPlayer other -> other >= ordinal
        _ -> False
      withPick held = case Map.alter (const picked) (PlayerChoice.ChosenPlayer ordinal) (Map.filterWithKey (\choice _ -> not (replaced choice)) (Maybe.fromMaybe Map.empty held)) of
        chosen | Map.null chosen -> Nothing
        chosen -> Just chosen
  State.modify' $ \g -> Game.recordChoice Chosen.Players (Game.acquisitionOf oid g) withPick oid g
  Monad.when secret . Foldable.for_ ((,) <$> chooser <*> picked) $ \(who, pid) -> do
    acquisition <- State.gets (Game.acquisitionOf oid)
    recordSecretChoice acquisition (SecretChoice.MkSecretChoice who oid (AnnouncedChoice.MkPlayer pid))

-- CR 614.1c / 607.2d: an "as this enters" (Painter's Servant) or "as this
-- becomes attached" (Sanctuary Blade) choice, made by a player in `relation`
-- to the object's controller (Callous Oppressor's opponent), the controller
-- picking which one as choosePlayerAs does, and written under its acquisition
-- now (Game.acquisitionOf).
chooseQualityAs :: ReplacementCandidate.ReplacementCandidate -> PlayerRelation.PlayerRelation -> ChosenQuality.ChosenQuality Keyword.Type.Keyword -> ObjectId.ObjectId -> Game.Type.Game ()
chooseQualityAs candidate relation quality oid = do
  gs <- State.get
  -- Unreachable, and defensive: the object is on the battlefield (an entering
  -- one is materialized before the loop runs), so controllerOf falls back to
  -- its owner. Nothing is chosen rather than the engine choosing for nobody,
  -- as where no player in the relation is left (CR 104.2a).
  Foldable.for_ (Projection.controllerOf oid gs) $ \controller -> do
    asked <- Players.chooseOne controller oid Nothing (Players.chooserOffer controller gs relation)
    Foldable.for_ asked $ \chooser ->
      announce chooser oid =<< chooseQuality quality chooser Nothing (Game.acquisitionOf oid gs) oid
  Replacement.consume (ReplacementCandidate.identity candidate)

-- CR 208.2b / 614.1c / 614.1e: an "as this enters" (Primal Plasma) or "as this
-- is turned face up" (Aquamorph Entity) choice of shape, made by the object's
-- controller and stamped into its COPIABLE snapshot
-- (Replacement.applyEntryOption, CR 707.2).
chooseEntryOptionAs :: ReplacementCandidate.ReplacementCandidate -> [EntryOption.EntryOption] -> ObjectId.ObjectId -> Game.Type.Game ()
chooseEntryOptionAs candidate options oid = do
  gs <- State.get
  case options of
    -- Malformed card data: a choice with nothing to choose from. No-op rather
    -- than a partial function, but still consumed -- a floating one-shot must
    -- not survive to apply again.
    [] -> Replacement.consume (ReplacementCandidate.identity candidate)
    first : rest -> do
      picked <-
        if Foldable.null rest
          then -- One option is not a choice; where the rules leave nothing to
          -- ask, don't prompt.
            pure first
          else case Projection.controllerOf oid gs of
            -- Unreachable: the object is on the battlefield (an entering one
            -- is materialized before the loop runs), so controllerOf falls
            -- back to its owner. Defensive: make no unprompted choice.
            Nothing -> pure first
            Just controller -> do
              let decider = Decide.deciderFor controller gs
              answer <- Game.choose (Prompt.ChooseEntryOption decider controller oid options)
              pure (Replacement.at options answer first)
      Replacement.consume (ReplacementCandidate.identity candidate)
      State.modify' (Replacement.applyEntryOption (ReplacementCandidate.source candidate) oid picked)

-- CR 614.1c / 607.2d / 608.2d: `chooser` chooses `quality` for `oid`, written
-- to it under `acquisition` and NOT to the copiable snapshot, replacing any
-- earlier choice, which is what "the last chosen color" reads. Answers what
-- was chosen, for the caller to `announce` or keep secret.
--
-- Colours go one prompt per colour, each offering the CR 105.1 colours not yet
-- chosen ("two colors" are two different ones) and, where the card lists them
-- (Mangara's Equity), only those, so a colour is forced only as the last one left; a
-- range ("the color or colors of your choice") first asks how many, as a
-- Prompt.ChooseNumber, and a fixed count asks nothing. Where colorless is
-- offered too (CR 105.2c, Angelic Intervention), a prompt not yet answered
-- with it offers the six as Prompt.ChooseManaType's types (CR 106.1b names the
-- same six), colorless written to ObjectChoices.colorless.
--
-- Unprinted: a colorless pick read other than through a granted protection or
-- hexproof quality, which Keyword.withChoices bakes -- every other reader of
-- the choice (Filter.Context.sourceChosenColors, Modification.ChosenColor, a
-- mana ability's chosen colour) sees only ObjectChoices.colors.
-- Parun.FilterPositionLintSpec's "CR 105.2c no card reads a choice offering
-- colorless but as a granted protection or hexproof quality" keeps it out of
-- card data.
--
-- A subtype family's
-- members (CR 305.6, 205.3m, 205.3j) are always all legal and
-- distinguishable, so there is no one-option case to elide; where the card
-- lists the types (Eclipsed Realms) only those are offered, and an answer
-- outside them is filtered rather than trusted. Every family
-- writes ObjectChoices.subtype: no printing makes two such choices, and CR
-- 607.2d links each to the ability that reads it. A card type is any of CR
-- 205.2a's, of the card's list, or of those enough cards of an exiled pile have
-- as it stands, none where no type is shared (CR 609.3), less the excepted
-- ones and, where Distinct,
-- the earlier choices (Rite of Ruin's order, its last type forced and so not
-- asked). A parity is written to
-- ObjectChoices.number as 0 (even) or 1 (odd), whose parity it is; a word as
-- its 1-based position among the card's, read by a Quantity.ChosenNumber
-- condition (CR 614.12c); a letter as its position in the alphabet, all 26
-- offered (CR 123.6d), read by NameStickerTest.BeginningWithChosenLetter.
--
-- An exiled card is one of the pile as the ability named `reader` reads it
-- (CR 607.5, Game.linkedPile) that the Filter matches, and is marked on its
-- link, the pile's other cards unmarked (Game.markChosenExile). Proved by
-- data/scenarios/koh-the-face-stealer-has-the-triggered-ability-of-the-last-chosen-card.json.
--
-- A card name (CR 201.4) is always asked, its offer being the Oracle card
-- reference, and judged by Parun.Interpreter.policingCardNames.
chooseQuality :: ChosenQuality.ChosenQuality Keyword.Type.Keyword -> PlayerId.PlayerId -> Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ObjectId.ObjectId -> Game.Type.Game [AnnouncedChoice.AnnouncedChoice]
chooseQuality quality chooser reader acquisition oid = case quality of
  ChosenQuality.Colors range offered among -> do
    let least = ChooseBetween.least range
        most = ChooseBetween.most range
    count <-
      if least == most
        then pure most
        else do
          gs <- State.get
          answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor chooser gs) chooser oid least NumberFloor.Least (Just most) Set.empty)
          pure (max least (min most answer))
    let pick (chosen, colorless) _ = do
          -- CR 612.1: a text change can leave the list naming one colour twice, which is one option.
          let remaining = filter (\x -> Set.notMember x chosen && maybe True (Foldable.elem x) among) [minBound .. maxBound :: Color.Color]
          case (offered, colorless) of
            (ColorlessOption.OrColorless, Nothing) -> do
              picked <- Game.chooseAmong (\decider who -> Prompt.ChooseManaType decider who oid) chooser (ManaType.Colorless : fmap ManaType.Colored remaining)
              pure $ case picked of
                Just ManaType.Colorless -> (chosen, Just ())
                Just (ManaType.Colored color) -> (Set.insert color chosen, colorless)
                Nothing -> (chosen, colorless)
            _ -> do
              picked <- Game.chooseAmong (\decider who -> Prompt.ChooseColor decider who oid) chooser remaining
              pure (maybe chosen (\x -> Set.insert x chosen) picked, colorless)
    (picked, colorless) <- Foldable.foldlM pick (Set.empty, Nothing) [1 .. count]
    State.modify' (Game.recordChoice Chosen.Colors acquisition (const (Just picked)) oid . Game.recordChoice Chosen.Colorless acquisition (const colorless) oid)
    pure
      ( ( do
            Monad.guard (not (Set.null picked))
            [AnnouncedChoice.MkColors picked]
        )
          <> (Monad.guard (Maybe.isJust colorless) *> [AnnouncedChoice.MkColorless])
      )
  ChosenQuality.Subtype (SubtypeChoice.MkSubtypeChoice ordinal distinct family except among) -> do
    gs <- State.get
    let earlier = fmap ChosenSubtype.subtype (ChoiceOrdinal.before ordinal (Game.choiceWithLastKnown Chosen.Subtype acquisition oid gs))
        -- docs/decisions/illusionary-terrains-two-basic-land-types-differ.md.
        excluded = case distinct of
          ChoiceDistinct.MayRepeat -> except
          ChoiceDistinct.Distinct -> except <> earlier
    picked <- case among of
      Nothing
        | Foldable.null excluded -> Just <$> Game.choose (Prompt.ChooseSubtype (Decide.deciderFor chooser gs) chooser oid family Nothing)
        | otherwise -> Game.chooseAmong (\decider who offered -> Prompt.ChooseSubtype decider who oid family (Just offered)) chooser (filter (\subtype -> Subtype.Engine.offered family Nothing subtype && Foldable.notElem subtype excluded) [minBound .. maxBound])
      -- CR 612.1: a text change can leave the list naming one type twice, which is one option.
      Just listed -> Game.chooseAmong (\decider who offered -> Prompt.ChooseSubtype decider who oid family (Just offered)) chooser (filter (\x -> Foldable.notElem x excluded) (ListUtils.nubOrd (NonEmpty.toList listed)))
    Foldable.for_ picked $ \subtype -> State.modify' (Game.recordChoice Chosen.Subtype acquisition (Just . ChoiceOrdinal.chooseAt ordinal (ChosenSubtype.MkChosenSubtype chooser subtype)) oid)
    pure (fmap AnnouncedChoice.MkSubtype (Maybe.maybeToList picked))
  ChosenQuality.CardType ordinal distinct except offer -> do
    gs <- State.get
    let listed = case offer of
          CardTypeOffer.Every -> [minBound .. maxBound]
          CardTypeOffer.Listed types -> NonEmpty.toList types
          CardTypeOffer.SharedIn n pile ->
            let viewOf = Projection.viewsOf gs
                held = fmap (Filter.cardTypes . viewOf) (Game.linkedPile (Just chooser) reader acquisition pile oid gs)
             in filter (\cardType -> Natural.length (filter (Set.member cardType) held) >= n) [minBound .. maxBound]
        excluded = case distinct of
          ChoiceDistinct.MayRepeat -> except
          ChoiceDistinct.Distinct -> except <> ChoiceOrdinal.before ordinal (Game.choiceWithLastKnown Chosen.CardType acquisition oid gs)
    -- CR 612.1: a text change can leave the list naming one type twice, which is one option.
    picked <- Game.chooseAmong (\decider who offered -> Prompt.ChooseCardType decider who oid offered) chooser (filter (\x -> Foldable.notElem x excluded) (ListUtils.nubOrd listed))
    Foldable.for_ picked $ \cardType -> State.modify' (Game.recordChoice Chosen.CardType acquisition (Just . ChoiceOrdinal.chooseAt ordinal cardType) oid)
    pure (fmap AnnouncedChoice.MkCardType (Maybe.maybeToList picked))
  ChosenQuality.Number least most selection distinct -> do
    gs <- State.get
    let earlier = case distinct of
          ChoiceDistinct.MayRepeat -> []
          ChoiceDistinct.Distinct -> foldMap NonEmpty.toList (Game.choiceWithLastKnown Chosen.Number acquisition oid gs)
    -- At random nobody chooses, each number from the least through
    -- the most equally likely; one number leaves nothing to ask.
    answer <- case (selection, most) of
      (CardSelection.AtRandom, Just greatest)
        | least < greatest -> Just . min greatest . max least <$> Game.ask (Prompt.RandomNumber least greatest)
        | otherwise -> pure (Just least)
      -- Unprinted (ChosenQuality.Number): an unbounded random number, which
      -- Parun.Codec.ChosenQuality refuses; asked as a choice here.
      _ -> askNumber least most (Set.fromList earlier) chooser oid
    Foldable.for_ answer $ \n -> State.modify' (Game.recordChoice Chosen.Number acquisition (const (NonEmpty.nonEmpty (earlier <> [n]))) oid)
    pure (fmap AnnouncedChoice.MkNumber (Maybe.maybeToList answer))
  ChosenQuality.Parity -> do
    gs <- State.get
    picked <- Game.choose (Prompt.ChooseParity (Decide.deciderFor chooser gs) chooser oid)
    let written :: Natural.Type.Natural
        written = case picked of
          Parity.Even -> 0
          Parity.Odd -> 1
    State.modify' (Game.recordChoice Chosen.Number acquisition (const (Just (pure written))) oid)
    pure [AnnouncedChoice.MkParity picked]
  ChosenQuality.Word offered -> do
    let numbered = zip [1 :: Natural.Type.Natural ..] (NonEmpty.toList offered)
    picked <- Game.chooseAmong (\decider who anchors -> Prompt.ChooseWord decider who oid anchors) chooser (fmap snd numbered)
    let position = picked >>= \word -> fst <$> Foldable.find ((== word) . snd) numbered
    Foldable.for_ position $ \n -> State.modify' (Game.recordChoice Chosen.Number acquisition (const (Just (pure n))) oid)
    pure (fmap AnnouncedChoice.MkWord (Maybe.maybeToList (picked <* position)))
  ChosenQuality.Letter -> do
    picked <- Game.chooseAmong (\decider who anchors -> Prompt.ChooseWord decider who oid anchors) chooser (fmap Text.singleton NameWords.alphabet)
    let position = picked >>= Text.uncons >>= NameWords.letterPosition . fst
    Foldable.for_ position $ \n -> State.modify' (Game.recordChoice Chosen.Number acquisition (const (Just (pure n))) oid)
    pure (fmap AnnouncedChoice.MkWord (Maybe.maybeToList (picked <* position)))
  ChosenQuality.ExiledCard pile cards -> do
    gs <- State.get
    let context = Projection.sourceContext gs (Just chooser) oid
        whole = Game.linkedPile (Just chooser) reader acquisition pile oid gs
        candidates = filter (\card -> Filter.matches context (Projection.viewOfObject card gs) cards) whole
    picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who oid) chooser candidates
    Foldable.for_ picked $ \card -> State.modify' (Game.markChosenExile (Set.fromList whole) (Just card))
    pure (fmap AnnouncedChoice.MkCard (Maybe.maybeToList picked))
  ChosenQuality.CardName restriction -> do
    gs <- State.get
    name <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor chooser gs) chooser oid restriction Seq.empty) >>= Game.lookUpChosenName
    State.modify' (Game.recordChoice Chosen.Names acquisition (const (Just (Map.singleton chooser (Set.singleton name)))) oid)
    pure [AnnouncedChoice.MkName name]

-- CR 608.2d: `chooser` picks a number from `least` through `most` (unbounded
-- above where Nothing) for `oid`, less those in `except`: Nothing where none is
-- left, and the last one left leaves nothing to ask. An answer outside the
-- range is clamped to it, and one not on offer is the first that is.
askNumber :: Natural.Type.Natural -> Maybe Natural.Type.Natural -> Set.Set Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Maybe Natural.Type.Natural)
askNumber least most except chooser oid =
  case filter (\n -> Set.notMember n except) (maybe (enumFrom least) (enumFromTo least) most) of
    [] -> pure Nothing
    [only] -> pure (Just only)
    first : _ -> do
      gs <- State.get
      answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor chooser gs) chooser oid least NumberFloor.Least most except)
      let clamped = max least (maybe id min most answer)
      pure (Just (if Set.member clamped except then first else clamped))

-- A Killer Among Us's ruling (2024-02-02): a choice just made in secret, and
-- already written to its object under `acquisition`, remembers its chooser, the
-- one player who may reveal it (CostComponent.RevealSecretChoice), and is shown
-- to them and whoever controls them (CR 724.4) alone.
recordSecretChoice :: Acquisition.Acquisition -> SecretChoice.SecretChoice -> Game.Type.Game ()
recordSecretChoice acquisition secret = do
  let chooser = SecretChoice.player secret
  State.modify' (Game.recordChoice Chosen.Players acquisition (Just . Map.insert PlayerChoice.SecretChooser chooser . Maybe.fromMaybe Map.empty) (SecretChoice.object secret))
  recorded <- State.get
  State.modify' (Record.recordEvent (GameEvent.ChoseSecretly (ChoseSecretly.MkChoseSecretly secret (Decide.privyTo chooser recorded))))

-- A Killer Among Us's ruling (2024-02-02): the choice made in secret for `oid`
-- under `acquisition` and not yet revealed, through its last known information
-- (CR 608.2h); Nothing where there is none.
secretChoiceOf :: Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Maybe SecretChoice.SecretChoice
secretChoiceOf acquisition oid gs = do
  players <- Game.choiceWithLastKnown Chosen.Players acquisition oid gs
  chooser <- Map.lookup PlayerChoice.SecretChooser players
  let subtype = AnnouncedChoice.MkSubtype . ChosenSubtype.subtype . NonEmpty.last <$> Game.choiceWithLastKnown Chosen.Subtype acquisition oid gs
      number = AnnouncedChoice.MkNumber . NonEmpty.last <$> Game.choiceWithLastKnown Chosen.Number acquisition oid gs
      player = AnnouncedChoice.MkPlayer <$> Game.firstChosenPlayer players
  SecretChoice.MkSecretChoice chooser oid <$> Foldable.asum [subtype, number, player]

-- The secret choice secretChoiceOf found, shown to every player, and secret no
-- longer.
revealSecretChoice :: Acquisition.Acquisition -> SecretChoice.SecretChoice -> Game.Type.Game ()
revealSecretChoice acquisition secret = do
  State.modify' (Game.recordChoice Chosen.Players acquisition (fmap (Map.delete PlayerChoice.SecretChooser)) (SecretChoice.object secret))
  State.modify' (Record.recordEvent (GameEvent.ChoiceRevealed secret))

-- CR 101.4 / 607.2f: each player in `seated`, the caller's APNAP order, chooses one of
-- `offered` for `oid`, its position written under its chooser and
-- `acquisition` to ObjectChoices.numberBy, replacing that player's last.
-- `seated` is the caller's Resolve.Common.apnapDecidersOf, so a departed seat
-- (CR 102.1) and one a Grand Melee plane's "each player" doesn't reach (CR
-- 801.10, 901.13) neither choose nor get a choice recorded. Distinct asks only the
-- players who chose before, each offered every word but their last: Two Streams
-- Facility's "each player who last chose green anchor chooses red waterfall,
-- and vice versa", where the one word left is forced and so not asked
-- (Game.chooseAmong). Each player's exclusion is read before anyone answers,
-- the choices happening simultaneously (CR 101.4). Each word is announced
-- (CR 608.2d): in the open as it is chosen (CR 101.4b), and secretly
-- (Prisoner's Dilemma) once every player has chosen, as in chooseNumberEach.
-- Proved by data/scenarios/prisoners-dilemma-*.json.
chooseWordEach :: [PlayerId.PlayerId] -> Bool -> ChoiceDistinct.ChoiceDistinct -> NonEmpty.NonEmpty Text.Text -> Acquisition.Acquisition -> ObjectId.ObjectId -> Game.Type.Game ()
chooseWordEach seated secret distinct offered acquisition oid = do
  gs <- State.get
  let earlier = Maybe.fromMaybe Map.empty (Game.choiceWithLastKnown Chosen.NumberBy acquisition oid gs)
      numbered = zip [1 :: Natural.Type.Natural ..] (NonEmpty.toList offered)
      choosers = case distinct of
        ChoiceDistinct.MayRepeat -> seated
        ChoiceDistinct.Distinct -> filter (\x -> Map.member x earlier) seated
      open chooser = case distinct of
        ChoiceDistinct.MayRepeat -> numbered
        ChoiceDistinct.Distinct -> filter (\(n, _) -> Just n /= Map.lookup chooser earlier) numbered
      ask chooser = do
        let offer = open chooser
        picked <- Game.chooseAmong (\decider who anchors -> Prompt.ChooseWord decider who oid anchors) chooser (fmap snd offer)
        pure (chooser, picked >>= \word -> Foldable.find ((== word) . snd) offer)
      settle (chooser, picked) = Foldable.for_ picked $ \(n, word) -> do
        State.modify' (Game.recordChoice Chosen.NumberBy acquisition (Just . Map.insert chooser n . Maybe.fromMaybe Map.empty) oid)
        announce chooser oid [AnnouncedChoice.MkWord word]
  if secret
    then Traversable.traverse ask choosers >>= Foldable.traverse_ settle
    else Foldable.for_ choosers (ask Monad.>=> settle)

-- CR 101.4 / 608.2d: each player in `seated`, the caller's APNAP order, chooses a number
-- from `least` through `most` (unbounded above where Nothing) for `oid`,
-- written under its chooser and `acquisition` to ObjectChoices.numberBy,
-- replacing that player's last; `seated` is chooseWordEach's. Secretly (Menacing
-- Ogre), card text overriding CR 101.4b (CR 101.1): nothing is recorded or announced until every
-- player has chosen, so no chooser sees an earlier number, and then every
-- number is revealed at once. Proved by data/scenarios/menacing-ogre-*.json
-- and, for two players of three, expert-level-safe-*.json.
chooseNumberEach :: [PlayerId.PlayerId] -> Natural.Type.Natural -> Maybe Natural.Type.Natural -> Acquisition.Acquisition -> ObjectId.ObjectId -> Game.Type.Game ()
chooseNumberEach seated least most acquisition oid = do
  chosen <- Traversable.for seated $ \chooser -> do
    asked <- State.get
    answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor chooser asked) chooser oid least NumberFloor.Least most Set.empty)
    pure (chooser, max least (maybe id min most answer))
  Foldable.for_ chosen $ \(chooser, n) -> do
    State.modify' (Game.recordChoice Chosen.NumberBy acquisition (Just . Map.insert chooser n . Maybe.fromMaybe Map.empty) oid)
    announce chooser oid [AnnouncedChoice.MkNumber n]

-- CR 101.4: each player in `seated`, the caller's APNAP order, chooses `quality`, a
-- subtype, for `oid` (chooseQuality, announced), each knowing the choices
-- before theirs (CR 101.4b). Each is written at the first ordinal and so replaces the last; the
-- whole of them is then written in that order, each with its chooser, for
-- Filter.HasChosenSubtype's ChoiceReading.AnyChoice ("a type chosen this way",
-- Harsh Mercy) and CandidateOwner ("that type from their graveyard", Grave Sifter).
-- `seated` is chooseWordEach's.
chooseSubtypeEach :: [PlayerId.PlayerId] -> ChosenQuality.ChosenQuality Keyword.Type.Keyword -> Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ObjectId.ObjectId -> Game.Type.Game ()
chooseSubtypeEach seated quality reader acquisition oid = do
  picked <- fmap Foldable.concat . Traversable.for seated $ \chooser -> do
    chosen <- chooseQuality quality chooser reader acquisition oid
    announce chooser oid chosen
    pure (Maybe.mapMaybe (\x -> case x of AnnouncedChoice.MkSubtype subtype -> Just (ChosenSubtype.MkChosenSubtype chooser subtype); _ -> Nothing) chosen)
  State.modify' (Game.recordChoice Chosen.Subtype acquisition (const (NonEmpty.nonEmpty picked)) oid)

-- CR 608.2d: `chooser` announces each of `choices`, made for `oid`, to every
-- player.
announce :: PlayerId.PlayerId -> ObjectId.ObjectId -> [AnnouncedChoice.AnnouncedChoice] -> Game.Type.Game ()
announce chooser oid choices = Foldable.for_ choices $ \choice ->
  State.modify' (Record.recordEvent (GameEvent.Announced (Announced.MkAnnounced chooser oid choice)))

-- CR 607.2d: the field chooseQuality writes `quality` to, put back on `oid` as
-- `before` held it (Game.restoreChoice).
restoreQuality :: ChosenQuality.ChosenQuality Keyword.Type.Keyword -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
restoreQuality quality acquisition oid before = case quality of
  ChosenQuality.Colors {} -> Game.restoreChoice Chosen.Colors acquisition oid before . Game.restoreChoice Chosen.Colorless acquisition oid before
  ChosenQuality.Subtype {} -> Game.restoreChoice Chosen.Subtype acquisition oid before
  ChosenQuality.CardType {} -> Game.restoreChoice Chosen.CardType acquisition oid before
  ChosenQuality.Number {} -> Game.restoreChoice Chosen.Number acquisition oid before . Game.restoreChoice Chosen.NumberBy acquisition oid before
  ChosenQuality.Parity -> Game.restoreChoice Chosen.Number acquisition oid before
  ChosenQuality.Word _ -> Game.restoreChoice Chosen.Number acquisition oid before . Game.restoreChoice Chosen.NumberBy acquisition oid before
  ChosenQuality.Letter -> Game.restoreChoice Chosen.Number acquisition oid before
  -- Every card `oid` exiled under the acquisition, whichever pile was offered.
  ChosenQuality.ExiledCard _ _ -> \gs ->
    let mine = Map.keysSet (Map.filter (\link -> ExileLink.source link == oid && ExileLink.acquisition link == acquisition) (GameState.exiledWith gs))
        marked = Map.keysSet (Map.filter ExileLink.chosen (Map.restrictKeys (GameState.exiledWith before) mine))
     in Game.markChosenExile mine (Set.lookupMin marked) gs
  ChosenQuality.CardName _ -> Game.restoreChoice Chosen.Names acquisition oid before
