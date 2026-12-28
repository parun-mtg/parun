{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- The far side of Parun.Engine.Engine.runGameAsked: what an answerer needs that
-- the rules engine deliberately cannot supply itself.
--
-- The engine layer has no edge to the registry layer, so nothing inside it
-- can answer "what card is this name?"; it asks Prompt.LookUpCard instead. An
-- interpreter holds a registry by construction, which is why a question about
-- the Oracle card reference is settled here rather than there: this module
-- depends on both halves, and neither half depends on it.
module Parun.Interpreter where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Registry as Registry
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt

-- CR 201.4: is this a name in the Oracle card reference, and -- CR 201.4a --
-- does the card it names match the characteristics the effect asked for?
--
-- The registry IS the reference the rule speaks of: a name it does not answer to
-- is not a name a player may choose. That makes the answer a claim about the
-- pool a caller pointed the registry at, the same posture Parun.Registry's own
-- header takes about what a registry is for.
--
-- Answered by the registry AND by the card it hands back, which is not one
-- question but two: a file registry looks a name up by its SLUG
-- (Parun.Registry.slugFor), so "goblin-piker" and "GOBLIN PIKER" both fetch the
-- Goblin Piker, and neither is a name in the reference. Card.faceNamed is the
-- exact comparison that refuses them -- the same comparison
-- Parun.Engine.Filter's HasChosenName makes later, so a name this admits is one
-- the rest of the engine can act on rather than one it silently ignores.
--
-- That face IS the judgement's subject, which is CR 201.4b and CR 201.4d in one
-- step: a split card's half and a double-faced card's back face are each keyed
-- in Parun.Registry.index under their own name, and rule 201.4a is put to "only
-- that half's" or "only the back face's" characteristics. The alternative names
-- CR 201.4c and CR 201.4f allow are judged the same way, and so is CR 201.4e's
-- combined back face, which chosenFace finds. Nothing here reaches the
-- combined view's joined rendering, which is no name the card has (CR 709.4a) and
-- so is not choosable at all (CR 201.4b's "but not both").
--
-- Matched through Parun.Engine.Projection.View.viewOfCard off the printed face,
-- Parun.Engine.Companion.fulfilled's posture and for its reason: a card outside
-- the game has no object to project (CR 400.11), and rule 201.4a asks about
-- Oracle text rather than about anything on the board. The chooser is the
-- context's perspective, since they are the player the restriction is put to.
--
-- A lookup reaching a card file the registry cannot use goes to `failed`, the
-- host's answer to a broken corpus, rather than reading as no such card.
legalCardName ::
  (Monad m) =>
  Registry.Registry m ->
  (forall r. InvalidCorpus.InvalidCorpus -> m r) ->
  GameState.GameState ->
  PlayerId.PlayerId ->
  Filter.Type.Filter Keyword.Keyword ->
  CardName.CardName ->
  m Bool
legalCardName registry failed gs chooser restriction name =
  fmap (admitsName gs chooser restriction) (fetched failed (chosenFace registry name))

-- CR 201.4a: whether the face a chosen name answers to (chosenFace) passes the
-- restriction from the chooser's seat. No face is no card's name (CR 201.4).
admitsName :: GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Keyword -> Maybe (Face.Face Card.Type.Card) -> Bool
admitsName gs chooser restriction found = case found of
  Nothing -> False
  Just face ->
    Filter.matches
      (Filter.contextIn gs (Just chooser) Nothing)
      (Projection.viewOfCard face)
      restriction

-- CR 201.4: the face a chosen name answers to, which CR 201.4a's
-- characteristics are read off. A face of the card chosenCard answers with,
-- else CR 201.4e's combined back face of a meld pair. No card prints that face
-- whole (CR 713.1b), so the registry never answers to it and a deck list or
-- Prompt.LookUpCard never finds it: the reference's meld cards, which
-- Registry.characteristics reads whole, are walked for it instead, and only
-- when the name is no face's.
chosenFace :: (Monad m) => Registry.Registry m -> CardName.CardName -> m (Either InvalidCorpus.InvalidCorpus (Maybe (Face.Face Card.Type.Card)))
chosenFace registry name = do
  found <- chosenCard registry name
  case fmap (>>= Card.faceNamed name) found of
    Right Nothing -> fmap (fmap (Maybe.listToMaybe . Foldable.concatMap (Maybe.mapMaybe (Card.faceNamed name) . melded))) (Registry.characteristics registry)
    answer -> pure answer

-- CR 201.4e: a meld card's combined back faces, none for any other card.
melded :: Card.Type.Card -> [Card.Type.Card]
melded card = case Card.Type.layout card of
  Layout.Meld {} -> Mentions.combinedBackFaces card
  _ -> []

-- CR 201.4, 201.4a: every name the chooser may choose under the restriction,
-- once each, sorted: each face of each card in the reference and of each
-- combined back face that admitsName admits. The cards are read only as far as
-- the restriction needs (referenceFor): read whole, the shipped pool keeps a
-- browser waiting seconds.
cardNames :: (Monad m) => Registry.Registry m -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Keyword -> m (Either InvalidCorpus.InvalidCorpus [CardName.CardName])
cardNames registry gs chooser restriction =
  fmap (fmap (Set.toList . Set.fromList . fmap Face.name . filter (admitsName gs chooser restriction . Just) . Foldable.concatMap choosableFaces)) (referenceFor restriction registry)

-- CR 201.4b-f: the faces a card offers a name by, each the characteristics
-- that name is judged by: every face, a split half, back face, flip card's or
-- adventurer, omen or preparation card's alternative alike, and a meld card's
-- combined back faces.
choosableFaces :: Card.Type.Card -> [Face.Face Card.Type.Card]
choosableFaces card = Foldable.concatMap (NonEmpty.toList . Card.Type.faces) (card : melded card)

-- CR 201.4 / 723.5: the card a chosen name answers to. The card the registry
-- answers with, else, for a name several cards hold only as an alternative and
-- none owns (Parun.Registry.index), the first of them the reference lists:
-- they print the same spell under it (CR 723.4), so any serves. That card is
-- found by its characteristics and fetched by its first face's name: reading
-- the whole reference keeps a browser waiting seconds.
chosenCard :: (Monad m) => Registry.Registry m -> CardName.CardName -> m (Either InvalidCorpus.InvalidCorpus (Maybe Card.Type.Card))
chosenCard registry name = do
  found <- Registry.fetchCard registry name
  case found of
    Right Nothing -> do
      holder <- fmap (fmap (Foldable.find (Maybe.isJust . Card.faceNamed name))) (Registry.characteristics registry)
      case holder of
        Left corpus -> pure (Left corpus)
        Right Nothing -> pure (Right Nothing)
        Right (Just card) -> Registry.fetchCard registry (Face.name (NonEmpty.head (Card.Type.faces card)))
    answer -> pure answer

-- CR 201.4's "the player must choose the name of a card", enforced over an
-- interpreter's own answerer: an illegal name is not recorded, the same question
-- is put again, and only a legal answer reaches the engine.
--
-- ASKED AGAIN rather than replaced, which is the one posture available here.
-- Prompt.ChooseCardName offers no candidate list -- rule 201.4's offer is every
-- card in the reference -- so there is nothing to fall back to the way
-- Parun.Engine.Target.drawFromPiles falls back to the first card of a pile, and
-- picking a legal name on the answerer's behalf would be making a player's
-- choice. An answerer that never answers legally never returns, which is the
-- contract a client's own prompt loop already has --
-- Parun.Engine.Replay.defaultAnswer is the one answerer in the tree that must not
-- be wrapped, its own arm saying why it answers rule 201.4 illegally on purpose.
--
-- A wrapper an interpreter installs rather than a check inside the engine: the
-- engine holds no reference to judge a name against, and asks one
-- (Prompt.LookUpCard) only for the card behind a name already chosen. Every
-- road to a chosen name --
-- Parun.Engine.Resolve's Effect.ChooseCardName arm (CR 608.2c),
-- Parun.Engine.Event's EntryRewrite.ChooseCardNames arm (CR 614.1c) and
-- Parun.Engine.Event.Choice.chooseQuality's CardName arm (CR 614.1c, 607.2d)
-- among them -- raises this one Prompt, so covering the Prompt covers them all.
--
-- Over Asked rather than Prompt because rule 201.4a's match needs the asking
-- game's teams for its Filter context, and Asked is where that state is.
--
-- data/scenarios/cast-prohibition's "CR 201.4 a slug the registry answers to is not a
-- card's name" proves it; the "CR 201.4" and "CR 201.4a" scenarios under
-- data/scenarios/cast-prohibition prove admitsName, which the scenario runner
-- judges a chosen name by too.
policingCardNames ::
  (Monad m) =>
  Registry.Registry m ->
  (forall r. InvalidCorpus.InvalidCorpus -> m r) ->
  (forall r. Asked.Asked GameState.GameState r -> m r) ->
  Asked.Asked GameState.GameState a ->
  m a
policingCardNames registry failed answer asked = case Asked.prompt asked of
  Prompt.ChooseCardName _ chooser _ restriction _ ->
    let again = do
          name <- answer asked
          legal <- legalCardName registry failed (Asked.game asked) chooser restriction name
          if legal then pure name else again
     in again
  _ -> answer asked

-- CR 108.1: Prompt.LookUpCard, Prompt.ReferenceCards and Prompt.ReferenceNames
-- answered from the registry, the reference an interpreter holds; every other
-- prompt goes to the answerer beneath. Installed beside policingCardNames, whose
-- registry it shares.
--
-- A reference card is named by its FIRST face, which is the name
-- Prompt.LookUpCard then fetches it back by. The pick among the names is not
-- made here: the engine asks it of the answerer beneath, as randomness.
-- Prompt.ReferenceNames asks about every NAME instead, each judged by the view
-- its NameReading pairs it with.
--
-- Parun.CastProhibitionSpec's Spy Kit case, where Runed Halo names a card in
-- no zone, is what proves the lookup; the scenario
-- a-conjure-from-the-reference-offers-the-creature-cards-at-2-plus-the-exiled-mana-value
-- proves the enumeration; Parun.DamageSpec's two legendary Spy Kit hosts prove
-- the face names, a back face's among them.
--
-- A registry that reaches a card file it cannot use is answered by `failed`,
-- the host's decision; the engine only ever sees a card or none.
-- Parun.CastProhibitionSpec's "CR 108.1 a lookup the registry cannot answer goes
-- to the host's handler" is what proves it.
lookingUpCards ::
  (Monad m) =>
  Registry.Registry m ->
  (forall r. InvalidCorpus.InvalidCorpus -> m r) ->
  (forall r. Asked.Asked GameState.GameState r -> m r) ->
  Asked.Asked GameState.GameState a ->
  m a
lookingUpCards registry failed answer asked = case Asked.prompt asked of
  Prompt.LookUpCard name -> fetched failed (Registry.fetchCard registry name)
  Prompt.ReferenceCards predicate amount -> fmap (referenceCards (Asked.game asked) predicate amount) (fetched failed (Registry.cards registry))
  Prompt.ReferenceNames reading predicate -> fmap (referenceNames (Asked.game asked) reading predicate) (fetched failed (referenceFor predicate registry))
  _ -> answer asked

-- | CR 108.1: the reference's cards read as far as the filter judges them:
-- their characteristics (Registry.characteristics) where
-- Filter.readsCharacteristicsOnly says so, else whole.
referenceFor :: Filter.Type.Filter Keyword.Keyword -> Registry.Registry m -> m (Either InvalidCorpus.InvalidCorpus [Card.Type.Card])
referenceFor predicate = if Filter.readsCharacteristicsOnly predicate then Registry.characteristics else Registry.cards

-- | CR 108.1: Prompt.ReferenceNames' answer over the reference's cards: every
-- name the filter admits, each judged by the view the reading pairs it with --
-- Card.referenceViews' for a name grant (CR 612.7), choosableFaces' for a
-- random card name (CR 201.4), the names a choice would accept (admitsName).
-- Parun.Scenario answers it so too.
referenceNames :: GameState.GameState -> NameReading.NameReading -> Filter.Type.Filter Keyword.Keyword -> [Card.Type.Card] -> [CardName.CardName]
referenceNames gs reading predicate =
  let context = Filter.contextIn gs Nothing Nothing
      admitted face = Filter.matches context (Projection.viewOfCard face) predicate
      views card = case reading of
        NameReading.OffStack -> Card.referenceViews card
        NameReading.Choosable -> fmap (\face -> (Face.name face, face)) (choosableFaces card)
   in Foldable.concatMap (fmap fst . filter (admitted . snd) . views)

-- | CR 108.1: Prompt.ReferenceCards' answer over the reference's cards: the
-- first-face name of each the filter admits. Parun.Scenario answers it so too.
referenceCards :: GameState.GameState -> Filter.Type.Filter Keyword.Keyword -> Maybe Integer -> [Card.Type.Card] -> [CardName.CardName]
referenceCards gs predicate amount =
  fmap (Face.name . NonEmpty.head . Card.Type.faces) . filter (Projection.referenceAdmits (Game.teams gs) amount predicate)

-- A registry's answer, its failure handed to the host's handler.
fetched :: (Monad m) => (InvalidCorpus.InvalidCorpus -> m a) -> m (Either InvalidCorpus.InvalidCorpus a) -> m a
fetched failed answering = answering >>= either failed pure
