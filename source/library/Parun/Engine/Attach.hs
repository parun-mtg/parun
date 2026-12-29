{-# LANGUAGE Safe #-}

-- CR 701.3's LEGALITY READING, in one place because callers a library apart
-- need the same answer. Event sits BELOW Resolve, so it cannot live there.
--
-- WHAT MAY BE ATTACHED WHERE, and never the move itself: that is
-- Parun.Engine.Event.Core.attach, since Event imports this module.
--
-- THE INVARIANT: nothing here asks which CARD is moving, or which card refuses
-- it. It reads the PROJECTION's subtypes (CR 205.3), the enchant ability CR
-- 702.5a gives an Aura, and the destination's own prohibition through
-- Parun.Engine.AttachRestriction, all classifications the rulebook itself
-- makes.
module Parun.Engine.Attach where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.AttachRestriction as AttachRestriction
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Target as Target
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

-- CR 701.3a/701.3b: may `src` legally be attached to `destination` right now?
--
-- CR 701.3a's last sentence is the MOVING permanent's half, so the guarded
-- branches below dispatch on which `src` is, read through the PROJECTION: an
-- Equipment that lost the subtype (CR 301.5c) and a permanent animated into a
-- creature both answer correctly. CR 303.4's last sentence and CR 301.5 are the
-- DESTINATION's half, which the guard above them asks.
--
-- Equipment is CR 301.5's creature test. Aura is CR 303.4's enchant ability,
-- asked through Target.admittedRecipients: admission and not target legality,
-- so rule 702's targeting restrictions do not reach here (CR 702.5a gives the
-- enchant ability both jobs). CR 109.5's "you" on that enchant slot is the
-- AURA's controller, not the moving effect's. An Aura with no enchant ability
-- answers Nothing (CR 303.4c); no printed Aura is one (the CardSpec lint), but
-- a permanent that gained the subtype without Modification.GainEnchant can be.
--
-- Read off the PROJECTION, so an enchant ability can be GRANTED (CR 613.1f,
-- Modification.GainEnchant). A permanent still face down has no enchant ability
-- and no Aura subtype (CR 708.2a), so this answers Nothing for every
-- destination; that is the content of CR 303.4k -- see turnUpHosts below.
--
-- The Aura branch's first test is CR 303.4d's creature exclusion, whose
-- state-based half is Sba.cannotBeAttached. data/scenarios/aura's
-- cr-303-4i-a-role-token-that-would-be-a-creature-is-not-created proves it. The
-- Equipment branch has the same test with CR 301.5c's reconfigure exception,
-- asked as the FAMILY (CR 702.151a's cost is not part of the question) and off
-- the projection, so a granted reconfigure counts and Humility takes it away.
-- The Fortification branch's has no exception (CR 301.6).
--
-- The first guard -- the destination naming `src` itself -- is CR 301.5c and CR
-- 303.4d at once. Nothing for a source that is none of the three, per CR 701.3b.
--
-- Answers with the RECIPIENT to store rather than a Bool, since CR 303.4
-- attachment is to an object or player and Object.attachedTo records which -- and
-- the tag must be the one the moving permanent's OWN rules reference the
-- destination by, not the one the moving effect targeted it with. Taking the
-- answer from the slot's candidate list is what keeps Sba's CR 303.4c re-check
-- able to compare against that same list later, so `destination` is matched by
-- which object or player it names rather than by how the caller tagged it.
attachmentFor :: ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient
attachmentFor = attachmentWith Projection.isCreatureOf

-- CR 702.6e: attachmentFor, with a planeswalker destination treated "as though
-- that planeswalker were a creature" by the Equipment branch's CR 301.5 test.
-- Effect.AttachAsThoughCreature's alone: every other move asks attachmentFor,
-- and CR 704.5n's re-check (Sba.becomesUnattached) reads the host as it is.
attachmentAsThoughCreature :: ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient
attachmentAsThoughCreature =
  attachmentWith (\oid gs -> Projection.isCreatureOf oid gs || Set.member CardType.Planeswalker (Projection.cardTypesOf oid gs))

-- The body of both, parameterised by the Equipment branch's creature test.
attachmentWith :: (ObjectId.ObjectId -> GameState.GameState -> Bool) -> ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient
attachmentWith equippable src destination gs
  | Recipient.objectOf destination == Just src = Nothing
  -- CR 303.4's last sentence and CR 301.5 with CR 101.2: the DESTINATION's own
  -- limit on what may become attached to it, which CR 101.2 makes beat rule
  -- 701.3a's permission below. Asked before either branch, since Consecrate
  -- Land's clause and Goblin Brawler's are one prohibition
  -- (Parun.Types.AttachRestriction), and only of an object destination: CR
  -- 702.5d's enchanted PLAYER is not a permanent, so no row of that type is
  -- about them. The guard below is the player axis's own.
  | Maybe.maybe False (\oid -> AttachRestriction.refuses src oid gs) (Recipient.objectOf destination) = Nothing
  -- CR 702.16c's player half: a player has no keywords for
  -- Parun.Engine.Keyword to mint a row from, so the prohibition rides the CR
  -- 613.10 player axis instead (Parun.Types.PlayerEffect.HasProtectionFrom).
  --
  -- Parun.AuraSpec's "CR 303.4g / 702.16k with bob protected from alice,
  -- Archnemesis never leaves his graveyard" proves it. CR 608.3c's Aura spell
  -- reaches its player without coming through here, so
  -- Parun.Engine.Sba.fallsOff is that road's gate.
  | Maybe.maybe False (\pid -> PlayerEffect.protectedFrom src pid gs) (Recipient.playerOf destination) = Nothing
  | otherwise = attachmentBySubtype equippable (Projection.subtypesOf src gs) src destination gs

-- attachmentWith past its prohibitions, by the attachment's subtypes. One of
-- several (Dan Lewis makes an artifact Aura or Fortification an Equipment too)
-- answers to the rules of each: CR 101.2 has none of their "can't"s yield. The
-- scenarios
-- aura/cr-303-4j-an-aura-equipment-is-not-equipped-to-a-creature-its-enchant-ability-refuses
-- and
-- aura/cr-301-6-a-fortification-equipment-is-not-equipped-to-a-nonland-creature
-- prove it.
--
-- The Aura's own recipient first, since Sba.stillLegalEnchant compares its
-- tag; the other two are re-read by the object.
attachmentBySubtype :: (ObjectId.ObjectId -> GameState.GameState -> Bool) -> Set.Set Subtype.Subtype -> ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient
attachmentBySubtype equippable subtypes src destination gs =
  let -- CR 303.4's enchant ability, and CR 303.4d's "an Aura that's also a
      -- creature can't enchant anything".
      asAura =
        if Projection.isCreatureOf src gs
          then Nothing
          else case Card.foldEnchant (Projection.enchantOf src gs) of
            Nothing -> Nothing
            Just slot ->
              Foldable.find
                (names destination)
                (Set.toList (Target.admittedRecipients (Projection.controllerOf src gs) src slot gs))
      hasReconfigure = Foldable.any ((== Just KeywordFamily.Reconfigure) . Keyword.familyOf) (Map.keys (Projection.keywordsOf src gs))
      -- CR 301.5, "it can't legally be attached to anything that isn't a creature"
      -- -- which is also why a player destination falls to Nothing here rather
      -- than getting a branch of its own.
      asEquipment =
        if Projection.isCreatureOf src gs && not hasReconfigure
          then Nothing
          else case Recipient.objectOf destination of
            Just oid | equippable oid gs -> Just (Recipient.ToCreature oid)
            _ -> Nothing
      -- CR 301.6, the Equipment branch above with a land for a creature.
      -- Recipient.ToObject and not ToCreature, because the land may not be a
      -- creature.
      --
      -- The second conjunct is CR 301.6's own clarification of CR 301.5c: a
      -- Fortification that is also a creature can't fortify, UNLESS it is a
      -- land itself.
      asFortification =
        if Projection.isCreatureOf src gs && not (Set.member CardType.Land (Projection.cardTypesOf src gs))
          then Nothing
          else case Recipient.objectOf destination of
            Just oid | Set.member CardType.Land (Projection.cardTypesOf oid gs) -> Just (Recipient.ToObject oid)
            _ -> Nothing
      answers = do
        (subtype, answer) <- [(Subtype.Aura, asAura), (Subtype.Equipment, asEquipment), (Subtype.Fortification, asFortification)]
        Monad.guard (Set.member subtype subtypes)
        pure answer
   in Traversable.sequenceA answers >>= Maybe.listToMaybe

-- Same object, or same player, however either was tagged. Two object tags
-- (ToCreature / ToObject) name one object; ToPlayer is the only player tag,
-- so those compare whole.
names :: Recipient.Recipient -> Recipient.Recipient -> Bool
names a b = case (Recipient.objectOf a, Recipient.objectOf b) of
  (Just x, Just y) -> x == y
  (Nothing, Nothing) -> a == b
  _ -> False

-- CR 701.3b: the attachment moving `subject` to `destination` stores, or
-- Nothing when the move does nothing -- the legality reading refuses it, or
-- `subject` is already attached there. Event.attachVia moves on it and CR
-- 608.2d's offer (Resolve.Common.effectIsImpossible) asks it, so the two
-- cannot disagree.
moveFor :: (ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient) -> ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient
moveFor legality subject destination gs = do
  attachment <- legality subject destination gs
  if Foldable.any (names attachment) (Game.lookupObject subject gs >>= Object.attachedTo)
    then Nothing
    else Just attachment

-- CR 608.2d: those of `candidates` attaching `subject` to would move it, the
-- only ones a choice of destination may offer.
movable :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
movable subject candidates gs = filter (\oid -> Maybe.isJust (moveFor attachmentFor subject (Recipient.ToObject oid) gs)) candidates

-- CR 701.3a through CR 608.2h: could `src` be attached to `host` -- as `host`
-- is now, or, once it no longer exists, as it MOST RECENTLY existed?
-- Auratouched Mage's "an Aura card that could enchant it", asked of a Mage
-- killed while its own trigger was on the stack.
--
-- NOT folded into attachmentFor above, whose other callers ask what is legal
-- ON THE BOARD: a fallback there would make a dead host legal for every one of
-- them.
--
-- The Aura branch alone: Parun.CardSpec's position lint keeps
-- Filter.CanAttachToSubject inside a search's filter, and every search in
-- data/cards that names it looks for an Aura. An Equipment answers False here.
--
-- No AttachRestriction gate: a host that has left the battlefield has no
-- "can't be enchanted" in force (CR 613.11).
--
-- Only the HOST is read through CR 608.2h: `src` is a card in a searched zone,
-- judged as the permanent it would be under `player`, who would put it onto
-- the battlefield (enteringUnder).
attachableWithLastKnown :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
attachableWithLastKnown player src host before =
  let gs = enteringUnder player src before
   in case Game.lastKnownOf host gs of
        Nothing -> Maybe.isJust (attachmentFor src (Recipient.ToObject host) gs)
        Just _ ->
          src /= host
            && Set.member Subtype.Aura (Projection.subtypesOf src gs)
            && not (Projection.isCreatureOf src gs)
            && Maybe.maybe
              False
              (\slot -> Target.lastKnownAdmits (Projection.controllerOf src gs) src slot host gs)
              (Card.foldEnchant (Projection.enchantOf src gs))

-- The destinations a Filter admits for a permanent being attached: battlefield
-- permanents matching it, less the one the subject already holds (CR 701.3b).
-- ASCENDING, so a transcript is deterministic.
--
-- One candidate's VIEW carries the one field a projection cannot fill: whether
-- the SUBJECT could legally be attached here (CR 701.3a), answered by
-- attachmentFor so an offer and a move cannot disagree. Lazy, so a filter that
-- never names Filter.CanHostSubject pays nothing for it. The Context gets
-- Filter.subjectHostCardTypes, a reading of the subject's own host.
--
-- The filter Context is the CALLER's, since the destination filter is the
-- ASKING ability's card text: CR 109.5's "you" is its perspective and IsSource
-- its source. A RESOLUTION hands over
-- Parun.Engine.Resolve.Slots.effectContext, so a filter naming a slot an
-- earlier clause bound is answered (CR 608.2c); card text with no resolution's
-- slots behind it uses a bare Filter.contextFor.
hostsFor :: Filter.Context -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
hostsFor context subject filter_ gs = hostsAmong (Set.toList (GameState.battlefield gs)) context subject filter_ gs

-- CR 303.4f: what an Aura entering by any means but resolving may enchant. The
-- battlefield hostsFor offers and every graveyard card besides, since CR
-- 702.5a names no zone (Animate Dead), then every player still in the game (CR
-- 702.5d). Filter.CanHostSubject and attachmentFor are the whole test.
--
-- CR 801.5a: `chooser` is CR 109.5's "you", and a player or object outside
-- their range is not offered. The scenario
-- range-of-influence/cr-801-5a-an-aura-put-onto-the-battlefield-is-offered-only-hosts-in-range
-- proves it.
--
-- Judged on enteringUnder's board, so the Aura is `chooser`'s throughout.
entryHostsFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Recipient.Recipient]
entryHostsFor chooser subject before =
  let gs = enteringUnder chooser subject before
      context = Projection.sourceContext gs (Just chooser) subject
      grants = Projection.controlGrants gs
      inReach oid = Projection.objectInRangeGiven grants chooser oid gs
      graveyards = Foldable.concatMap (\pid -> Game.cardsIn Zone.Graveyard pid gs) (Game.stillPlaying gs)
      objects = filter inReach (hostsAmong (Set.toList (GameState.battlefield gs) <> graveyards) context subject Filter.Type.CanHostSubject gs)
      players = filter (\pid -> canHostPlayer subject pid gs) (Players.table (Just chooser) gs)
   in fmap Recipient.ToObject objects <> fmap Recipient.ToPlayer players

-- CR 701.3a: whether `subject` could become attached to player `pid`, the test
-- an offer of players to attach it to filters by (CR 303.4f, 608.2d).
canHostPlayer :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
canHostPlayer subject pid gs = Maybe.isJust (attachmentFor subject (Recipient.ToPlayer pid) gs)

-- attachmentFor for a card about to enter under `player`, on enteringUnder's
-- board: the tag entryHostsFor's offer was made with.
entryAttachmentFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> Recipient.Recipient -> GameState.GameState -> Maybe Recipient.Recipient
entryAttachmentFor player subject destination gs = attachmentFor subject destination (enteringUnder player subject gs)

-- CR 110.2a / 303.4f: `gs` with `subject` controlled by `player`, the player it
-- is entering under, and on the battlefield, since the question asked of it before
-- it enters is about the permanent it will be: CR 109.5's "you" on its enchant
-- ability, CR 702.16k's "Auras that player controls", and what an effect on
-- permanents makes of it, an Equipment (Dan Lewis) or a creature (March of the
-- Machines). A hypothetical board for those reads, never written back.
-- docs/decisions/whether-a-returned-aura-is-judged-as-the-permanent-it-will-be.md.
enteringUnder :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
enteringUnder player = Game.arrivingUnder (Just player)

-- `gs` with `subject` showing the face it will enter with, so CR 303.4f's
-- offer reads the permanent it will be: CR 712.11a's back face for a move the
-- effect says is transformed (Radiant Grace's back face enchants a player;
-- Journey to Eternity's is no Aura at all). Unchanged for Nothing.
-- Hypothetical, enteringUnder's posture.
showingFace :: Maybe CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
showingFace shown subject gs = case shown of
  Nothing -> gs
  Just name -> gs {GameState.objects = Map.adjust (\obj -> obj {Object.face = Just name}) subject (GameState.objects gs)}

-- CR 608.2f / 303.4f: can a permanent of a group entering together be enchanted
-- by a member's entry, on the live board `gs`? Not one of the group's own: an
-- arrival (`batch`) or the entering permanent itself (Scratch.enteringSubjects),
-- a member still to move (Scratch.enteringPending) or the card one was (CR
-- 400.7), which the board the group began on still holds.
-- docs/decisions/whether-animate-dead-can-enchant-a-creature-card-returning-beside-it.md.
hostStands :: Set.Set ObjectId.ObjectId -> GameState.GameState -> Recipient.Recipient -> Bool
hostStands batch gs host = case Recipient.objectOf host of
  Nothing -> True
  Just oid -> Set.notMember oid batch && Map.notMember oid (Scratch.enteringSubjects (GameState.scratch gs)) && Map.notMember oid (Scratch.enteringPending (GameState.scratch gs)) && Maybe.isJust (Game.lookupObject oid gs)

-- CR 303.4f's choice over entryHostsFor's offer, made by `chooser`, the player
-- the Aura enters under.
--
-- Objects go to chooseHost's Prompt.ChooseAttachment, players to
-- Players.chooseOne, which asks Prompt.ChooseOpponent when the offer leaves
-- the chooser out (Archnemesis' "enchant opponent").
--
-- An offer holding both is answered from the objects. No printed enchant
-- ability names a graveyard card and a player at once: Scryfall `o:/^enchant
-- [^\n]*player/ t:aura`, 2026-10-02, 47 hits, every one "Enchant player".
chooseEntryHost :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Recipient.Recipient] -> Game.Type.Game (Maybe Recipient.Recipient)
chooseEntryHost chooser subject candidates =
  case (Maybe.mapMaybe Recipient.objectOf candidates, Maybe.mapMaybe Recipient.playerOf candidates) of
    ([], players) -> fmap (fmap Recipient.ToPlayer) (Players.chooseOne chooser subject Nothing players)
    (objects, _) -> fmap (fmap Recipient.ToObject) (chooseHost chooser subject objects)

-- hostsFor over the candidates the caller names.
hostsAmong :: [ObjectId.ObjectId] -> Filter.Context -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
hostsAmong candidates context subject filter_ gs =
  let host = Game.hostOf subject gs
      viewOf oid =
        (Projection.viewOfObject oid gs)
          { Filter.canHostSubject = Maybe.isJust (attachmentFor subject (Recipient.ToObject oid) gs)
          }
      -- CR 205.2a with CR 303.4b: the subject's CURRENT host, which only this
      -- function knows -- the caller's Context is the asking ability's and holds
      -- no subject. Read here rather than per candidate for the division
      -- Filter.Context's own note draws, and off the PROJECTION (CR 613), so a
      -- host animated into a creature answers as one. Empty for a subject
      -- attached to nothing or to a player, and LAZY like the field it fills.
      subjectContext = context {Filter.subjectHostCardTypes = maybe Set.empty (\x -> Projection.cardTypesOf x gs) host}
   in List.sort
        ( filter
            (\oid -> Just oid /= host && Filter.matches subjectContext (viewOf oid) filter_)
            candidates
        )

-- hostsFor for a GROUP moving to one destination (Effect.AttachAll).
--
-- Filter.CanHostSubject asks whether the candidate could host EVERY subject,
-- the 2008-05-01 ruling on Glamer Spinners; vacuously True for an empty group.
--
-- No current host is excluded: CR 701.3b's "does nothing" is per mover, so a
-- destination one mover already sits on is still one the others can move to
-- (Balan, Wandering Knight), and Event.attach applies the no-op mover by
-- mover. Filter.subjectHostCardTypes is left as the caller's: a group has no
-- one host to read it off.
groupHostsFor :: Filter.Context -> [ObjectId.ObjectId] -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
groupHostsFor context subjects filter_ gs =
  let viewOf oid =
        (Projection.viewOfObject oid gs)
          { Filter.canHostSubject = Foldable.all (\subject -> Maybe.isJust (attachmentFor subject (Recipient.ToObject oid) gs)) subjects
          }
   in List.sort (filter (\oid -> Filter.matches context (viewOf oid) filter_) (Set.toList (GameState.battlefield gs)))

-- CR 303.4k: the destinations an Aura that is BEING TURNED FACE UP may become
-- attached to, for a rider whose own text is `filter_` ("a creature").
--
-- The rule judges the Aura AS IT WOULD EXIST FACE UP. No counterfactual is
-- needed because Parun.Engine.Event.Core.performTurnFaceUp writes the face-up
-- status BEFORE it raises the event this answers. Raise the event first and CR
-- 708.2a answers instead: a 2/2 creature with no text has no enchant ability,
-- so the list would be empty and CR 704.5m would bury the Aura.
-- data/scenarios/face-down's Gift of Doom scenarios prove it.
--
-- The Filter.CanHostSubject conjunct is CR 303.4k's "according to the Aura's
-- enchant ability", added HERE because the card says only "a creature".
--
-- A bare Filter.contextFor: the rider is the Aura's OWN card text, so there is
-- no resolution whose slots it could name.
turnUpHosts :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
turnUpHosts controller aura filter_ gs =
  hostsFor (Projection.sourceContext gs (Just controller) aura) aura (Filter.Type.And [filter_, Filter.Type.CanHostSubject]) gs

-- Which of the offered destinations the player picks, or Nothing when the text
-- admits none (CR 609.3).
--
-- `controller` is WHO IS ASKED: the resolving controller for an effect naming
-- one destination (CR 608.2d), and the subject's own controller where CR
-- 303.4d or CR 301.5c reassigns it -- see arbitrate.
--
-- The current host is never among the candidates (CR 701.3b), so eliding the
-- ask at one candidate withholds nothing.
chooseHost :: PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Game.Type.Game (Maybe ObjectId.ObjectId)
chooseHost controller subject =
  Game.chooseAmong (\decider asked -> Prompt.ChooseAttachment decider asked subject) controller

-- CR 303.4d and CR 301.5c: an effect that NAMES several destinations hands
-- them here and gets back the one destination the subject keeps, chosen by the
-- SUBJECT's controller. The caller keeps passing its own controller to
-- hostsFor, whose filter is still the asking ability's card text.
--
-- Only a destination the subject would move to is offered (movable, CR
-- 701.3a). The scenario
-- cr-301-5c-field-tested-frying-pan-under-peregrin-took-skips-the-food proves
-- it.
--
-- Subtype-blind on purpose: the two rules agree. A subject with no controller
-- moves nothing; unreachable, the subject being a battlefield permanent.
arbitrate :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> Game.Type.Game (Maybe ObjectId.ObjectId)
arbitrate subject candidates = do
  gs <- State.get
  Maybe.maybe (pure Nothing) (\chooser -> chooseHost chooser subject (movable subject candidates gs)) (Projection.controllerOf subject gs)
