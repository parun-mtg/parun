{-# LANGUAGE Safe #-}

module Parun.Engine.Players where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpponentPurpose as OpponentPurpose
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | What a position asking "which players?" can read, so that 'named' answers
-- every PlayerRef the same way wherever it is asked. The two askers differ only
-- here: a count (Parun.Engine.Count.playersFor) reads its slots off a
-- Filter.Context and its controllers off the caller's view, and a resolution
-- (Parun.Engine.Resolve.Slots.playerRefPlayers) off CR 608.2b's legal slots and
-- CR 608.2h's last known information.
data Reads = MkReads
  { -- | CR 109.5's "you". Nothing is an unframed evaluation, which only a
    -- perspective-free reference can answer.
    perspective :: Maybe PlayerId.PlayerId,
    -- | Whether the evaluation carries bindings at all, so that a slot naming
    -- nobody can exclude nobody. A reader with no source has none, and an
    -- excluding reference names nobody there (Parun.Engine.Mana.recipientsOf).
    bound :: Bool,
    -- | CR 601.2c: the players a slot names, Nothing where it is not bound.
    slotPlayers :: SlotName.SlotName -> Maybe [PlayerId.PlayerId],
    -- | The ONE object a slot names, Nothing where it names none or several.
    slotObject :: SlotName.SlotName -> Maybe ObjectId.ObjectId,
    -- | EVERY object a slot names, a group's members included; Nothing where
    -- it is not bound.
    slotObjects :: SlotName.SlotName -> Maybe [ObjectId.ObjectId],
    -- | CR 613.1b's controller of an object, as this position sees it.
    controllerOf :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId,
    -- | CR 108.3's owner of an object, as this position sees it.
    ownerOf :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId,
    -- | An object's characteristics, as this position sees them: what a
    -- PlayerMeasure.TopCardOfLibrary measures.
    viewOf :: ObjectId.ObjectId -> Maybe Filter.View,
    -- | CR 607.5: which acquisition's choices this position reads off an
    -- object -- Game.readingAcquisition for a resolution,
    -- Count.readerAcquisition for a count, Game.acquisitionOf elsewhere.
    acquisitionOf :: ObjectId.ObjectId -> Acquisition.Acquisition,
    -- | The players a relation is judged over: CR 801.10 / 801.11's 'table'
    -- for a spell or ability, every player still in the game where no range
    -- applies (Parun.Engine.PlayerEffect.zoneOwners), and departed seats too for
    -- a tally of what happened (Parun.Engine.Count.historyPlayersFor).
    roster :: [PlayerId.PlayerId],
    -- | CR 801.10: whether an answer read off a slot, an object or a choice
    -- still reaches this position. A resolution cuts it to its 'table'; a
    -- position that names a turn or a count rather than affecting anyone does
    -- not cut.
    reaches :: PlayerId.PlayerId -> Bool,
    -- | CR 113.7: the source this position reads for, whose choices a
    -- PlayerMeasure.ChosenNumber compares; Nothing where there is none.
    sourceObject :: Maybe ObjectId.ObjectId
  }

-- | What a RESOLUTION reads (CR 608.2): its controller as "you", the slots it
-- filled (CR 608.2b's legal ones), and the controller, owner and acquisition
-- reads the caller supplies -- CR 608.2h's last known information and CR
-- 607.5's linked choices, from a module that sees the projection. CR 801.10:
-- every answer is cut to the controller's 'table', so a player the clause
-- names through an object or a choice --
-- Stuffy Doll's chosen player under another controller -- is not affected
-- from out of range. The scenario
-- range-of-influence/cr-801-10-a-chosen-player-outside-the-controller-s-range-is-dealt-no-damage
-- proves it. The range is
-- the caller's @reach@ (Plane.rangePerspective), so CR 801.18's planar source
-- cuts nobody.
resolution :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe Filter.View) -> (ObjectId.ObjectId -> Acquisition.Acquisition) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Reads
resolution controllerRead ownerRead viewRead acquisitionRead slots reach controller gs =
  let reached = table reach gs
   in MkReads
        { perspective = Just controller,
          bound = True,
          slotPlayers = \slot -> fmap (Maybe.mapMaybe Recipient.playerOf . Set.toList) (Map.lookup slot slots),
          slotObject = \slot -> Map.lookup slot (Binding.objectsIn slots),
          slotObjects = \slot -> fmap (Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.lookup slot slots),
          controllerOf = controllerRead,
          ownerOf = ownerRead,
          viewOf = viewRead,
          acquisitionOf = acquisitionRead,
          roster = reached,
          reaches = \x -> Foldable.elem x reached,
          sourceObject = Nothing
        }

-- | CR 102.1 / 801.5a / 801.10 / 801.11: the players still in the game that the
-- perspective reaches, in Game.stillPlaying's order -- the table a spell or
-- ability reaches, and the one a choice offers. A departed player keeps their
-- row in GameState.players, so this is Game.stillPlaying rather than the map's
-- keys; an unframed evaluation has no controller to measure range from, and
-- cuts nothing else.
table :: Maybe PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
table viewer gs = filter (\pid -> Foldable.all (\you -> Game.inRangeOf you pid gs) viewer) (Game.stillPlaying gs)

-- | The players on 'table' standing in this relation to the perspective,
-- judged once through PlayerRelation.holds. Nothing where the relation needs a
-- perspective and there is none.
--
-- "You" names the perspective outright: CR 801.2b keeps a player in their own
-- range, so the range cut has nothing to remove, and CR 800.4i reads a
-- departed player through their last known information rather than dropping
-- them -- Specific's posture.
related :: Maybe PlayerId.PlayerId -> GameState.GameState -> PlayerRelation.PlayerRelation -> Maybe [PlayerId.PlayerId]
related viewer gs = relatedAmong (table viewer gs) viewer gs

-- | 'related' over a roster the caller names, for a position whose table is
-- not the perspective's range ('roster').
relatedAmong :: [PlayerId.PlayerId] -> Maybe PlayerId.PlayerId -> GameState.GameState -> PlayerRelation.PlayerRelation -> Maybe [PlayerId.PlayerId]
relatedAmong players viewer gs relation = case viewer of
  Just you -> case relation of
    PlayerRelation.You -> Just [you]
    _ -> Just (filter (PlayerRelation.holds (Game.teams gs) relation you) players)
  Nothing
    | PlayerRelation.perspectiveFree relation -> Just players
    | otherwise -> Nothing

-- | CR 801.5a: the players @you@ may be offered for "choose a player" in this
-- relation -- still in the game (CR 102.1), within range, and standing in the
-- relation. THE candidate list every "choose a player" or "choose an
-- opponent" builds; 'chooseOne' asks it.
offer :: PlayerId.PlayerId -> GameState.GameState -> PlayerRelation.PlayerRelation -> [PlayerId.PlayerId]
offer you gs = Maybe.fromMaybe [] . related (Just you) gs

-- | CR 801.5a / 801.5c: the players @you@ may name to MAKE a choice in this
-- relation -- "an opponent chooses", "of an opponent's choice". 'offer' where it
-- holds anyone; otherwise the player in the relation closest to @you@'s left
-- (a seat walk, Game.seatsFrom, which a reversed turn order does not turn
-- round), still in the game. Nobody only where
-- nobody in the game stands in the relation. Not for a player who is the
-- choice's ANSWER ("choose an opponent"), whom @you@ choose and 'offer' cuts.
--
-- The scenario
-- range-of-influence/cr-801-5c-a-choice-no-opponent-in-range-can-make-goes-to-the-nearest-opponent
-- proves it.
chooserOffer :: PlayerId.PlayerId -> GameState.GameState -> PlayerRelation.PlayerRelation -> [PlayerId.PlayerId]
chooserOffer you gs relation = case offer you gs relation of
  [] ->
    let playing = Game.stillPlaying gs
        stands pid = Foldable.elem pid playing && PlayerRelation.holds (Game.teams gs) relation you pid
     in take 1 (filter stands (drop 1 (Game.seatsFrom SeatSide.Leftward you gs)))
  inRange -> inRange

-- | CR 802.2a: the defending players @chooser@ may choose among where no
-- attacking creature settles "defending player", CR 811.4's barred ones
-- included, but only those still in the game (CR 102.1, 800.4a) and within
-- @chooser@'s range of influence (CR 801.5a): 'table'.
defendersToChoose :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
defendersToChoose chooser gs =
  let legal = table (Just chooser) gs
   in filter (\pid -> Foldable.elem pid legal) (Defender.designatedPlayers gs)

-- | CR 608.2d / 614.12a / 601.2c: @chooser@ picks one of the candidates, for
-- @source@, through Game.chooseAmong. Prompt.ChoosePlayer where the offer holds
-- the chooser and Prompt.ChooseOpponent where it cannot, so the prompt follows
-- the candidate set rather than any scope's name; the latter carries @purpose@,
-- the slot announced or the CR 702.174a gift a payment names. Hexproof and shroud do not enter into
-- it: a choice is not a target (CR 115.10a).
chooseOne :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe OpponentPurpose.OpponentPurpose -> [PlayerId.PlayerId] -> Game.Type.Game (Maybe PlayerId.PlayerId)
chooseOne chooser source purpose =
  let question decider asked offered =
        if Foldable.elem asked offered
          then Prompt.ChoosePlayer decider asked source offered
          else Prompt.ChooseOpponent decider asked source purpose offered
   in Game.chooseAmong question chooser

-- | CR 800.4g: who answers a choice other than a cost's that an object of
-- @you@'s requires of @named@: the seat itself while it plays, else a player
-- @you@ choose ('standIns').
answering :: PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game (Maybe PlayerId.PlayerId)
answering you source seat = State.gets (standIns you source seat) >>= chooseOne you source Nothing

-- | CR 800.4g: the players @you@ may choose to answer for @seat@: that seat
-- alone while it plays; else another opponent where it was one of @you@'s (CR
-- 801.5c's nearest where none is in range), or anyone where no opponent is
-- left. 'Game.stillPlaying' has already dropped the seat that left. A planar
-- @source@ offers the whole table (CR 801.18); the scenario
-- planechase/cr-801-18-immersturm-s-may-passes-to-an-opponent-outside-the-planar-range
-- proves it.
standIns :: PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
standIns you source seat gs =
  let among ranged relation =
        if Plane.exemptFromRange source gs
          then Maybe.fromMaybe [] (relatedAmong (Game.stillPlaying gs) (Just you) gs relation)
          else ranged you gs relation
      opponents = among chooserOffer PlayerRelation.Opponent
      replacements = if Game.areOpponents gs you seat && not (Foldable.null opponents) then opponents else among offer PlayerRelation.AnyPlayer
   in if Foldable.elem seat (Game.stillPlaying gs) then [seat] else replacements

-- | The players a PlayerRef names, in PlayerId order (Together's part by part), or Nothing where the
-- position cannot answer it. THE one reading of every PlayerRef arm; a caller
-- with an ordering rule imposes it, and a caller with no use for
-- "unanswerable" reads Nothing as nobody.
named :: Reads -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]
named given gs ref = case ref of
  -- The baked seat, uncut: see 'namedUncut'.
  PlayerRef.Specific _ -> namedUncut given gs ref
  _ -> fmap (filter (reaches given)) (namedUncut given gs ref)

-- | 'named' before CR 801.10's cut on what the position reaches.
namedUncut :: Reads -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]
namedUncut given gs ref =
  let you = perspective given
      related' = relatedAmong (roster given) you gs
      -- CR 702.26b: a baked object that is phased out names nothing.
      unlessPhasedOut oid = if Map.member oid (GameState.phasedOut gs) then Nothing else Just oid
      -- A slot naming nobody excludes nobody; with no bindings at all, nothing
      -- was there to exclude anybody.
      excluding name = if bound given then Just (Maybe.fromMaybe [] (slotPlayers given name)) else Nothing
      holderOf holder = case holder of
        Holder.Controller -> controllerOf given
        Holder.Owner -> ownerOf given
        Holder.Caster -> (\x -> Game.casterOf x gs)
        Holder.CastFromPile -> \x -> Object.castFromPileOf =<< Game.lookupObject x gs
        Holder.PlayedBy -> \x -> Foldable.asum [Object.landPlayedBy =<< Game.lookupObject x gs, Game.casterOf x gs]
        -- CR 310.9e, or CR 608.2h's record of a departed battle.
        Holder.Protector -> \oid -> Monad.join (Game.liveOrLastKnown Object.protector LastKnown.protector oid gs)
        -- CR 406.3 / 607.2a: off the card in exile; a departed one was exiled by nobody.
        Holder.Exiler -> \oid -> Object.exiledBy =<< Game.lookupObject oid gs
        Holder.Putter -> \oid -> Map.lookup oid (Scratch.enteringPutters (GameState.scratch gs))
      -- CR 303.4b: the object a slot names, or what it is attached to.
      hopped hop = case hop of
        Hop.Itself -> Just
        Hop.Host -> (\x -> Game.hostWithLastKnown x gs)
   in case ref of
        PlayerRef.Relative relation -> related' relation
        -- Every player minus every player the slot names (CR 104.2c's winning
        -- team is several). A source that existed and then ceased, which CR
        -- 730.5 leaves a resumed resolution holding, is not looked up: the
        -- resolution's context carries the slot, read through
        -- Parun.Engine.Resolve.liveBindings. Parun.OutsideTheGameSpec's Synthetic
        -- Subgame Tithe case proves it.
        PlayerRef.EachPlayerExcept name -> do
          excluded <- excluding name
          fmap (filter (\x -> Foldable.notElem x excluded)) (related' PlayerRelation.AnyPlayer)
        -- CR 702.116a's "each opponent other than defending player": the arm
        -- above narrowed by CR 102.2 / 102.3.
        PlayerRef.EachOpponentExcept name -> do
          excluded <- excluding name
          fmap (filter (\x -> Foldable.notElem x excluded)) (related' PlayerRelation.Opponent)
        -- Relative's read, judged from the slot's one player (InSlot's read) over
        -- the same roster: a relation to several players is nobody's.
        PlayerRef.RelativeToBound relation name -> case slotPlayers given name of
          Just [pid] -> relatedAmong (roster given) (Just pid) gs relation
          _ -> Nothing
        -- ONE player or none: declining a slot that names several (CR 601.2c
        -- lets one hold them) is the answer Binding.onlyOne gives every other
        -- such reader. A slot's target is in range already (CR 801.4).
        PlayerRef.InSlot name -> case slotPlayers given name of
          Just [pid] -> Just [pid]
          _ -> Nothing
        -- InSlot's plural, off the same read: every player the slot names.
        -- Jungle Wayfinder's CR 603.5 "may" seats and Bellowing Mauler's
        -- Binding.gatePlayers are read this way.
        PlayerRef.EachInSlot name -> slotPlayers given name
        -- The baked seat. Not filtered against the roster: it names one specific
        -- player, and what a departed seat can still be TRUE of is the reader's
        -- question -- CR 726.4 takes the crown off a player as they leave, so
        -- Quantity.IsMonarch reads 0 for one and Garland's duration ends.
        PlayerRef.Specific pid -> Just [pid]
        -- The fold's own candidate, which is a fact about the member being read
        -- rather than about the board. Parun.Engine.Quantity answers it where the
        -- view is, Quantity.forCandidate substitutes it in a SCOPE, and the
        -- Effect.Search arm's ownersFor substitutes the searcher; what reaches
        -- here has no candidate of either kind.
        PlayerRef.Candidate -> Nothing
        -- CR 613.1b / CR 608.2h: the controller or owner of the object a slot
        -- names, or of its host (CR 303.4b), as the position sees it -- layer 2
        -- decides who controls a permanent, and the clause naming the player
        -- generally moved it first, so a departed object's host is the one it
        -- had. data/scenarios/resolve's "CR 608.2h Vapor Snag at an opponent's
        -- creature: that opponent loses the life" proves the resolution's
        -- last-known road, Flunk's "that creature's controller's hand"
        -- (Parun.CountSpec) a count's, and The Deck of Many Things' 20 band
        -- (Parun.DiceSpec) the owner, which reanimating an opponent's creature
        -- parts from the controller.
        PlayerRef.HolderOfBound holder hop slot -> fmap pure (slotObject given slot >>= hopped hop >>= holderOf holder)
        -- The arm above over every object the slots name, each read the same
        -- way and the seats deduplicated, so a player holding objects in two
        -- slots is named once; an object no view answers for adds nobody, and
        -- an unbound slot adds nothing to a bound one. Krenko's Buzzcrusher's
        -- scenarios prove it, and Nature Demands an Offering's the union over
        -- an unbound slot.
        PlayerRef.HoldersOfBound holder hop slots -> case Maybe.mapMaybe (slotObjects given) (NonEmpty.toList slots) of
          [] -> Nothing
          found -> Just (Set.toList (Set.fromList (Foldable.concatMap (Maybe.mapMaybe (hopped hop >=> holderOf holder)) found)))
        -- CR 607.2a / 108.3: the owners of the cards in exile linked to the
        -- object a slot names, through Game.linkedPile, the one sweep every
        -- "exiled with" reader shares. The reader is named as printed (Nothing):
        -- no card lends this reference, so an acquired reader never asks.
        -- Unanswered where the slot names no one object. GO TO JAIL's
        -- scenarios prove it.
        PlayerRef.OwnersOfExiledBy pile slot -> do
          src <- slotObject given slot
          let pile' = Game.linkedPile you Nothing (acquisitionOf given src) pile src gs
          Just (Set.toList (Set.fromList (Maybe.mapMaybe (ownerOf given) pile')))
        -- CR 303.4b / 303.4m: the player the object a slot names is attached
        -- to, or was as it left (CR 608.2h). Unanswered where the slot names no
        -- one object or its host is not a player. Paradox Haze's scenarios and
        -- Curse of Misfortunes' destroyed-in-response one prove it.
        PlayerRef.PlayerHostOfBound slot -> fmap pure (slotObject given slot >>= \oid -> Game.enchantedPlayerWithLastKnown oid gs)
        -- CR 508.1b / 508.7: the player the attacker a slot names is attacking,
        -- or was attacking as it left (CR 608.2h). Unanswered while it attacks a
        -- planeswalker or battle, or nothing (Capricopian's ruling; CR 506.4).
        -- Scourge of the Throne's scenarios, killed and removed from combat in
        -- response, prove both.
        PlayerRef.AttackedByBound Nothing slot ->
          fmap pure (slotObject given slot >>= (\oid -> Game.attackTargetWithLastKnown oid gs) >>= attackedPlayer)
        -- Angel of Destiny's "each player this creature attacked this turn".
        PlayerRef.AttackedByBound (Just AttackedDuring.ThisTurn) slot -> fmap (\oid -> Set.toList (attackedThisTurnBy oid gs)) (slotObject given slot)
        -- Territorial Hellkite's "didn't attack during your last combat".
        PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastCombat) slot -> do
          pid <- you
          oid <- slotObject given slot
          Just (Set.toList (attackedAmong (Game.declarationWindow gs AttackedDuring.TheirLastCombat pid) oid))
        -- Unprinted: "attacked during its controller's last turn" or "since
        -- their last upkeep"; no tag decodes either (Parun.Codec.PlayerRef), so
        -- each names nobody.
        PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastTurn) _ -> Nothing
        PlayerRef.AttackedByBound (Just AttackedDuring.SinceTheirLastUpkeep) _ -> Nothing
        -- CR 508.5: unlike the attacked player above, answered for an attacked
        -- planeswalker or battle too, as Mercadia's Downfall's scenarios prove.
        PlayerRef.DefendingPlayerOfBound slot -> fmap pure (slotObject given slot >>= \oid -> Defender.defendingPlayerOf (const (viewOf given)) oid gs)
        -- CR 611.2b: the arm above, BAKED -- the object named outright, so a
        -- stored duration asks who controls or owns it NOW. Unanswered while the
        -- object is phased out, which CR 702.26b treats as not existing. Proved
        -- by
        -- data/scenarios/cr-611-2b-a-stored-duration-reads-its-target-s-controller-and-owner-after-resolution.json
        -- and, for phasing,
        -- data/scenarios/phasing/cr-702-26f-a-duration-reading-its-permanent-s-controller-ends-when-it-phases-out.json.
        PlayerRef.HolderOfObject holder oid -> fmap pure (unlessPhasedOut oid >>= holderOf holder)
        -- Unbaked, Candidate's posture: the slots it reads are a resolution's
        -- that is over, so it names nobody rather than whoever the granted
        -- ability's own slots hold.
        PlayerRef.AtGrant _ -> Nothing
        -- CR 614.1c / CR 702.174b: the player the object a slot names chose,
        -- read off ObjectChoices.players rather than any view -- a choice is a
        -- record, not a characteristic (CR 707.2) -- through CR 608.2h's
        -- look-back.
        -- data/scenarios/cast/cr-608-2h-a-scrapshooter-killed-in-response-still-has-the-promised-opponent-draw.json
        -- proves it. CR 607.1: Targeted is read off the stack, not the record.
        PlayerRef.ChosenPlayerOfBound slot (PlayerChoice.Targeted ability target) -> do
          oid <- slotObject given slot
          Monad.mfilter (not . Foldable.null) (Just (Game.targetedBy ability target (acquisitionOf given oid) oid gs))
        -- CR 607.2d: every chosen player but the one the inner slot names,
        -- through the same look-back. Unanswered where that slot names no one
        -- player. Sower of Discord's scenarios prove it.
        PlayerRef.ChosenPlayerOfBound slot (PlayerChoice.OtherChosenPlayers named') -> do
          oid <- slotObject given slot
          chosen <- Game.choiceWithLastKnown Chosen.Players (acquisitionOf given oid) oid gs
          case slotPlayers given named' of
            Just [pid] -> Just (Set.toList (Set.delete pid (Game.chosenPlayersAmong chosen)))
            _ -> Nothing
        PlayerRef.ChosenPlayerOfBound slot choice -> fmap pure (slotObject given slot >>= \oid -> Game.choiceWithLastKnown Chosen.Players (acquisitionOf given oid) oid gs >>= Map.lookup choice)
        -- CR 508.6: the players controlling a creature attacking the player a
        -- slot names, narrowed by the printed relation -- Curse of Vitality's
        -- "each opponent attacking that player". The LIVE combat record (CR
        -- 608.2c): the sentence is present tense, so a creature CR 506.4 removed
        -- from combat has taken its controller out.
        -- Unanswered where the slot names no one player.
        PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers relation slot) -> do
          attacked <- case slotPlayers given slot of
            Just [pid] -> Just pid
            _ -> Nothing
          let attackers = Maybe.mapMaybe (controllerOf given) (attackersOf gs attacked)
          fmap (filter (\x -> Foldable.elem x attackers)) (related' relation)
        -- The leaders on a measure, compared among the 'roster' players in the
        -- superlative's relation alone: CR 801.11 gives a spell or ability no
        -- information from outside its controller's range.
        PlayerRef.Superlative leading -> fmap (\compared -> superlative (controllerOf given) (viewOf given) (numbersChosen given gs) compared gs leading) (related' (Superlative.among leading))
        -- CR 102.1 / 802.2: read off the game, PlayerScope.InRole's answer.
        PlayerRef.InRole role -> Just (filter (\x -> Foldable.elem x (Turn.roleHolders role gs)) (roster given))
        -- CR 103.1 / 800.5: the seat walk Filter's relation takes, read as the
        -- effect applies; one found outside the 'roster' is nobody (CR 801.10,
        -- docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md).
        PlayerRef.Neighbor neighbor -> fmap pure (Monad.mfilter (\x -> Foldable.elem x (roster given)) (you >>= Filter.neighborOf (Game.teams gs) (Game.stillPlayingInOrder gs) neighbor))
        -- CR 104.3 / 104.5: off the 'roster', so nobody but where a count reads
        -- the seats that began the game (Count.historyPlayersFor).
        PlayerRef.LostTheGame -> Just (filter (\x -> Game.hasLost x gs) (roster given))
        -- Every part's players in turn, a player two parts name named twice, so
        -- Resolve.Arms.Zones.gainLife can sum the gains (Angel of Destiny's
        -- ruling). Unanswered only where no part answers.
        PlayerRef.Together refs -> case Maybe.mapMaybe (namedUncut given gs) (NonEmpty.toList refs) of
          [] -> Nothing
          found -> Just (Foldable.concat found)

-- CR 508.6: the creatures attacking this player now, one attacking a
-- planeswalker or battle apart (CR 508.1b lists the three separately).
attackersOf :: GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
attackersOf gs pid = Map.keys (Map.filter (== AttackTarget.OfPlayer pid) (Combat.attackers (TurnRegisters.combat (GameState.turn gs))))

-- CR 508.1a / 500.8: attackedAmong over the turn, in any of its combat phases.
attackedThisTurnBy :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
attackedThisTurnBy oid gs = attackedAmong (Turn.eventsThisTurn gs) oid

-- CR 508.1b / 508.6: every player this log's declarations sent the object at; an
-- attack on a planeswalker or battle names nobody. Declarations only,
-- Game.attacked's footing: CR 508.4's creature put onto the battlefield
-- attacking never attacked. The id is the object's own, so one that changed
-- zones since (CR 400.7) attacked nobody. Angel of Destiny's scenarios prove
-- each.
attackedAmong :: Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> Set.Set PlayerId.PlayerId
attackedAmong events oid =
  Set.fromList
    ( do
        row <- Foldable.toList (Game.attacksInLog events)
        Monad.guard (AttackerDeclared.attacker row == oid)
        Maybe.maybeToList (attackedPlayer (AttackerDeclared.target row))
    )

-- CR 508.1b: the player an attack target is, if it is one.
attackedPlayer :: AttackTarget.AttackTarget -> Maybe PlayerId.PlayerId
attackedPlayer target = case target of
  AttackTarget.OfPlayer pid -> Just pid
  _ -> Nothing

-- | The players among @roster@ whose measure stands in the superlative's
-- comparison to every OTHER roster player's, the caller having cut @roster@ to
-- the superlative's @among@ (Parun.Types.Superlative): with
-- GreaterThan a tie names nobody, with AtLeast it names every tied player. A
-- lone player is vacuously the leader; CR 104.2a has ended such a game.
--
-- @controllerOf@ is CR 613.1b's projected controller as the asker sees it, so a
-- Mind Control counts the permanent for its new controller (CR 110.1 makes every
-- object on the battlefield a permanent). Counters are read off the player row
-- (CR 122.1), and so is a life total (CR 119.1); a hand is counted off its zone
-- (CR 402.3). A chosen number is @chosen@'s, the source's choices by chooser;
-- a player with none is neither compared nor named. A top card is read off the
-- library as it stands (CR 401.2), an empty library neither compared nor named
-- (Psychic Battle's ruling of 2004-10-04).
superlative :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe Filter.View) -> Map.Map PlayerId.PlayerId Natural.Natural -> [PlayerId.PlayerId] -> GameState.GameState -> Superlative.Superlative -> [PlayerId.PlayerId]
superlative controllerOf' viewOf' chosen roster' gs leading =
  let measureOf pid = case Superlative.measure leading of
        PlayerMeasure.PermanentsControlled -> Just (toInteger (Foldable.length (filter ((== Just pid) . controllerOf') (Set.toList (GameState.battlefield gs)))))
        PlayerMeasure.CountersOf kind -> Just (maybe 0 (toInteger . Map.findWithDefault 0 kind . Player.counters) (Map.lookup pid (GameState.players gs)))
        PlayerMeasure.LifeTotal -> Just (maybe 0 Player.life (Map.lookup pid (GameState.players gs)))
        PlayerMeasure.CardsInHand -> Just (maybe 0 (toInteger . Foldable.length) (Map.lookup pid (GameState.hand gs)))
        PlayerMeasure.ChosenNumber -> toInteger <$> Map.lookup pid chosen
        PlayerMeasure.TopCardOfLibrary measure -> do
          top <- Map.lookup pid (Game.libraryTops gs)
          Filter.measureOf measure =<< viewOf' top
      tallies = Maybe.mapMaybe (\pid -> (,) pid <$> measureOf pid) roster'
      stands (pid, n) = Foldable.all (\(other, m) -> other == pid || Filter.compares (Superlative.comparison leading) n m) tallies
   in fmap fst (filter stands tallies)

-- | CR 608.2d: the number each player last chose for the position's source
-- (ObjectChoices.numberBy) under the acquisition it reads (CR 607.5), through
-- CR 608.2h's last known information.
numbersChosen :: Reads -> GameState.GameState -> Map.Map PlayerId.PlayerId Natural.Natural
numbersChosen given gs = Maybe.fromMaybe Map.empty (sourceObject given >>= \oid -> Game.choiceWithLastKnown Chosen.NumberBy (acquisitionOf given oid) oid gs)

-- | CR 602.1b: does this activator admit `pid`? `usual` is CR 602.2's default
-- activator, the player an ability's relation or reference is judged against
-- (CR 109.5); `controllerOf` is the caller's projected controller read.
--
-- A reference is read as zoneOwners reads a stored permission's
-- (Parun.Engine.PlayerEffect): over no bindings, every player still in the
-- game, so a slot-reading arm names nobody and admits nobody -- but for CR
-- 113.7's source slot (Binding.triggerSource), which holds the ability's own
-- source: Merseine's "the controller of the enchanted creature". A grant bakes
-- its reference as it resolves (Parun.Engine.Resolve.Arms.Damage.modifyTarget).
activatorPermits :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Activator.Activator -> PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
activatorPermits controllerOf' activator usual oid pid gs =
  let given =
        MkReads
          { perspective = Just usual,
            bound = False,
            slotPlayers = const Nothing,
            slotObject = \slot -> if slot == Binding.triggerSource then Just oid else Nothing,
            slotObjects = \slot -> if slot == Binding.triggerSource then Just [oid] else Nothing,
            controllerOf = controllerOf',
            ownerOf = fmap Object.owner . (\x -> Game.lookupObject x gs),
            -- Unprinted: an activator comparing cards; none is measured here.
            viewOf = const Nothing,
            acquisitionOf = \x -> Game.acquisitionOf x gs,
            roster = Game.stillPlaying gs,
            reaches = const True,
            sourceObject = Just oid
          }
   in case activator of
        Activator.Related relation -> PlayerRelation.holds (Game.teams gs) relation usual pid
        Activator.Owner -> fmap Object.owner (Game.lookupObject oid gs) == Just pid
        Activator.Player ref -> maybe False (Foldable.elem pid) (named given gs ref)
